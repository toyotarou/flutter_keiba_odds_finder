// =============================================================================
// ファイル名   : medium_selection_list_alert.dart
// 概要         : 管理メニュー（eternal で管理者の人だけ）から開く、medium コースの候補馬の一覧。
//                今選んでいる日付・会場の全レースについて、候補馬と理由をレースごとに並べる。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-12-01
// 最終更新日   : 2026-12-01
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../controllers/controllers_mixin.dart';
import '../../data/http/client.dart';
import '../../data/http/path.dart';
import '../../models/medium_selection_model.dart';
import '../../models/race_model.dart';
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
  bool _isLoading = true;

  /// 対象のレース（レース番号の小さい順）
  List<RaceModel> _races = <RaceModel>[];

  /// レース番号 → 候補馬（読めたとき）
  final Map<int, MediumSelectionModel> _selectionByRace = <int, MediumSelectionModel>{};

  /// レース番号 → 案内の文（まだ6分前になっていない・読めないなど）
  final Map<int, String> _messageByRace = <int, String>{};

  /// 開いたときに、今選んでいる日付・会場の全レースの候補馬を読む。
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  /// 全レースの候補馬を、1レースずつ順に読む（サーバに一度に負荷をかけないため）。
  Future<void> _loadAll() async {
    final String date = appParamState.selectedScheduleDate;
    final String kbd = appParamState.selectedScheduleKaisuuBashoDay;
    final List<RaceModel> races = List<RaceModel>.from(appParamState.keepRaceMap['${date}_$kbd'] ?? <RaceModel>[])
      ..sort((RaceModel a, RaceModel b) => a.race.compareTo(b.race));

    if (!mounted) {
      return;
    }
    setState(() => _races = races);

    if (date.isEmpty || kbd.isEmpty || races.isEmpty) {
      setState(() => _isLoading = false);
      return;
    }

    final (:String kaisuu, :String basho, :String day) = parseKbdParts(kbd);
    final HttpClient client = ref.read(httpClientProvider);
    for (final RaceModel race in races) {
      try {
        final Map<String, dynamic> data =
            (await client.get(
                  path: APIPath.getHorseOddsFinderMediumSelection,
                  queryParameters: <String, dynamic>{
                    'user_id': widget.loggedInUserId,
                    'date': date,
                    'kaisuu': kaisuu,
                    'basho': basho,
                    'day': day,
                    'race': race.race.toString(),
                  },
                ))
                as Map<String, dynamic>;
        if (!mounted) {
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
        if (!mounted) {
          return;
        }
        setState(() => _messageByRace[race.race] = '通信に失敗しました。');
      }
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  // 20261201 functions.dart の mediumNotReadyMessage に共通化したので使わない（豊田さん）
  // /// そのレースの発走時刻を過ぎているか。発走時刻が読めないときは、過ぎているものとして扱う（「そろうと表示」と出さないため）。
  // bool _isAfterStart(RaceModel race) {
  //   final DateTime? start = DateTime.tryParse('${race.date} ${race.startTime}');
  //   return start == null || DateTime.now().isAfter(start);
  // }

  /// 一覧の画面を組み立てる。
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
                Expanded(child: SingleChildScrollView(child: _buildContent())),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 案内の文、またはレースごとの候補馬を表示する。
  Widget _buildContent() {
    if (_races.isEmpty) {
      return Text(
        _isLoading ? '' : '日付と会場を選んでください。',
        style: const TextStyle(fontSize: 12, color: Colors.yellowAccent),
      );
    }
    final String venue = appParamState.selectedScheduleKaisuuBashoDayName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('${appParamState.selectedScheduleDate}　$venue', style: const TextStyle(fontSize: 11, color: Colors.white70)),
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
