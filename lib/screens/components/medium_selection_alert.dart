// =============================================================================
// ファイル名   : medium_selection_alert.dart
// 概要         : medium コースの候補馬（サーバで計算した候補と理由）を表示する画面。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-12-01
// 最終更新日   : 2026-12-01
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/http/client.dart';
import '../../data/http/path.dart';
import '../../models/medium_selection_model.dart';
import '../../utility/functions.dart';

/// medium コースの候補馬の画面。
class MediumSelectionAlert extends ConsumerStatefulWidget {
  const MediumSelectionAlert({
    super.key,
    required this.userId,
    required this.date,
    required this.kaisuu,
    required this.basho,
    required this.day,
    required this.raceNumber,
    this.startTime = '',
  });

  final String userId;
  final String date;

  /// 20261201 発走時刻（not_ready の文を、発走の前と後で分けるのに使う）
  final String startTime;
  final String kaisuu;
  final String basho;
  final String day;
  final int raceNumber;

  @override
  ConsumerState<MediumSelectionAlert> createState() => _MediumSelectionAlertState();
}

/// medium コースの候補馬の画面の状態。
class _MediumSelectionAlertState extends ConsumerState<MediumSelectionAlert> {
  bool _isLoading = true;
  String? _message;
  MediumSelectionModel? _selection;

  /// 開いたときに、候補馬をサーバから読む。
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 候補馬をサーバから読む（サーバは保存済みを返す。無ければ発走6分前のデータから計算する）。
  Future<void> _load() async {
    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data =
          (await client.get(
                path: APIPath.getHorseOddsFinderMediumSelection,
                queryParameters: <String, dynamic>{
                  'user_id': widget.userId,
                  'date': widget.date,
                  'kaisuu': widget.kaisuu,
                  'basho': widget.basho,
                  'day': widget.day,
                  'race': widget.raceNumber.toString(),
                },
              ))
              as Map<String, dynamic>;
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        if (data['success'] == true && data['data'] is Map<String, dynamic>) {
          _selection = MediumSelectionModel.fromJson(data['data'] as Map<String, dynamic>);
        } else {
          _message = switch ((data['message'] ?? '').toString()) {
            // 20261201 発走を過ぎたレースでは「表示できません」にする（豊田さん）
            'not_ready' => mediumNotReadyMessage(date: widget.date, startTime: widget.startTime),
            'course_not_allowed' => 'このコースでは表示できません。',
            _ => '候補馬を取得できませんでした。',
          };
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _message = '通信に失敗しました。通信環境を確認してください。';
      });
    }
  }

  /// 候補馬の画面を組み立てる。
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
                Text('候補馬（${widget.raceNumber}R）', style: const TextStyle(fontSize: 12)),
                Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                Expanded(child: SingleChildScrollView(child: _buildContent())),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 読み込み中・案内の文・候補馬の一覧のどれかを表示する。
  Widget _buildContent() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    final MediumSelectionModel? selection = _selection;
    if (selection == null) {
      return Text(_message ?? '', style: const TextStyle(fontSize: 12, color: Colors.yellowAccent));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('発走6分前のオッズと過去の成績から選んだ候補です。', style: TextStyle(fontSize: 10, color: Colors.white70)),
        const SizedBox(height: 8),
        if (selection.selected.isEmpty)
          const Text('このレースは候補馬を選べませんでした。', style: TextStyle(fontSize: 12, color: Colors.yellowAccent)),
        ...selection.selected.map(_buildHorse),
        if (selection.note.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text('※ ${selection.note}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ],
      ],
    );
  }

  /// 候補馬1頭分（馬番・馬名・人気・単勝・理由）を表示する。
  Widget _buildHorse(MediumSelectionHorseModel horse) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 6),
                decoration: BoxDecoration(color: courseColor('medium'), borderRadius: BorderRadius.circular(5)),
                // child: Text('${horse.band}帯', style: const TextStyle(fontSize: 10)),   // 旧（〜20261215）
                child: const Text('候補', style: TextStyle(fontSize: 10)),   // @ANCHOR-20261215-MEDIUM-HIDE-BAND  よっしーさん 12/14：A帯・B帯は出さない（選び方を推測されないため）
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${horse.horseNo}番 ${horse.horseName}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                '${horse.popularity6m}番人気・単勝${horse.winOdds6m.toStringAsFixed(1)}',
                style: const TextStyle(fontSize: 10, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(horse.reason, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }
}
