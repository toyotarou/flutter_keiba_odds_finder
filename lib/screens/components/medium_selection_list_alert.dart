// =============================================================================
// ファイル名   : medium_selection_list_alert.dart
// 概要         : 管理メニュー（special で管理者の人だけ）から開く、medium コースの候補馬の一覧。
//                ダイアログの中で日付・会場を選んで「表示」を押すと、その全レースの候補馬と理由をレースごとに並べる。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-12-01
// 最終更新日   : 2026-12-03
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../controllers/controllers_mixin.dart';
import '../../data/http/client.dart';
import '../../data/http/path.dart';
import '../../models/medium_selection_model.dart';
import '../../models/race_model.dart';
import '../../models/schedule_model.dart';
import '../../utility/functions.dart';

/// medium コースの候補馬の一覧（管理者用）。
class MediumSelectionListAlert extends ConsumerStatefulWidget {
  const MediumSelectionListAlert({super.key, required this.loggedInUserId});

  final String loggedInUserId;

  @override
  ConsumerState<MediumSelectionListAlert> createState() => _MediumSelectionListAlertState();
}

/// medium コースの候補馬の一覧の状態。
class _MediumSelectionListAlertState extends ConsumerState<MediumSelectionListAlert>
    with ControllersMixin<MediumSelectionListAlert> {
  bool _isLoading = false;

  /// @ANCHOR-20261203-MEDIUM-LIST-PICKER  このダイアログの中で選んでいる日付と会場（豊田さん 12/3）。
  ///   ホーム画面の選択とは別に持つ（ここで選び直しても、ホーム画面の選択は変えない）。
  String _pickedDate = '';
  ScheduleModel? _pickedVenue;

  /// 「表示」を押して、今一覧に出している日付と会場（まだ押していなければ空）
  String _shownDate = '';
  String _shownVenueName = '';

  /// 読み込みの通し番号。読み込みの途中で「表示」を押し直したとき、古い読み込みの結果を捨てるために使う。
  int _loadSequence = 0;

  /// 対象のレース（レース番号の小さい順）
  List<RaceModel> _races = <RaceModel>[];

  /// レース番号 → 候補馬（読めたとき）
  final Map<int, MediumSelectionModel> _selectionByRace = <int, MediumSelectionModel>{};

  /// レース番号 → 案内の文（まだ6分前になっていない・読めないなど）
  final Map<int, String> _messageByRace = <int, String>{};

  /// 開いたとき：ホーム画面で日付・会場を選んでいれば、それを選んだ状態にして、そのまま一覧を読む。
  /// 選んでいなければ、何も選んでいない状態で開く（このダイアログの中で選んでもらう）。
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final String date = appParamState.selectedScheduleDate;
      final String kbd = appParamState.selectedScheduleKaisuuBashoDay;
      final List<ScheduleModel> venues = appParamState.keepScheduleDateBashoMap[date] ?? <ScheduleModel>[];
      final List<ScheduleModel> matched = venues
          .where((ScheduleModel e) => _venueKey(e) == kbd)
          .toList();
      setState(() {
        _pickedDate = venues.isEmpty ? '' : date;
        _pickedVenue = matched.isNotEmpty ? matched.first : null;
      });
      if (_pickedVenue != null) {
        _loadAll();
      }
    });
  }

  /// 会場のキー（"回次_場所コード_日目"。ホーム画面の selectedScheduleKaisuuBashoDay と同じ形）。
  String _venueKey(ScheduleModel venue) => '${venue.kaisuu}_${venue.basho}_${venue.day}';

  /// 会場の名前（例：5回 東京 8日。ホーム画面の会場ボタンと同じ形）。
  String _venueName(ScheduleModel venue) => '${venue.kaisuu}回 ${venue.bashoName} ${venue.day}日';

  /// 選んだ日付・会場の全レースの候補馬を、1レースずつ順に読む（サーバに一度に負荷をかけないため）。
  Future<void> _loadAll() async {
    final ScheduleModel? venue = _pickedVenue;
    if (_pickedDate.isEmpty || venue == null) {
      return;
    }
    final int sequence = ++_loadSequence;
    final String date = _pickedDate;
    final String kbd = _venueKey(venue);
    final List<RaceModel> races = List<RaceModel>.from(appParamState.keepRaceMap['${date}_$kbd'] ?? <RaceModel>[])
      ..sort((RaceModel a, RaceModel b) => a.race.compareTo(b.race));

    setState(() {
      _shownDate = date;
      _shownVenueName = _venueName(venue);
      _races = races;
      _selectionByRace.clear();
      _messageByRace.clear();
      _isLoading = races.isNotEmpty;
    });
    if (races.isEmpty) {
      return;
    }

    final HttpClient client = ref.read(httpClientProvider);
    for (final RaceModel race in races) {
      try {
        final Map<String, dynamic> data =
            (await client.get(
                  path: APIPath.getHorseOddsFinderMediumSelection,
                  queryParameters: <String, dynamic>{
                    'user_id': widget.loggedInUserId,
                    'date': date,
                    'kaisuu': venue.kaisuu,
                    'basho': venue.basho,
                    'day': venue.day.toString(),
                    'race': race.race.toString(),
                  },
                ))
                as Map<String, dynamic>;
        // 閉じたあと・「表示」を押し直したあとの古い結果は捨てる
        if (!mounted || sequence != _loadSequence) {
          return;
        }
        setState(() {
          if (data['success'] == true && data['data'] is Map<String, dynamic>) {
            _selectionByRace[race.race] = MediumSelectionModel.fromJson(data['data'] as Map<String, dynamic>);
          } else {
            _messageByRace[race.race] = switch ((data['message'] ?? '').toString()) {
              // 20261201 発走を過ぎたレースで「そろうと表示されます」はおかしいので、発走の前と後で文を分ける（豊田さん）
              'not_ready' => mediumNotReadyMessage(date: race.date, startTime: race.startTime),
              'course_not_allowed' => 'このコースでは表示できません。',
              _ => '候補馬を取得できませんでした。',
            };
          }
        });
      } catch (_) {
        if (!mounted || sequence != _loadSequence) {
          return;
        }
        setState(() => _messageByRace[race.race] = '通信に失敗しました。');
      }
    }
    if (mounted && sequence == _loadSequence) {
      setState(() => _isLoading = false);
    }
  }

  /// 一覧の画面を組み立てる（見出し → 日付 → 会場 → 「表示」 → 一覧）。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: DefaultTextStyle(
          style: const TextStyle(color: Colors.white),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(child: Text('medium の候補馬', style: TextStyle(fontSize: 12))),
                    if (_isLoading)
                      const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                  ],
                ),
                Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                _buildPicker(),
                const SizedBox(height: 10),
                // 一覧は、利用者リストと同じ半透明の黒で囲む
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    child: SingleChildScrollView(child: _buildContent()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 選ぶボタン1つ（ホーム画面の日付・会場のボタンと同じ見た目。選んでいる方は緑）。
  Widget _buildPickButton({required String label, required bool selected, required VoidCallback onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.greenAccent.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3),
            border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12, color: Colors.white)),
          ),
        ),
      ),
    );
  }

  /// @ANCHOR-20261203-MEDIUM-LIST-PICKER  日付の行・会場の行・「表示」ボタン（豊田さん 12/3 の図）。
  ///   会場の行は、選んだ日付の会場（2〜3会場）に変わる。日付を選び直したら、会場は選び直してもらう。
  Widget _buildPicker() {
    final Map<String, List<ScheduleModel>> scheduleMap = appParamState.keepScheduleDateBashoMap;
    if (scheduleMap.isEmpty) {
      return const Text('開催日のデータがまだ読み込まれていません。', style: TextStyle(fontSize: 12, color: Colors.yellowAccent));
    }
    final List<ScheduleModel> venues = scheduleMap[_pickedDate] ?? <ScheduleModel>[];
    final bool canShow = _pickedDate.isNotEmpty && _pickedVenue != null && !_isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('日付', style: TextStyle(fontSize: 10, color: Colors.white70)),
        Row(
          children: scheduleMap.keys.map((String date) {
            return _buildPickButton(
              label: date,
              selected: _pickedDate == date,
              onTap: () => setState(() {
                if (_pickedDate != date) {
                  _pickedDate = date;
                  _pickedVenue = null;
                }
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        const Text('会場', style: TextStyle(fontSize: 10, color: Colors.white70)),
        if (venues.isEmpty)
          const Padding(
            padding: EdgeInsets.all(6),
            child: Text('先に日付を選んでください。', style: TextStyle(fontSize: 11, color: Colors.white54)),
          )
        else
          Row(
            children: venues.map((ScheduleModel venue) {
              return _buildPickButton(
                label: _venueName(venue),
                selected: _pickedVenue != null && _venueKey(_pickedVenue!) == _venueKey(venue),
                onTap: () => setState(() => _pickedVenue = venue),
              );
            }).toList(),
          ),
        const SizedBox(height: 8),
        Center(
          child: SizedBox(
            width: 160,
            child: ElevatedButton(
              onPressed: canShow ? _loadAll : null,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withValues(alpha: 0.3)),
              child: const Text('表示'),
            ),
          ),
        ),
      ],
    );
  }

  /// 案内の文、またはレースごとの候補馬を表示する。
  Widget _buildContent() {
    if (_shownDate.isEmpty) {
      return const Text('日付と会場を選んで「表示」を押してください。', style: TextStyle(fontSize: 12, color: Colors.yellowAccent));
    }
    if (_races.isEmpty) {
      return Text(
        '$_shownDate　$_shownVenueName のレース一覧がまだ読み込まれていません。',
        style: const TextStyle(fontSize: 12, color: Colors.yellowAccent),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('$_shownDate　$_shownVenueName', style: const TextStyle(fontSize: 11, color: Colors.white70)),
        const SizedBox(height: 8),
        ..._races.map(_buildRace),
      ],
    );
  }

  /// 1レース分（レース番号・レース名、候補馬と理由、届かなかったときの理由）を表示する。
  Widget _buildRace(RaceModel race) {
    final MediumSelectionModel? selection = _selectionByRace[race.race];
    final String? message = _messageByRace[race.race];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('${race.race}R　${race.raceName}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          if (selection != null) ...<Widget>[
            if (selection.selected.isEmpty)
              const Text('このレースは候補馬を選べませんでした。', style: TextStyle(fontSize: 11, color: Colors.yellowAccent)),
            ...selection.selected.map(_buildHorse),
            if (selection.note.isNotEmpty)
              Text('※ ${selection.note}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
          ] else if (message != null)
            Text(message, style: const TextStyle(fontSize: 11, color: Colors.yellowAccent))
          else
            const Text('読み込み中…', style: TextStyle(fontSize: 11, color: Colors.white70)),
        ],
      ),
    );
  }

  /// 候補馬1頭分（人気帯・馬番・馬名・人気・単勝・理由）を表示する。
  Widget _buildHorse(MediumSelectionHorseModel horse) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 6),
                decoration: BoxDecoration(color: courseColor('medium'), borderRadius: BorderRadius.circular(5)),
                child: Text('${horse.band}帯', style: const TextStyle(fontSize: 10)),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text('${horse.horseNo}番 ${horse.horseName}', style: const TextStyle(fontSize: 12))),
              Text(
                '${horse.popularity6m}番人気・単勝${horse.winOdds6m.toStringAsFixed(1)}',
                style: const TextStyle(fontSize: 10, color: Colors.white70),
              ),
            ],
          ),
          Text(horse.reason, style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ],
      ),
    );
  }
}
