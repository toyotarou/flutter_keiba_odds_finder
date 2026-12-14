// =============================================================================
// ファイル名   : total_forecast_display_alert.dart
// 概要         : 予想総括の画面。レース指標と、馬ごとの各指標（期待数値・AI 選出・過去データなど）をまとめて表示する。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-07-14
// 最終更新日   : 2026-11-17
// =============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../controllers/controllers_mixin.dart';
import '../../models/common/ai_response_recommend_horse_model.dart';
import '../../models/horse_model.dart';
import '../../models/odds_model.dart';
import '../../models/popularity_rank_odds_median_model.dart';
import '../../models/race_model.dart';
import '../../utility/functions.dart';
import '../parts/dashed_line_painter.dart';
import '../parts/horse_loading_indicator.dart';

/// 予想総括の画面。
class TotalForecastDisplayAlert extends ConsumerStatefulWidget {
  const TotalForecastDisplayAlert({
    this.overrideDate,
    this.overrideKaisuuBashoDay,
    this.overrideMedianModel,
    super.key,
    required this.displayList,
    required this.horseModelMap,
    required this.numToRankMap,
    required this.currentRaceModel,
    this.pickupHorse = '',
    required this.gapHorseNums,
    required this.upsetPickupHorseNums,
    required this.aiHorseList,
    this.upsetRaceValue,
    this.raceMetrics,
    this.raceMetricNotes,
    this.mediumBandByHorseNo,
  });

  /// 6分前オッズのリスト（オッズ昇順ソート済み）。
  final List<OddsModel> displayList;
  final Map<int, HorseModel> horseModelMap;
  final Map<int, int> numToRankMap;
  final RaceModel currentRaceModel;
  final String pickupHorse;
  final List<int> gapHorseNums;
  final List<int> upsetPickupHorseNums;
  final List<AiResponseRecommendHorseModel> aiHorseList;
  final int? upsetRaceValue;
  final Map<String, int?>? raceMetrics;

  /// 3指標の数字に添える言葉（「暫定」「E5」「参考・複勝オッズ」など）。サーバーが計算した値のときだけ入る。
  final Map<String, String>? raceMetricNotes;
  /// @ANCHOR-20261201-COURSE-FORECAST  medium コースのときだけ渡す：候補馬の 馬番 → 人気帯（A / B）。
  ///   渡されたときは、AI の印の代わりに候補馬の印を出し、馬眼力指数は読まない（AI が出した数字のため）。
  final Map<int, String>? mediumBandByHorseNo;
  final String? overrideDate;
  final String? overrideKaisuuBashoDay;
  final PopularityRankOddsMedianModel? overrideMedianModel;

  @override
  ConsumerState<TotalForecastDisplayAlert> createState() => _TotalForecastDisplayAlertState();
}

/// 予想総括の画面の状態。
class _TotalForecastDisplayAlertState extends ConsumerState<TotalForecastDisplayAlert>
    with ControllersMixin<TotalForecastDisplayAlert> {
  bool _isLoading = false;
  Timer? _loadingTimer;

  final ScrollController _scrollController = ScrollController();
  Timer? _repeatTimer;
  static const double _moveAmount = 18;
  static const int _tickMs = 16;
  Set<int> _highProbabilityPopularities = <int>{};
  Map<int, double?> _aiPickupIndexes = <int, double?>{};

  /// @ANCHOR-20261206-RENAME-CALIBRATED  予想総括の2列目に出す馬眼力指数（強化スコア）。馬番 → 点数・6頭の中の順位。
  ///   14〜18頭立ての1〜6番人気だけ（standard の黄色の箱と同じ計算 calcCalibratedYellowList）。それ以外の馬・レースは空。
  late final Map<int, ({double score, int bandRank})> _calibratedByHorseNo =
      <int, ({double score, int bandRank})>{
        for (final ({int horseNo, String odds, int popularityRank, double score, int bandRank}) e
            in calcCalibratedYellowList(widget.displayList))
          e.horseNo: (score: e.score, bandRank: e.bandRank),
      };

  /// @ANCHOR-20261206-HIDE-OLD-BAGANRIKI-INDEX  旧・馬眼力指数（AI が出した数字）を出すか。よっしーさん 12/5：画面から外す。コードは残す
  static const bool _showOldBaganrikiIndex = false;

  static const double _w0 = 60;
  static const double _w1 = 40;

  static Widget get _dashedDivider => SizedBox(
    width: double.infinity,
    height: 5,
    child: CustomPaint(
      painter: DashedLinePainter(
        color: Colors.white.withValues(alpha: 0.8),
        strokeWidth: 1,
        dashWidth: 1,
        dashSpace: 10,
      ),
    ),
  );

  /// 過去レース文脈では override 値を、通常は appParamState の値を使う。
  String get _effectiveDate => widget.overrideDate ?? appParamState.selectedScheduleDate;

  String get _effectiveKbd => widget.overrideKaisuuBashoDay ?? appParamState.selectedScheduleKaisuuBashoDay;

  ({String kaisuu, String basho, String day}) get _kbdParts {
    return parseKbdParts(_effectiveKbd);
  }

  /// 画面表示後に、予想総括に必要なデータを取得する。
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchAll());
  }

  /// タイマーとスクロールの制御を破棄する。
  @override
  void dispose() {
    _repeatTimer?.cancel();
    _loadingTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  /// ボタンを押している間、指定した処理を繰り返す。
  void _startRepeating(VoidCallback action) {
    _repeatTimer?.cancel();
    action();
    _repeatTimer = Timer.periodic(const Duration(milliseconds: _tickMs), (_) => action());
  }

  /// 繰り返しを止める。
  void _stopRepeating() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  /// 一覧を指定した量だけスクロールする。
  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) {
      return;
    }
    final ScrollPosition pos = _scrollController.position;
    final double newOffset = (_scrollController.offset + delta).clamp(0.0, pos.maxScrollExtent);
    _scrollController.jumpTo(newOffset);
  }

  /// AI が選んだ馬の馬番。
  Set<int> get _aiPickupNums => widget.aiHorseList.map((AiResponseRecommendHorseModel h) => h.num).toSet();

  // 「補充」の馬はAI選出の印は付けるが、おすすめ度（サーバーでは0）は出さない
  Map<int, String> get _aiPickupScores => <int, String>{
    for (final AiResponseRecommendHorseModel h in widget.aiHorseList)
      if (!h.fillSlot) h.num: h.score.toString(),
  };

  /// 予想総括に必要なデータ（高確率馬・馬眼力指数）をまとめて取得する。時間がかかるときだけ読み込み表示を出す。
  Future<void> _fetchAll() async {
    _loadingTimer?.cancel();
    // _loadingTimer = Timer(const Duration(milliseconds: 800), () {
    //   if (mounted) {
    //     setState(() => _isLoading = true);
    //   }
    // });   // 旧（〜20261214）0.8秒待ってから出していたため、早く読み終わると馬のアニメが一度も出なかった
    // @ANCHOR-20261214-HORSE-LOADING-NO-WAIT  読み込みを始めたら、すぐ馬のアニメを出す
    final DateTime shownAt = DateTime.now();   // @ANCHOR-20261214-HORSE-LOADING-MINIMUM  馬を出し始めた時刻
    if (mounted) {
      setState(() => _isLoading = true);
    }
    // await Future.wait(<Future<void>>[_fetchHighProbabilityHorses(), _fetchBaganrikiIndex()]);   // 旧（20261201 まで）
    // medium コースのときは、馬眼力指数（AI が出した数字）を読まない
    await Future.wait(<Future<void>>[
      _fetchHighProbabilityHorses(),
      // if (widget.mediumBandByHorseNo == null) _fetchBaganrikiIndex(),   // 旧（〜12/6）
      if (_showOldBaganrikiIndex && widget.mediumBandByHorseNo == null) _fetchBaganrikiIndex(),   // @ANCHOR-20261206-HIDE-OLD-BAGANRIKI-INDEX  出さない数字は、サーバにも取りに行かない（軽量化）
    ]);
    _loadingTimer?.cancel();
    _loadingTimer = null;
    // @ANCHOR-20261214-HORSE-LOADING-MINIMUM  出してから1秒たっていなければ、残りの時間だけ馬を見せてから中身を出す
    final Duration remaining = HorseLoadingIndicator.minimumDisplay - DateTime.now().difference(shownAt);
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  /// 過去データから見た、3着以内に入る確率が高い馬を取得する。
  Future<void> _fetchHighProbabilityHorses() async {
    final String date = _effectiveDate;
    final int race = widget.currentRaceModel.race;
    final (:String kaisuu, :String basho, :String day) = _kbdParts;
    try {
      final Map<int, String> result = await fetchHighProbabilityAnalysis(
        ref,
        date: date,
        kaisuu: kaisuu,
        basho: basho,
        day: day,
        race: race,
      );
      // analysis がある人気順位のみ Set に変換して保持する
      _highProbabilityPopularities = result.keys.toSet();
    } catch (e) {
      debugPrint('[TotalForecast] _fetchHighProbabilityHorses error: $e');
    }
  }

  /// 表示中のレースの馬眼力指数を取得する。
  Future<void> _fetchBaganrikiIndex() async {
    final String date = _effectiveDate;
    final int race = widget.currentRaceModel.race;
    final (:String kaisuu, :String basho, :String day) = _kbdParts;
    try {
      final Map<int, double?> result = await fetchBaganrikiIndexData(
        ref,
        date: date,
        kaisuu: kaisuu,
        basho: basho,
        day: day,
        race: race,
      );
      if (mounted) {
        setState(() {
          _aiPickupIndexes = result;
        });
      }
    } catch (e) {
      debugPrint('[TotalForecast] _fetchBaganrikiIndex error: $e');
    }
  }

  /// 予想総括の画面（レース指標・馬ごとの各指標）を組み立てる。
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      // return const Center(child: CircularProgressIndicator(color: Colors.yellowAccent));
      // 20261210 ぐるぐるを、馬が走るアニメーション（HorseLoadingIndicator）に変更
      return const Center(child: HorseLoadingIndicator());
    }

    final String mapKey = '${_effectiveDate}_$_effectiveKbd';
    final PopularityRankOddsMedianModel? medianModel =
        widget.overrideMedianModel ??
        () {
          final List<PopularityRankOddsMedianModel> list =
              appParamState.keepPopularityRankOddsMedianMap[mapKey] ?? <PopularityRankOddsMedianModel>[];
          final List<PopularityRankOddsMedianModel> filtered = list
              .where((PopularityRankOddsMedianModel e) => e.race == widget.currentRaceModel.race)
              .toList();
          return filtered.isNotEmpty ? filtered.first : null;
        }();

    final int pickupCount = widget.displayList.length <= 8
        ? 4
        : widget.displayList.length <= 13
        ? 5
        : 6;

    final Set<int> pickupPopularitySet = medianModel != null
        ? calcPickupPopularitySet(widget.displayList, medianModel, pickupCount)
        : <int>{};

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildHeader(),

            const SizedBox(height: 5),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: DefaultTextStyle(
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text('R${widget.currentRaceModel.race}'),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  widget.currentRaceModel.raceName,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                          Text('${widget.currentRaceModel.course} ${widget.currentRaceModel.dist}m'),
                        ],
                      ),
                    ),
                  ),
                ),

                Row(
                  children: <Widget>[
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => _startRepeating(() => _scrollBy(_moveAmount)),
                      onTapUp: (_) => _stopRepeating(),
                      onTapCancel: _stopRepeating,
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(child: Icon(Icons.arrow_downward, color: Colors.white)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => _startRepeating(() => _scrollBy(-_moveAmount)),
                      onTapUp: (_) => _stopRepeating(),
                      onTapCancel: _stopRepeating,
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(child: Icon(Icons.arrow_upward, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Divider(color: Colors.white.withValues(alpha: 0.5), thickness: 5),
            Expanded(
              child: Stack(
                children: <Widget>[
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5)),
                    child: DefaultTextStyle(
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      child: Column(
                        children: <Widget>[
                          _buildColumnHeader(),
                          Divider(color: Colors.white.withValues(alpha: 0.5), thickness: 2),
                          if (widget.upsetRaceValue != null) ...<Widget>[
                            Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (widget.upsetRaceValue == 0) Container(width: 20, height: 1, color: Colors.white),
                                  Text(
                                    '厳選穴レース',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: widget.upsetRaceValue == 1
                                          ? const Color(0xFFFBB6CE)
                                          : Colors.white.withValues(alpha: 0.4),
                                      decoration: widget.upsetRaceValue == 0
                                          ? TextDecoration.lineThrough
                                          : TextDecoration.none,
                                      decorationColor: Colors.white,
                                    ),
                                  ),
                                  if (widget.upsetRaceValue == 0) Container(width: 20, height: 1, color: Colors.white),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                          ],
                          if (widget.raceMetrics != null) ...<Widget>[
                            _buildRaceMetrics(widget.raceMetrics!),
                            const SizedBox(height: 4),
                          ],
                          Expanded(
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              itemCount: widget.displayList.length,
                              itemBuilder: (BuildContext context, int index) => _buildHorseItem(
                                index: index,
                                medianModel: medianModel,
                                pickupPopularitySet: pickupPopularitySet,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Positioned(
                    top: 50,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 20),
                      decoration: BoxDecoration(
                        color: Colors.orangeAccent.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text('6分前オッズを使用', style: TextStyle(fontSize: 10)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 画面上部の見出し（レース名など）を表示する。
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.only(top: 20, right: 15, left: 15),
      child: DefaultTextStyle(
        style: const TextStyle(fontSize: 12, color: Colors.white),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[Text(_effectiveDate), Text(appParamState.selectedScheduleKaisuuBashoDayName)],
        ),
      ),
    );
  }

  /// レース指標（波乱度・下位進入度・大穴進入度）を星の数で表示する。
  /// 値が null の項目は「未算出」と表示する。
  Widget _buildRaceMetrics(Map<String, int?> metrics) {
    String stars(int? v) => (v == null || v == 0) ? '' : '★' * v + '☆' * (5 - v);   // 0＝「対象外」は星を出さない
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(6),
      ),
      // @ANCHOR-20261206-METRICS-ALIGN  3つの見出しの頭をそろえる（12/5 実機 Pixel 6a で、添える言葉の有無で高さがずれていた）
      //   上端でそろえ、3つを同じ幅にする
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // _buildMetricItem('波乱度', metrics['波乱度'], stars(metrics['波乱度']), widget.raceMetricNotes?['波乱度']),
          // _buildMetricItem('下位進入度', metrics['下位進入度'], stars(metrics['下位進入度']), widget.raceMetricNotes?['下位進入度']),
          // _buildMetricItem('大穴進入度', metrics['大穴進入度'], stars(metrics['大穴進入度']), widget.raceMetricNotes?['大穴進入度']),   // 旧（〜12/6）
          Expanded(child: _buildMetricItem('波乱度', metrics['波乱度'], stars(metrics['波乱度']), widget.raceMetricNotes?['波乱度'])),
          Expanded(child: _buildMetricItem('下位進入度', metrics['下位進入度'], stars(metrics['下位進入度']), widget.raceMetricNotes?['下位進入度'])),
          Expanded(child: _buildMetricItem('大穴進入度', metrics['大穴進入度'], stars(metrics['大穴進入度']), widget.raceMetricNotes?['大穴進入度'])),
        ],
      ),
    );
  }

  /// レース指標1項目ぶん（見出し・数値・星・算出元の言葉）を表示する。
  Widget _buildMetricItem(String label, int? value, String stars, String? note) {
    return Column(
      children: <Widget>[
        Text(label, style: const TextStyle(fontSize: 9, color: Colors.white70)),
        const SizedBox(height: 2),
        Text(stars, style: const TextStyle(fontSize: 10, color: Colors.yellowAccent, letterSpacing: 1)),
        // 数字が無い項目は「未算出」
        // 0 は「対象外」（その人気帯の馬がいない）
        Text(value == null ? '未算出' : (value == 0 ? '対象外' : value.toString()), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        // 何から算出したか（「暫定」「E5」「参考・複勝オッズ」「時系列不足」など）。添える言葉があるときだけ出す
        // if (note != null) Text('（$note）', style: const TextStyle(fontSize: 8, color: Colors.white70)),   // 旧（〜20261214）@ANCHOR-20261214-HIDE-METRIC-NOTE  星の下の（暫定）（参考・複勝オッズ）などは出さない（豊田さん 12/14：不要な情報）
      ],
    );
  }

  /// 馬ごとの一覧の列見出しを表示する。
  Widget _buildColumnHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 5, horizontal: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'オッズ',
                  style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: Text(
                  // '期待数値',   // 旧（〜12/6）
                  calibratedScoreLabel,   // @ANCHOR-20261206-RENAME-CALIBRATED
                  style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: Text(
                  'AI判定',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: Text(
                  '過去合致',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),

          // Text('オッズ表示、期待数値の計算には発走6分前のオッズを使用しています。', style: TextStyle(color: Colors.greenAccent, fontSize: 10)),   // 旧（〜12/6）
          Text(
            // 'オッズ表示、$calibratedScoreLabelの計算には発走6分前のオッズを使用しています。$calibratedScoreLabelは14〜18頭立ての1〜6番人気だけに出ます。',   // 旧（〜20261214）
            // @ANCHOR-20261214-BANDS621  全頭のときの説明
            calibratedYellowAllHorses
                ? 'オッズ表示、$calibratedScoreLabelの計算には発走6分前のオッズを使用しています。$calibratedScoreLabelは全頭に出ます（印は上位$calibratedYellowReferenceTop頭）。'
                : 'オッズ表示、$calibratedScoreLabelの計算には発走6分前のオッズを使用しています。$calibratedScoreLabelは14〜18頭立ての1〜6番人気だけに出ます。',
            style: TextStyle(color: Colors.greenAccent, fontSize: 10),
          ),
        ],
      ),
    );
  }

  /// 馬1頭ぶんの行（人気・オッズ・各指標のバッジ）を表示する。
  Widget _buildHorseItem({
    required int index,
    required PopularityRankOddsMedianModel? medianModel,
    required Set<int> pickupPopularitySet,
  }) {
    final OddsModel item = widget.displayList[index];
    final int popularity = index + 1;
    final String horseName = widget.horseModelMap[item.num]?.name ?? '';
    final int? rank = widget.numToRankMap[item.num];
    // final bool isAiPickup = _aiPickupNums.contains(item.num);   // 旧（20261201 まで）
    // medium コースのときは、候補馬（A帯・B帯）に印を付ける
    final bool isAiPickup = (widget.mediumBandByHorseNo != null)
        ? widget.mediumBandByHorseNo!.containsKey(item.num)
        : _aiPickupNums.contains(item.num);
    final bool hasAnalysis = _highProbabilityPopularities.contains(popularity);
    // final bool isInHighlight = pickupPopularitySet.contains(popularity);
    //
    // String upsetScore = '';
    // if (medianModel != null) {
    //   final double medianDouble = double.tryParse(medianByRank(medianModel, popularity)) ?? 0;
    //   final double oddsVal = double.tryParse(item.odds) ?? 0;
    //   if (medianDouble > 0 && oddsVal > 0) {
    //     upsetScore = (medianDouble / oddsVal).toStringAsFixed(2);
    //   }
    // }   // 旧（〜12/6：2列目は期待数値）
    // @ANCHOR-20261206-RENAME-CALIBRATED  2列目は期待数値をやめて、馬眼力指数（強化スコア）にする（よっしーさん 12/5・豊田決定）
    //   値がある馬（14〜18頭立ての1〜6番人気）は黄色で出す。それ以外は「-」
    final ({double score, int bandRank})? calibrated = _calibratedByHorseNo[item.num];
    // final bool isInHighlight = calibrated != null;   // 旧（〜20261214）
    // @ANCHOR-20261214-BANDS621  全頭のときは、全体の上位6頭だけに印（数字は全頭に出す）
    final bool isInHighlight = calibrated != null && (!calibratedYellowAllHorses || calibrated.bandRank <= calibratedYellowReferenceTop);
    final String upsetScore = calibrated == null ? '' : calibrated.score.toStringAsFixed(2);

    String faultRatio = '';
    if (index + 1 < widget.displayList.length) {
      final double currentOdds = double.tryParse(item.odds) ?? 0;
      final double nextOdds = double.tryParse(widget.displayList[index + 1].odds) ?? 0;
      if (currentOdds != 0) {
        faultRatio = (nextOdds / currentOdds).toStringAsFixed(2);
      }
    }

    final String jockeyName = widget.horseModelMap[item.num]?.jockey ?? '';

    final Widget column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _dashedDivider,

        Container(
          decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.2)),
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),

          child: Column(
            children: <Widget>[
              Stack(
                children: <Widget>[
                  // if (_aiPickupIndexes[item.num] != null) ...<Widget>[   // 旧（〜12/6）
                  if (_showOldBaganrikiIndex && _aiPickupIndexes[item.num] != null) ...<Widget>[
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Stack(
                        children: <Widget>[
                          Text('馬眼力指数', style: TextStyle(fontSize: 8, color: Colors.white.withValues(alpha: 0.6))),
                          Container(
                            margin: const EdgeInsets.only(top: 10),
                            child: Transform(
                              alignment: Alignment.centerLeft,
                              transform: Matrix4.identity()..setEntry(0, 1, -0.8),
                              child: Text(
                                _aiPickupIndexes[item.num].toString(),
                                style: TextStyle(fontSize: 20, color: Colors.white.withValues(alpha: 0.6)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Container(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: _w0,
                          child: Text('$popularity番人気', style: const TextStyle(fontSize: 11, color: Colors.white)),
                        ),
                        SizedBox(
                          width: _w1,
                          child: Text('${item.num}番', style: const TextStyle(fontSize: 11, color: Colors.white)),
                        ),
                        Expanded(
                          child: Text(
                            horseName,
                            style: const TextStyle(fontSize: 12, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),

                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,

                        child: Text(item.odds, style: const TextStyle(fontSize: 12, color: Colors.white)),
                      ),
                    ),

                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: isInHighlight
                              ? Colors.yellowAccent.withValues(alpha: 0.1)
                              : Colors.white.withValues(alpha: 0.1),

                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          upsetScore.isEmpty ? '-' : upsetScore,
                          style: TextStyle(
                            fontSize: 12,
                            color: isInHighlight ? Colors.yellowAccent : Colors.white,
                            fontWeight: isInHighlight ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),

                    Expanded(child: isAiPickup ? _buildAiBadge(item.num) : const SizedBox.shrink()),
                    Expanded(child: hasAnalysis ? _buildPastBadge() : const SizedBox.shrink()),
                  ],
                ),
              ),

              if (appParamState.keepJockeyScoreMap[jockeyName] != null) ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text('ジョッキー名: $jockeyName', style: const TextStyle(fontSize: 10, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        _dashedDivider,

        if (faultRatio.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Builder(
              builder: (BuildContext context) {
                final bool isLarge = (double.tryParse(faultRatio) ?? 0) > 2.0;
                return Text(
                  '$faultRatio（オッズ断層）',
                  style: TextStyle(
                    fontSize: 11,
                    color: isLarge ? const Color(0xFFFBB6CE) : Colors.grey,
                    fontWeight: isLarge ? FontWeight.bold : FontWeight.normal,
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );

    if (rank == null) {
      return column;
    }

    return Stack(
      children: <Widget>[
        column,
        Positioned(
          bottom: 45,
          left: 5,
          child: Container(
            width: 32,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: raceRankColor(rank), borderRadius: BorderRadius.circular(3)),
            child: Text(
              '$rank着',
              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  /// AI が選んだ馬に、おすすめ度のバッジを表示する。
  Widget _buildAiBadge(int horseNum) {
    // medium コースのときは、候補馬の人気帯（A帯・B帯）を medium の色（2着の色）の枠で出す。おすすめ度は無い
    final String? mediumBand = widget.mediumBandByHorseNo?[horseNum];
    if (mediumBand != null) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(5),
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFC0C0C0)),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            // '$mediumBand帯',   // 旧（〜20261215）
            '候補',   // @ANCHOR-20261215-MEDIUM-HIDE-BAND  よっしーさん 12/14：A帯・B帯は出さない
            style: const TextStyle(fontSize: 9, color: Color(0xFFC0C0C0), fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
    return Center(
      child: Stack(
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(top: 5, right: 15, left: 5, bottom: 5),
            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFFFD700)),
              borderRadius: BorderRadius.circular(3),
            ),
            child: const Text(
              'AI',
              style: TextStyle(fontSize: 9, color: Color(0xFFFFD700), fontWeight: FontWeight.bold),
            ),
          ),
          if (_aiPickupScores[horseNum] != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Text(
                '${_aiPickupScores[horseNum]} %',
                style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  /// 過去データで好走している馬に付けるバッジを表示する。
  Widget _buildPastBadge() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.yellowAccent.withValues(alpha: 0.7)),
          borderRadius: BorderRadius.circular(3),
        ),
        child: const Text(
          '過去',
          style: TextStyle(fontSize: 9, color: Colors.yellowAccent, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
