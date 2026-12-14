// =============================================================================
// ファイル名   : functions.dart
// 概要         : 複数の画面で共通に使う処理（API 取得・AI 応答の解析・払戻金の的中判定・期待数値の計算など）。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-07-13
// 最終更新日   : 2026-11-17
// =============================================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../const/const.dart';
import '../data/http/client.dart';
import '../data/http/path.dart';
import '../models/common/ai_response_recommend_horse_model.dart';
import '../models/horse_model.dart';
import '../models/odds_model.dart';
import '../models/popularity_rank_odds_median_model.dart';
import '../models/race_analysis_model.dart';
import '../models/race_introspection_model.dart';
import '../models/race_result_history_model.dart';
import '../models/race_result_payout_model.dart';
import '../screens/parts/odds_finder_dialog.dart';

/// "kaisuu_basho_day" 形式の文字列を分解して named record で返す。
///
/// [kbd] は selectedScheduleKaisuuBashoDay の値で、"1_中京_1" のように
/// "回次_場所名_日目" を '_' 区切りで結合した文字列。
/// パーツが不足している場合は空文字を返す。
({String kaisuu, String basho, String day}) parseKbdParts(String kbd) {
  final List<String> parts = kbd.split('_');
  return (
    kaisuu: parts.isNotEmpty ? parts[0] : '',
    basho: parts.length > 1 ? parts[1] : '',
    day: parts.length > 2 ? parts[2] : '',
  );
}

/// races パラメータ（"date|kaisuu|basho|race" を "/" で複数結合）で払戻データを取得し
/// "${date}_${kaisuu}_${bashoCode}_${day}_${race}" をキーとする Map を返す。
///
/// ⚠️ マップキーには [RaceResultPayoutModel.bashoCode]（`json['basho_code']`）を使用する。
/// 呼び出し元で lookupKey を組み立てる際は同じフィールド値を使うこと。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<String, RaceResultPayoutModel>> fetchPayoutMap(WidgetRef ref, {required String racesParam}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(path: APIPath.getHorseOddsFinderRaceResultPayout, queryParameters: <String, dynamic>{'races': racesParam});
  final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
  final Map<String, RaceResultPayoutModel> map = <String, RaceResultPayoutModel>{};
  for (final dynamic item in dataList) {
    final RaceResultPayoutModel m = RaceResultPayoutModel.fromJson(item as Map<String, dynamic>);
    map['${m.date}_${m.kaisuu}_${m.bashoCode}_${m.day}_${m.race}'] = m;
  }
  return map;
}

/// races パラメータ（"date|kaisuu|basho|race" を "/" で複数結合）で払戻データを取得し
/// レスポンス順のまま List で返す。
///
/// キー引きが不要な呼び出し元（similar_races など）はこちらを使う。
/// キー引きが必要な場合は [fetchPayoutMap] を使うこと。
/// 通信エラーは呼び出し元に伝播する。
Future<List<RaceResultPayoutModel>> fetchPayoutList(WidgetRef ref, {required String racesParam}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(path: APIPath.getHorseOddsFinderRaceResultPayout, queryParameters: <String, dynamic>{'races': racesParam});
  final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
  return dataList.map((dynamic item) => RaceResultPayoutModel.fromJson(item as Map<String, dynamic>)).toList();
}

/// 馬名リストで過去戦績を取得し、馬名 → 戦績リスト の Map を返す。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<String, List<RaceResultHistoryModel>>> fetchBattleRecordsByName(
  WidgetRef ref, {
  required List<String> horseNames,
}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(
        path: APIPath.getHorseOddsFinderHorseBattleRecord,
        queryParameters: <String, dynamic>{'name': horseNames.join('/')},
      );
  final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
  final Map<String, List<RaceResultHistoryModel>> byName = <String, List<RaceResultHistoryModel>>{};
  for (final dynamic item in dataList) {
    final RaceResultHistoryModel m = RaceResultHistoryModel.fromJson(item as Map<String, dynamic>);
    byName.putIfAbsent(m.name, () => <RaceResultHistoryModel>[]).add(m);
  }
  return byName;
}

/// HorseModel リストと対象日付から、馬番 → 着順（3着以内のみ、圏外は null）の Map を返す。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<int, int?>> fetchFinishingPositionMap(
  WidgetRef ref, {
  required List<HorseModel> horses,
  required String date,
}) async {
  final List<String> horseNames = horses.map((HorseModel e) => e.name).where((String n) => n.isNotEmpty).toList();
  if (horseNames.isEmpty) {
    return <int, int?>{};
  }
  final Map<String, List<RaceResultHistoryModel>> byName = await fetchBattleRecordsByName(ref, horseNames: horseNames);
  final Map<int, int?> map = <int, int?>{};
  for (final HorseModel horse in horses) {
    final List<RaceResultHistoryModel> records = byName[horse.name] ?? <RaceResultHistoryModel>[];
    final RaceResultHistoryModel? record = records.where((RaceResultHistoryModel r) => r.date == date).firstOrNull;
    if (record != null) {
      final int pos = record.finishingPosition;
      map[horse.num] = pos >= 1 ? pos : null;
    }
  }
  return map;
}

/// date / kaisuu / basho / day / race で一致する RaceIntrospectionModel を返す。
///
/// 呼び出し元はすべて数値コード（ScheduleModel.basho / SummaryModel.basho 等）を渡すため、
/// RaceIntrospectionModel.bashoCode（数値コード）と比較する。
/// RaceIntrospectionModel.basho は場所名（例: "新潟"）なので混同しないこと。
RaceIntrospectionModel? findRaceIntrospection(
  Map<String, RaceIntrospectionModel> map, {
  required String date,
  required int kaisuu,
  required String basho,
  required int day,
  required int race,
}) {
  return map.values
      .where(
        (RaceIntrospectionModel e) =>
            e.date == date && e.kaisuu == kaisuu && e.bashoCode == basho && e.day == day && e.race == race,
      )
      .firstOrNull;
}

/// 着順に応じた色を返す。
Color raceRankColor(int? rank, {double alpha = 0.5, Color fallback = Colors.transparent}) => switch (rank) {
  1 => const Color(0xFFFFD700).withValues(alpha: alpha),
  2 => const Color(0xFFC0C0C0).withValues(alpha: alpha),
  3 => const Color(0xFFCD7F32).withValues(alpha: alpha),
  _ => fallback,
};

/// @ANCHOR-20261201-COURSE-COLOR  コースの色（ホーム画面右上の枠・利用者リストのコースのボタンで使う）。
/// special＝赤系、premium＝1着の色、medium＝2着の色、standard（空欄を含む）＝3着の色（豊田さん 12/1）。
Color courseColor(String course, {double alpha = 0.5}) => switch (course) {
  'special' => Colors.redAccent.withValues(alpha: alpha),
  'premium' => raceRankColor(1, alpha: alpha),
  'medium' => raceRankColor(2, alpha: alpha),
  _ => raceRankColor(3, alpha: alpha),
};

/// 人気順位に対応する過去中央値オッズを返す（rank は 1 始まり）。
String medianByRank(PopularityRankOddsMedianModel model, int rank) {
  final List<String> medians = <String>[
    model.median01,
    model.median02,
    model.median03,
    model.median04,
    model.median05,
    model.median06,
    model.median07,
    model.median08,
    model.median09,
    model.median10,
    model.median11,
    model.median12,
    model.median13,
    model.median14,
    model.median15,
    model.median16,
    model.median17,
    model.median18,
  ];
  if (rank < 1 || rank > medians.length) {
    return '';
  }
  return medians[rank - 1];
}

/// 6分前オッズを昇順に並べ、馬番 → 人気順位（1始まり）のマップを返す。
Map<int, int> buildSixMinRankMap(Map<int, String> sixMinOddsMap) {
  final List<MapEntry<int, double>> sorted =
      sixMinOddsMap.entries
          .map((MapEntry<int, String> e) => MapEntry<int, double>(e.key, double.tryParse(e.value) ?? double.infinity))
          .toList()
        ..sort((MapEntry<int, double> a, MapEntry<int, double> b) => a.value.compareTo(b.value));
  return <int, int>{for (int i = 0; i < sorted.length; i++) sorted[i].key: i + 1};
}

/// 期待数値スコア（過去中央値オッズ ÷ 現在オッズ）の上位 pickupCount 頭の
/// displayList 内インデックス（1始まり）を Set で返す。
///
/// sixMinOddsMap を渡すと 6分前オッズ基準でスコアを計算する（予想総括ダイアログ用）。
/// 省略した場合は displayList のオッズと順位をそのまま使う（メイン行・選択タイミング基準）。
/// score > 1.0 → 過去より割安、score < 1.0 → 過去より割高。
Set<int> calcPickupPopularitySet(
  List<OddsModel> displayList,
  PopularityRankOddsMedianModel medianModel,
  int pickupCount, {
  Map<int, String>? sixMinOddsMap,
}) {
  final Map<int, int> sixMinRankMap = (sixMinOddsMap != null && sixMinOddsMap.isNotEmpty)
      ? buildSixMinRankMap(sixMinOddsMap)
      : <int, int>{};

  final List<MapEntry<int, double>> scored = displayList.asMap().entries.map((MapEntry<int, OddsModel> e) {
    final int displayRank = e.key + 1;
    final int medianRank = sixMinRankMap[e.value.num] ?? displayRank;

    final double? parsedSixMin = double.tryParse(sixMinOddsMap?[e.value.num] ?? '');
    final double oddsVal = (parsedSixMin != null && parsedSixMin > 0)
        ? parsedSixMin
        : (double.tryParse(e.value.odds) ?? 0);

    double score = 0;
    if (oddsVal > 0) {
      final double median = double.tryParse(medianByRank(medianModel, medianRank)) ?? 0;
      if (median > 0) {
        score = median / oddsVal;
      }
    }
    return MapEntry<int, double>(displayRank, score);
  }).toList()..sort((MapEntry<int, double> a, MapEntry<int, double> b) => b.value.compareTo(a.value));

  return scored.take(pickupCount).map((MapEntry<int, double> e) => e.key).toSet();
}

/// getHorseOddsFinderHighProbabilityHorses API を呼び出し、
/// 人気順位 → analysis テキスト（空でないもののみ）の Map を返す。
///
/// レスポンスには同日の他レース・他開催分も含まれるため、
/// race / kaisuu / basho / day の全条件で絞り込んでから返す。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<int, String>> fetchHighProbabilityAnalysis(
  WidgetRef ref, {
  required String date,
  required String kaisuu,
  required String basho,
  required String day,
  required int race,
}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(
        path: APIPath.getHorseOddsFinderHighProbabilityHorses,
        queryParameters: <String, dynamic>{
          'date': date,
          'kaisuu': kaisuu,
          'basho': basho,
          'day': day,
          'race': race.toString(),
        },
      );
  final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
  final Map<int, String> result = <int, String>{};
  for (final dynamic item in dataList) {
    final RaceAnalysisModel m = RaceAnalysisModel.fromJson(item as Map<String, dynamic>);
    // 同日他レース・他開催のデータが混入しないよう全キーで絞り込む
    if (m.race == race && m.kaisuu == kaisuu && m.basho == basho && m.day == day) {
      for (final HorseOddsFinderSimilarRaceHorseModel horse in m.horses) {
        if (horse.analysis.isNotEmpty) {
          result[horse.popularityRank] = horse.analysis;
        }
      }
    }
  }
  return result;
}

/// AI分析APIを呼び出し、レスポンスの data フィールドを返す。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<String, dynamic>> fetchAiAnalysisData(
  WidgetRef ref, {
  required String date,
  required String kaisuu,
  required String basho,
  required String day,
  required int race,
  required List<int> gapHorseNums,
  required List<int> upsetPickupHorseNums,
  // true のときは保存済みの結果だけを返してもらう（AIは呼ばない。未保存なら not_ready）
  bool cacheOnly = false,
}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(
        path: APIPath.getHorseOddsFinderAiAnalysis,
        queryParameters: <String, dynamic>{
          'date': date,
          'kaisuu': kaisuu,
          'basho': basho,
          'day': day,
          'race': race.toString(),
          'gapHorseNums': gapHorseNums.join('|'),
          'upsetPickupHorseNums': upsetPickupHorseNums.join('|'),
          if (cacheOnly) 'cacheOnly': '1',
        },
      );
  return (response as Map<String, dynamic>)['data'] as Map<String, dynamic>? ?? <String, dynamic>{};
}

/// DeepSeek（第2AI）分析APIを呼び出し、レスポンスの data フィールドを返す。
/// data が Map の場合はそのまま返し、List の場合は先頭要素を返す。
Future<Map<String, dynamic>> fetchSecondAiOpinionData(
  WidgetRef ref, {
  required String date,
  required String kaisuu,
  required String basho,
  required String day,
  required int race,
  // true のときは保存済みの結果だけを返してもらう（AIは呼ばない。未保存なら not_ready）
  bool cacheOnly = false,
}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(
        path: APIPath.getHorseOddsFinderSecondAiOpinion,
        queryParameters: <String, dynamic>{
          'date': date,
          'kaisuu': kaisuu,
          'basho': basho,
          'day': day,
          'race': race.toString(),
          if (cacheOnly) 'cacheOnly': '1',
        },
      );
  final dynamic data = (response as Map<String, dynamic>)['data'];
  if (data is Map<String, dynamic>) {
    return data;
  }
  if (data is List<dynamic> && data.isNotEmpty) {
    return data.first as Map<String, dynamic>? ?? <String, dynamic>{};
  }
  return <String, dynamic>{};
}

/// [fetchAiAnalysisByDate] の応答を引くキーを作る。
/// サーバーとFlutterで "05" / 5 のような表記ゆれがあっても一致するよう、数値にできる部分は数値に揃える。
String aiByDateKey({
  required String date,
  required String kaisuu,
  required String basho,
  required String day,
  required String race,
}) {
  String n(String v) => (int.tryParse(v) ?? v).toString();
  return '${date}_${n(kaisuu)}_${n(basho)}_${n(day)}_${n(race)}';
}

/// 1日分の AI 結果（1st / 2nd）を、保存済みの結果だけからまとめて取得する。
/// サーバー側で AI は呼ばない（未保存のレースは first_analysis_text / second が null）。
/// 戻り値のキーは [aiByDateKey] で作ったもの。値は API の1件分
/// （'first_analysis_text': String?、'second': 2nd AI の応答と同じ形の Map または null）。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<String, Map<String, dynamic>>> fetchAiAnalysisByDate(WidgetRef ref, {required String date}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(path: APIPath.getHorseOddsFinderAiAnalysisByDate, queryParameters: <String, dynamic>{'date': date});
  final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
  final Map<String, Map<String, dynamic>> map = <String, Map<String, dynamic>>{};
  for (final dynamic item in dataList) {
    final Map<String, dynamic> m = item as Map<String, dynamic>;
    final String key = aiByDateKey(
      date: date,
      kaisuu: '${m['kaisuu']}',
      basho: '${m['basho_code']}',
      day: '${m['day']}',
      race: '${m['race']}',
    );
    map[key] = m;
  }
  return map;
}

/// analysis_text から「厳選穴レース」の値を取得する。
/// テキストの先頭行が "厳選穴レース|{数値}" の形式であれば {数値} を返す。
/// 該当しない場合は null を返す。
int? parseUpsetRaceValue(String text) {
  for (final String line in text.split('\n')) {
    final String trimmed = line.trim();
    if (trimmed.startsWith('厳選穴レース|')) {
      return int.tryParse(trimmed.substring('厳選穴レース|'.length).trim());
    }
  }
  return null;
}

/// analysis_text から波乱度・下位進入度・大穴進入度を取得する。
/// 「レース指標|波乱度: X|下位進入度: X|大穴進入度: X」の行を解析して返す。
/// 数字でない項目は null（画面では「未算出」と表示する）。
/// レース指標の行そのものが無いときは null を返す（何も表示しない）。
Map<String, int?>? parseRaceMetrics(String text) {
  for (final String line in text.split('\n')) {
    final String trimmed = line.trim();
    if (trimmed.startsWith('レース指標|')) {
      final List<String> parts = trimmed.split('|');
      int? extract(String key) {
        for (final String p in parts) {
          if (p.startsWith(key)) {
            // 人気帯の馬がいないときは「対象外」（0 で受け取り、画面で「対象外」と出す。点数の0ではない）
            if (p.substring(key.length).trim() == '対象外') {
              return 0;
            }
            final int? v = int.tryParse(p.substring(key.length).trim());
            return (v != null && v >= 1 && v <= 5) ? v : null;
          }
        }
        return null;
      }

      return <String, int?>{'波乱度': extract('波乱度: '), '下位進入度': extract('下位進入度: '), '大穴進入度': extract('大穴進入度: ')};
    }
  }
  return null;
}

/// API 応答の race_metrics（{"波乱度":x,"下位進入度":y,"大穴進入度":z}）を Map<String,int?> に変換する。
///
/// 1st AI テキストを再パースする parseRaceMetrics と違い、
/// サーバーが確定させた値をそのまま受け取るために使う。
/// 数字でない項目は null（画面で「未算出」）。race_metrics が Map でないときだけ null を返す。
Map<String, int?>? parseRaceMetricsJson(dynamic raw) {
  if (raw is! Map) {
    return null;
  }

  int? pick(String key) {
    final dynamic v = raw[key];
    // 人気帯の馬がいないときは「対象外」（0 で受け取り、画面で「対象外」と出す。点数の0ではない）
    if (v == '対象外') {
      return 0;
    }
    int? n;
    if (v is num) {
      n = v.toInt();
    } else if (v is String) {
      n = int.tryParse(v);
    }
    return (n != null && n >= 1 && n <= 5) ? n : null;
  }

  return <String, int?>{'波乱度': pick('波乱度'), '下位進入度': pick('下位進入度'), '大穴進入度': pick('大穴進入度')};
}

/// \n\n 区切りでも \n 区切りでも動作するよう、馬番：の出現位置でブロックを分割する。
List<AiResponseRecommendHorseModel> parseAnalysisText(String text) {
  final RegExp horseStart = RegExp(r'馬番：\d+');
  final List<RegExpMatch> matches = horseStart.allMatches(text).toList();
  if (matches.isEmpty) {
    return <AiResponseRecommendHorseModel>[];
  }

  final List<String> blocks = <String>[];
  for (int i = 0; i < matches.length; i++) {
    final int start = matches[i].start;
    final int end = i + 1 < matches.length ? matches[i + 1].start : text.length;
    blocks.add(text.substring(start, end).trim());
  }

  return blocks.map((String block) {
    final int reasonIdx = block.indexOf('選出理由：');
    final String reason = reasonIdx != -1 ? block.substring(reasonIdx + '選出理由：'.length).trim() : '';
    final String meta = reasonIdx != -1 ? block.substring(0, reasonIdx) : block;

    String extract(String key) {
      final int idx = meta.indexOf(key);
      if (idx == -1) {
        return '';
      }
      final int start = idx + key.length;
      final int end = meta.indexOf('、', start);
      return (end == -1 ? meta.substring(start) : meta.substring(start, end)).trim();
    }

    return AiResponseRecommendHorseModel(
      num: int.tryParse(extract('馬番：')) ?? 0,
      name: extract('馬名：'),
      popularity: extract('人気順: '),
      odds: extract('6分前オッズ: '),
      score: int.tryParse(extract('おすすめ度: ')) ?? 0,
      reason: reason,
    );
  }).toList();
}

/// 払戻データから入賞3頭の馬番セットを返す（三連単 → 三連複の順で試みる）。
Set<int> extractResultNumsFromPayout(RaceResultPayoutModel payout) {
  for (final String raw in <String>[payout.trifecta, payout.trio]) {
    final String numsPart = raw.split('/').first.split('|').first;
    if (numsPart.contains('-')) {
      final Set<int> nums = numsPart.split('-').map((String s) => int.tryParse(s.trim())).whereType<int>().toSet();
      if (nums.length == 3) {
        return nums;
      }
    }
  }
  return <int>{};
}

/// 払戻の組み合わせ（"1-5-14" など）の馬番がすべて [hitNums] に含まれるか。順序は問わない。
///
/// [hitNums] が空、または馬番として読めない要素がある場合は false。
bool isPayoutComboHit(String combo, Set<int> hitNums) {
  if (hitNums.isEmpty) {
    return false;
  }

  final List<int?> nums = combo.split('-').map((String e) => int.tryParse(e.trim())).toList();
  if (nums.isEmpty || nums.contains(null)) {
    return false;
  }

  return nums.every((int? n) => hitNums.contains(n));
}

/// 馬のリストから、馬番 → 枠番の Map を作る。枠連の判定（[isWakuComboHit] / [findMaxHitPayout]）に使う。
Map<int, int> buildNumToWakuMap(Iterable<HorseModel> horses) => <int, int>{
  for (final HorseModel h in horses) h.num: h.waku,
};

/// 枠連の組み合わせ（"3-6" など。枠番）が、合致した馬 [hitNums] の枠番で成り立つか。
///
/// [numToWaku] は馬番 → 枠番。合致した馬のうち 2頭（別の馬）の枠番が、組み合わせの 2つの枠と一致すれば true
/// （同枠の組み合わせ "3-3" は、その枠の馬が 2頭合致している場合のみ）。
/// 枠番が分からない（[numToWaku] が空など）ときは false。
bool isWakuComboHit(String combo, Set<int> hitNums, Map<int, int> numToWaku) {
  final List<int?> frames = combo.split('-').map((String e) => int.tryParse(e.trim())).toList();
  if (frames.length != 2 || frames.contains(null)) {
    return false;
  }

  final List<int> hitFrames = <int>[
    for (final int n in hitNums)
      if (numToWaku[n] != null) numToWaku[n]!,
  ];

  final int first = frames[0]!;
  final int second = frames[1]!;
  if (first == second) {
    return hitFrames.where((int w) => w == first).length >= 2;
  }
  return hitFrames.contains(first) && hitFrames.contains(second);
}

/// 合致した馬番 [hitNums] だけで成り立つ払戻のうち、最高金額とその券種名を返す。
///
/// 枠連は枠番で払い戻されるため、馬番 → 枠番の [numToWaku] があるときだけ対象にする。成り立つ払戻が無ければ null。
({String name, int amount})? findMaxHitPayout(
  RaceResultPayoutModel payout,
  Set<int> hitNums, {
  Map<int, int> numToWaku = const <int, int>{},
}) {
  final List<(String, String)> tickets = <(String, String)>[
    ('単勝', payout.tan),
    ('複勝', payout.fuku),
    ('枠連', payout.waku),
    ('馬連', payout.umaren),
    ('ワイド', payout.wide),
    ('馬単', payout.umatan),
    ('三連複', payout.trio),
    ('三連単', payout.trifecta),
  ];

  ({String name, int amount})? best;
  for (final (String name, String raw) in tickets) {
    for (final String entry in raw.split('/')) {
      final List<String> parts = entry.split('|');
      final bool isHit = name == '枠連'
          ? isWakuComboHit(parts.first, hitNums, numToWaku)
          : isPayoutComboHit(parts.first, hitNums);
      if (parts.length < 2 || !isHit) {
        continue;
      }

      final int amount = int.tryParse(parts[1].trim().replaceAll(',', '')) ?? 0;
      if (best == null || amount > best.amount) {
        best = (name: name, amount: amount);
      }
    }
  }
  return best;
}

/// そのレースの全券種の払戻のうち、最高金額とその券種名を返す（的中・合致は問わない）。
///
/// 通常は三連単になる。払戻データが空などで金額が読めなければ null。
({String name, int amount})? findMaxPayout(RaceResultPayoutModel payout) {
  final List<(String, String)> tickets = <(String, String)>[
    ('単勝', payout.tan),
    ('複勝', payout.fuku),
    ('枠連', payout.waku),
    ('馬連', payout.umaren),
    ('ワイド', payout.wide),
    ('馬単', payout.umatan),
    ('三連複', payout.trio),
    ('三連単', payout.trifecta),
  ];

  ({String name, int amount})? best;
  for (final (String name, String raw) in tickets) {
    for (final String entry in raw.split('/')) {
      final List<String> parts = entry.split('|');
      if (parts.length < 2) {
        continue;
      }

      final int amount = int.tryParse(parts[1].trim().replaceAll(',', '')) ?? 0;
      if (amount > 0 && (best == null || amount > best.amount)) {
        best = (name: name, amount: amount);
      }
    }
  }
  return best;
}

/// 振り返りテキストの "## ピックアップ" セクションから、ピックアップした馬の馬番を返す。
///
/// 行の形式: "○14番 タガノゲイル" / "○4 マーノマエストロ" / "5番 ブライトスクリプト"
/// セクションが無い場合は空の Set を返す。
Set<int> extractPickupNums(String introspection) {
  final Set<int> nums = <int>{};
  bool inPickup = false;
  for (final String line in introspection.split('\n')) {
    final String trimmed = line.trim();
    if (trimmed == '## ピックアップ') {
      inPickup = true;
      continue;
    }
    if (!inPickup) {
      continue;
    }
    if (trimmed.startsWith('## ')) {
      break;
    }
    final RegExpMatch? m = RegExp(r'^[○◯]?\s*(\d+)').firstMatch(trimmed);
    if (m != null) {
      nums.add(int.parse(m.group(1)!));
    }
  }
  return nums;
}

/// 振り返りテキストから "## 結果" セクションの最初の非空行を返す。
///
/// 振り返りテキストは "## セクション名\n内容" の形式で構成されている。
/// "## 結果" が見つかれば次の "## " まで走査し、最初の非空行を返す。
/// セクションが存在しない場合や空の場合は null を返す。
String? extractResultLine(String introspection) {
  final List<String> lines = introspection.split('\n');
  bool inResult = false;
  for (final String line in lines) {
    final String trimmed = line.trim();
    if (trimmed == '## 結果') {
      inResult = true;
      continue;
    }
    if (inResult) {
      if (trimmed.startsWith('## ')) {
        break;
      }
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
  }
  return null;
}

/// 馬眼力指数APIを呼び出し、馬番 → baganriki_index の Map を返す。
/// 通信エラーは呼び出し元に伝播する。
Future<Map<int, double?>> fetchBaganrikiIndexData(
  WidgetRef ref, {
  required String date,
  required String kaisuu,
  required String basho,
  required String day,
  required int race,
}) async {
  final dynamic response = await ref
      .read(httpClientProvider)
      .get(
        path: APIPath.getHorseOddsFinderBaganrikiIndex,
        queryParameters: <String, dynamic>{
          'date': date,
          'kaisuu': kaisuu,
          'basho_code': basho,
          'day': day,
          'race': race.toString(),
        },
      );
  final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
  return <int, double?>{
    for (final dynamic item in dataList)
      (item as Map<String, dynamic>)['num'] as int: (item['baganriki_index'] as num?)?.toDouble(),
  };
}

// ============================================================
// オッズ計算ユーティリティ（複数画面から共用）
// ============================================================

/// selectedTiming と オッズリストから表示に使うminutesBeforeStartを解決する。
int? resolveFilterMinutes(String selectedTiming, List<OddsModel> oddsModelList, int firstTiming) {
  if (selectedTiming.isNotEmpty) {
    if (selectedTiming == kOddsTimingLastLabel) {
      return kOddsTimingLast;
    }
    final int parsed = int.tryParse(selectedTiming) ?? 0;
    if (parsed == firstTiming) {
      return oddsModelList.any((OddsModel e) => e.minutesBeforeStart == firstTiming) ? firstTiming : kOddsTimingFirst;
    }
    return parsed;
  }
  if (oddsModelList.any((OddsModel e) => e.minutesBeforeStart == kOddsTimingLast)) {
    return kOddsTimingLast;
  }
  if (oddsModelList.isNotEmpty && oddsModelList.every((OddsModel e) => e.minutesBeforeStart == kOddsTimingFirst)) {
    return kOddsTimingFirst;
  }
  final List<int> validValues =
      oddsModelList.map((OddsModel e) => e.minutesBeforeStart).where((int v) => v >= 0).toList()..sort();
  return validValues.isNotEmpty ? validValues.first : null;
}

/// 特定レースのオッズリストを selectedTiming に基づいて絞り込み・ソートして返す。
List<OddsModel> buildOddsDisplayList({
  required List<OddsModel> oddsForRace,
  required String selectedTiming,
  required String configFirstKey,
}) {
  final int firstTiming = int.tryParse(configFirstKey) ?? 0;
  final int? filterMinutes = resolveFilterMinutes(selectedTiming, oddsForRace, firstTiming);
  return (filterMinutes != null
          ? oddsForRace.where((OddsModel e) => e.minutesBeforeStart == filterMinutes).toList()
          : oddsForRace)
      .where((OddsModel e) => (double.tryParse(e.odds) ?? 0) > 0)
      .toList()
    ..sort((OddsModel a, OddsModel b) => (double.tryParse(a.odds) ?? 0).compareTo(double.tryParse(b.odds) ?? 0));
}

/// オッズの大きな断絶がある馬番リストを返す。
List<int> calcOddsGapHorseNums(List<OddsModel> oddsForRace) {
  if (!oddsForRace.any((OddsModel e) => e.minutesBeforeStart == kOddsTimingFirst) ||
      !oddsForRace.any((OddsModel e) => e.minutesBeforeStart == kOddsJudgeTiming)) {
    return <int>[];
  }
  final List<OddsModel> sixMinList =
      oddsForRace
          .where((OddsModel e) => e.minutesBeforeStart == kOddsJudgeTiming && (double.tryParse(e.odds) ?? 0) > 0)
          .toList()
        ..sort((OddsModel a, OddsModel b) => (double.tryParse(a.odds) ?? 0).compareTo(double.tryParse(b.odds) ?? 0));
  final List<int> gapHorseNums = <int>[];
  for (int i = 0; i < sixMinList.length - 1; i++) {
    final double oddsA = double.tryParse(sixMinList[i].odds) ?? 0;
    final double oddsB = double.tryParse(sixMinList[i + 1].odds) ?? 0;
    if (oddsA <= 0) {
      continue;
    }
    if (oddsB / oddsA > 2.0) {
      gapHorseNums.add(sixMinList[i].num);
    }
  }
  return gapHorseNums;
}

/// 波乱馬ピックアップの馬番リストを返す。
List<int> calcUpsetPickupHorseNums({
  required List<OddsModel> oddsForRace,
  required PopularityRankOddsMedianModel? medianModel,
  required List<OddsModel> displayList,
}) {
  if (!oddsForRace.any((OddsModel e) => e.minutesBeforeStart == kOddsTimingFirst) ||
      !oddsForRace.any((OddsModel e) => e.minutesBeforeStart == kOddsJudgeTiming)) {
    return <int>[];
  }
  if (medianModel == null) {
    return <int>[];
  }
  final Map<int, String> sixMinOddsMap = <int, String>{
    for (final OddsModel o in oddsForRace.where((OddsModel e) => e.minutesBeforeStart == kOddsJudgeTiming))
      o.num: o.odds,
  };
  final List<OddsModel> sixMinSortedList = sixMinOddsMap.isEmpty
      ? displayList
      : (List<OddsModel>.from(displayList)..sort((OddsModel a, OddsModel b) {
          final double aOdds = double.tryParse(sixMinOddsMap[a.num] ?? '') ?? double.infinity;
          final double bOdds = double.tryParse(sixMinOddsMap[b.num] ?? '') ?? double.infinity;
          return aOdds.compareTo(bOdds);
        }));
  final int pickupCount = sixMinSortedList.length <= 8
      ? 4
      : sixMinSortedList.length <= 13
      ? 5
      : 6;
  final Set<int> pickupPopularitySet = calcPickupPopularitySet(
    sixMinSortedList,
    medianModel,
    pickupCount,
    sixMinOddsMap: sixMinOddsMap,
  );
  return <int>[
    for (int i = 0; i < sixMinSortedList.length; i++)
      if (pickupPopularitySet.contains(i + 1)) sixMinSortedList[i].num,
  ];
}

/// oddsMap から特定レースのオッズリストを返す。
List<OddsModel> buildOddsForRace(Map<String, List<OddsModel>> oddsMap, String mapKey, int race) =>
    (oddsMap[mapKey] ?? <OddsModel>[]).where((OddsModel e) => e.race == race).toList();

/// horseMap から特定レースの 馬番→HorseModel マップを返す。
Map<int, HorseModel> buildHorseModelMap(Map<String, List<HorseModel>> horseMap, String mapKey, int race) =>
    <int, HorseModel>{
      for (final HorseModel e in (horseMap[mapKey] ?? <HorseModel>[]).where((HorseModel e) => e.race == race)) e.num: e,
    };

/// oddsForRace から 6分前オッズのリスト（オッズ昇順）を返す。データがない場合は fallbackList を返す。
List<OddsModel> buildSixMinDisplayList(List<OddsModel> oddsForRace, List<OddsModel> fallbackList) {
  final List<OddsModel> list = oddsForRace.where((OddsModel e) => e.minutesBeforeStart == kOddsJudgeTiming).toList()
    ..sort((OddsModel a, OddsModel b) {
      final double aOdds = double.tryParse(a.odds) ?? double.infinity;
      final double bOdds = double.tryParse(b.odds) ?? double.infinity;
      return aOdds.compareTo(bOdds);
    });
  return list.isNotEmpty ? list : fallbackList;
}

/// keepPopularityRankOddsMedianMap から特定レースの中央値モデルを返す。
PopularityRankOddsMedianModel? lookupMedianModel(
  Map<String, List<PopularityRankOddsMedianModel>> medianMap,
  String mapKey,
  int race,
) {
  final List<PopularityRankOddsMedianModel> list = (medianMap[mapKey] ?? <PopularityRankOddsMedianModel>[])
      .where((PopularityRankOddsMedianModel e) => e.race == race)
      .toList();
  return list.isNotEmpty ? list.first : null;
}

/// merged_horses JSON リストを AiResponseRecommendHorseModel リストに変換する。
/// PHP の _mergeAiResults が返す構造に対応する。
/// num が 0 以下の不正な要素は除外する。
List<AiResponseRecommendHorseModel> parseMergedHorses(List<dynamic> list) {
  // 【型に寛容にしている理由】
  //   PHP 側の統合おすすめ度は round(min(100.0, 両AI平均 + 5), 1) で算出される float。
  //   json_encode は 85.0 を 85（整数）、97.5 を 97.5（小数）として出力するため、
  //   JSON 上の型は一致馬のスコア次第で int にも double にもなる。
  //   以前は `as int?` で受けており、小数になった瞬間に TypeError が飛んで
  //   parseMergedHorses ごと失敗していた。例外は呼び出し元の catch で握り潰されるため、
  //   統合表示（merged_horses）が丸ごと捨てられ、フォールバック表示のままになっていた。
  //   数値はすべて num で受けてから丸める。
  int? asInt(dynamic v) {
    if (v is num) {
      return v.round();
    }
    if (v is String) {
      return int.tryParse(v) ?? double.tryParse(v)?.round();
    }
    return null;
  }

  return list
      .whereType<Map<String, dynamic>>()
      .map((Map<String, dynamic> m) {
        final dynamic odds6 = m['odds_6'];
        return AiResponseRecommendHorseModel(
          num: asInt(m['num']) ?? 0,
          name: (m['name'] as String?) ?? '',
          popularity: asInt(m['popularity'])?.toString() ?? '',
          odds: odds6 is num ? odds6.toStringAsFixed(1) : '',
          score: asInt(m['score']) ?? 0,
          reason: (m['reason'] as String?) ?? '',
          category: (m['category'] as String?) ?? 'first_only',
          score1st: asInt(m['score_1st']),
          score2nd: asInt(m['score_2nd']),
          reasonSecond: m['reason_2nd'] as String?,
          // 補充を戻したので、補充の馬かどうかだけ受け取る
          fillSlot: m['fill_slot'] == true,
          // 3指標で枠を1頭動かしたときに入った馬
          metricsSlot: m['metrics_slot'] == true,
        );
      })
      .where((AiResponseRecommendHorseModel h) => h.num > 0)
      .toList();
}

/// 合致数の表示文を、AI予想画面と過去レース画面で共通にする。
///   ・通常の候補だけ：「7頭中2頭が合致」
///   ・通常と補充が混ざる：「全体（補充含む）7頭中2頭が合致（通常5頭中1頭・補充2頭中1頭）」
///   ・全頭が補充：「参考表示 7頭中2頭が合致（全頭が補充）」
///   「指標反映」の馬（metricsSlot）は通常の候補として数える（補充ではない）。
///   hitNums は3着以内に入った馬番（同着を含む）。
String buildMatchResultText(List<AiResponseRecommendHorseModel> horses, Set<int> hitNums) {
  final int total = horses.length;
  final int hit = horses.where((AiResponseRecommendHorseModel h) => hitNums.contains(h.num)).length;
  final List<AiResponseRecommendHorseModel> fill = horses
      .where((AiResponseRecommendHorseModel h) => h.fillSlot)
      .toList();
  if (fill.isEmpty) {
    return '$total頭中$hit頭が合致';
  }
  final int fillHit = fill.where((AiResponseRecommendHorseModel h) => hitNums.contains(h.num)).length;
  final int regular = total - fill.length;
  if (regular == 0) {
    return '参考表示 $total頭中$hit頭が合致（全頭が補充）';
  }
  return '全体（補充含む）$total頭中$hit頭が合致（通常$regular頭中${hit - fillHit}頭・補充${fill.length}頭中$fillHit頭）';
}

/// 1st AI / 2nd AI のリストを1本に統合する。重複（同じ馬番）は 1st AI を優先。
List<AiResponseRecommendHorseModel> mergeAiHorseLists(
  List<AiResponseRecommendHorseModel> first,
  List<AiResponseRecommendHorseModel> second,
) {
  final Set<int> firstNums = first.map((AiResponseRecommendHorseModel h) => h.num).toSet();
  return <AiResponseRecommendHorseModel>[
    ...first,
    ...second.where((AiResponseRecommendHorseModel h) => !firstNums.contains(h.num)),
  ];
}

/// API 応答の race_metric_notes を、指標名 → 数字に添える言葉（「暫定」「E5」「参考・複勝オッズ」「時系列不足」など）に変換する。
///
/// 2026年11月24日から、3指標はサーバーが計算した値になり、何から算出したかをこの言葉で区別する。
/// 添える言葉が無い項目は Map に入れない。race_metric_notes が Map でないとき（古い応答）は null を返す。
Map<String, String>? parseRaceMetricNotesJson(dynamic raw) {
  if (raw is! Map) {
    return null;
  }

  final Map<String, String> notes = <String, String>{};
  for (final String key in <String>['波乱度', '下位進入度', '大穴進入度']) {
    final dynamic item = raw[key];
    final dynamic note = (item is Map) ? item['note'] : null;
    // if (note is String && note.isNotEmpty) {   // 旧（〜12/6）
    // @ANCHOR-20261206-HIDE-E5-NOTE  「E5」はお客様には意味が通じないので出さない（12/5 豊田）。ほかの言葉（暫定など）は今までどおり
    if (note is String && note.isNotEmpty && note != 'E5') {
      notes[key] = note;
    }
  }
  return notes;
}

/// 20261201 medium の候補馬がまだない（not_ready）ときの文。
///   発走前なら「そろうと表示されます」、発走を過ぎた（または発走時刻が分からない）なら「表示できません」。（豊田さん）
String mediumNotReadyMessage({required String date, required String startTime}) {
  final DateTime? start = DateTime.tryParse('$date $startTime');
  if (start == null || DateTime.now().isAfter(start)) {
    return '発走6分前のデータがそろわなかったため、このレースは表示できません。';
  }
  return '発走6分前のオッズがそろうと表示されます。';
}

/// 20261201 出走頭数に応じた、期待数値の上位として強調する頭数（8頭以下は4頭、9〜13頭は5頭、14頭以上は6頭）。（豊田さん）
int expectedPickupCount(int headCount) => headCount <= 8
    ? 4
    : headCount <= 13
    ? 5
    : 6;

/// 20261201 standard のレース画面の「期待数値」の箱に出す馬を、期待数値の高い順に返す。（豊田さん）
///   [displayList] はオッズの低い順（人気順）。人気順 ＝ 並びの位置（1始まり）。
///   期待数値 ＝ 同じ人気順の過去中央値オッズ ÷ その馬の単勝オッズ（予想総括と同じ計算）。計算できない馬は入れない。
List<({int horseNo, String odds, int popularityRank, double score})> calcExpectedPickupList(
  List<OddsModel> displayList,
  PopularityRankOddsMedianModel medianModel,
  int pickupCount,
) {
  final List<({int horseNo, String odds, int popularityRank, double score})> scored =
      <({int horseNo, String odds, int popularityRank, double score})>[];
  for (int i = 0; i < displayList.length; i++) {
    final OddsModel horse = displayList[i];
    final double oddsVal = double.tryParse(horse.odds) ?? 0;
    final double median = double.tryParse(medianByRank(medianModel, i + 1)) ?? 0;
    if (oddsVal <= 0 || median <= 0) {
      continue;
    }
    scored.add((horseNo: horse.num, odds: horse.odds, popularityRank: i + 1, score: median / oddsVal));
  }
  scored.sort(
    (
      ({int horseNo, String odds, int popularityRank, double score}) a,
      ({int horseNo, String odds, int popularityRank, double score}) b,
    ) => b.score.compareTo(a.score),
  );
  return scored.take(pickupCount).toList();
}

// =============================================================================
// @ANCHOR-20261201-CALIBRATED-YELLOW  強化版の黄色（強化スコア・CAL_3IN_14_18）（よっしーさん 12/1 指摘 002・スタンダード v2.3.3）
//   14〜18頭立ての1〜6番人気だけ。固定表（人気別の「発走6分前」単勝中央値 M・3着内率 p）と β で、今回の単勝 O から点数 C を出す。
//     k ＝ (M / O)^β、C ＝ 100 × p × k / (1 − p ＋ p × k)
//   検算：4番人気 O＝8.3 → 29.12点、5番人気 O＝9.7 → 23.82点（指摘の例と一致）。
//   今までの「期待数値」（画面の比）とは尺度が違うので、比べない・混ぜない。13頭以下・19頭以上は出さない。
// =============================================================================

/// 強化スコアの計算途中の1頭分（並べ替え用）。
typedef _CalibratedRow = ({
  int horseNo,
  String odds,
  int popularityRank,
  double score,
  double logit,
  double median,
  double oddsValue,
  double placeRate,
});

/// 強化スコアの係数（2026年9月26・27日、14〜18頭立て25レース・391頭から固定した版）。
const double _calibratedYellowBeta = 1.102903301455;

/// @ANCHOR-20261206-RENAME-CALIBRATED  強化スコア（CAL_3IN_14_18）を画面に出すときの呼び名。
///   よっしーさん 12/5：今の馬眼力指数（AI が出した数字）を外し、強化スコアを「馬眼力指数」と呼ぶ。
///   プログラムの中の名前（calibrated）は変えない。画面に出る文字だけ、ここで変える。
const String calibratedScoreLabel = '馬眼力指数';

/// 強化スコアの固定表（人気 → M＝発走6分前の単勝中央値、p＝3着内率）。
const Map<int, ({double median, double placeRate})> _calibratedYellowTable = <int, ({double median, double placeRate})>{
  1: (median: 3.20, placeRate: 31 / 52),
  2: (median: 4.60, placeRate: 21 / 52),
  3: (median: 6.30, placeRate: 19 / 52),
  4: (median: 8.40, placeRate: 15 / 52),
  5: (median: 10.90, placeRate: 11 / 51),
  6: (median: 14.30, placeRate: 11 / 51),
  // @ANCHOR-20261214-BANDS621  第6.2.1版（CAL_3IN_ALL_V6）：7〜18番人気。calibratedYellowAllHorses が true のときだけ使う
  7: (median: 16.30, placeRate: 5 / 26),
  8: (median: 20.20, placeRate: 5 / 26),
  9: (median: 24.90, placeRate: 5 / 26),
  10: (median: 29.30, placeRate: 5 / 26),
  11: (median: 38.00, placeRate: 5 / 52),
  12: (median: 55.10, placeRate: 11 / 156),
  13: (median: 71.40, placeRate: 11 / 156),
  14: (median: 81.00, placeRate: 11 / 156),
  15: (median: 118.75, placeRate: 1 / 23),
  16: (median: 146.05, placeRate: 1 / 23),
  17: (median: 153.55, placeRate: 1 / 23),
  18: (median: 197.20, placeRate: 1 / 23),
};

/// @ANCHOR-20261214-BANDS621  馬眼力指数を全頭で出すか（第6.2.1版：全頭数・全馬に同じ式）。
///   false＝今まで通り（14〜18頭立ての1〜6番人気だけ）。第6.2.1版を本番にするときに true にする。
// const bool calibratedYellowAllHorses = false;   // 旧（〜20261214）
const bool calibratedYellowAllHorses = true;   // @ANCHOR-20261214-BANDS621-GO  第6.2.1版を本番に（全頭の馬眼力指数）

/// 全頭のとき、参考の印を付ける頭数（全体の上位。選出には使わない）。
const int calibratedYellowReferenceTop = 6;

/// 箱の見出しの後ろに付ける文字。
const String calibratedScoreScopeLabel = calibratedYellowAllHorses ? '（全頭）' : '（1〜6番人気）';

/// 強化スコアを出す。[displayList] はオッズの低い順（人気順）の全出走馬。
///   14〜18頭立てで、1〜6番人気の6頭すべてに 1.0倍以上の単勝がそろったときだけ、6頭を「6頭の中の順位」の順に返す。
///   bandRank は同点なら同じ順位（例：2位が2頭なら次は4位）。そろわないときは空。
List<({int horseNo, String odds, int popularityRank, double score, int bandRank})> calcCalibratedYellowList(
  List<OddsModel> displayList,
) {
  final int headCount = displayList.length;
  // if (headCount < 14 || headCount > 18) {   // 旧（〜20261214）
  // @ANCHOR-20261214-BANDS621  全頭のときは頭数を問わない（18頭まで）
  if (calibratedYellowAllHorses ? (headCount < 1 || headCount > 18) : (headCount < 14 || headCount > 18)) {
    return <({int horseNo, String odds, int popularityRank, double score, int bandRank})>[];
  }

  final List<_CalibratedRow> rows = <_CalibratedRow>[];
  // for (int rank = 1; rank <= 6; rank++) {   // 旧（〜20261214）
  final int lastRank = calibratedYellowAllHorses ? headCount : 6;   // 全頭のときは全馬（1頭でも単勝が無ければ全部出さない）
  for (int rank = 1; rank <= lastRank; rank++) {
    final OddsModel horse = displayList[rank - 1];
    final double odds = double.tryParse(horse.odds) ?? 0;
    if (odds < 1.0) {
      // 6頭のうち1頭でも単勝が無ければ、6頭とも出さない（仕様：A帯は6頭そろうか、全部保留）
      return <({int horseNo, String odds, int popularityRank, double score, int bandRank})>[];
    }
    final ({double median, double placeRate}) table = _calibratedYellowTable[rank]!;
    final double k = math.pow(table.median / odds, _calibratedYellowBeta).toDouble();
    final double p = table.placeRate;
    final double score = 100 * p * k / (1 - p + p * k);
    // 順位は丸める前の値で決める（log(p/(1−p)) ＋ β×log(M/O) は score と同じ並びになる）
    final double logit = math.log(p / (1 - p)) + _calibratedYellowBeta * math.log(table.median / odds);
    rows.add((
      horseNo: horse.num,
      odds: horse.odds,
      popularityRank: rank,
      score: score,
      logit: logit,
      median: table.median,
      oddsValue: odds,
      placeRate: p,
    ));
  }

  // 2頭の大小（正なら a が上）。同じ p の2頭は M×O の交差積で比べる（例：5・6番人気がどちらも M/O＝1/3 なら同点）。
  int compareRows(_CalibratedRow a, _CalibratedRow b) {
    if (a.placeRate == b.placeRate) {
      final double diff = a.median * b.oddsValue - b.median * a.oddsValue;
      return diff.abs() < 1e-9 ? 0 : (diff > 0 ? 1 : -1);
    }
    return a.logit.compareTo(b.logit);
  }

  rows.sort((_CalibratedRow a, _CalibratedRow b) => compareRows(b, a));

  final List<({int horseNo, String odds, int popularityRank, double score, int bandRank})> result =
      <({int horseNo, String odds, int popularityRank, double score, int bandRank})>[];
  for (int i = 0; i < rows.length; i++) {
    final bool sameAsPrevious = i > 0 && compareRows(rows[i], rows[i - 1]) == 0;
    final int bandRank = sameAsPrevious ? result[i - 1].bandRank : i + 1;
    result.add((
      horseNo: rows[i].horseNo,
      odds: rows[i].odds,
      popularityRank: rows[i].popularityRank,
      score: rows[i].score,
      bandRank: bandRank,
    ));
  }
  return result;
}

// =============================================================================
// @ANCHOR-20261201-ADMIN-GUARD  管理者の操作（管理者・有効・コース・プッシュ通知）で、サーバに一緒に送るパスワード（豊田さん 12/1）
//   アプリを開いている間だけ覚える（端末には保存しない）。読み込み直したら、もう一度入れてもらう。
// =============================================================================

String? _sessionAdminPassword;

/// 20261201 直前の操作が管理者の確かめで止められたときの案内の文（runWithAdminPassword が読んで消す）。
String? _lastAdminGuardError;

/// 覚えている管理者のパスワードを忘れる（サーバに「パスワードが違う」と言われたとき）。
void forgetAdminPassword() => _sessionAdminPassword = null;

/// 管理者の操作の前に呼ぶ。覚えていればそれを返し、なければ入れてもらって返す。外をタップして閉じたら null。
/// [errorText] を渡すと、入力欄の下に赤で出す（パスワードが違ったとき）。
Future<String?> askAdminPassword(BuildContext context, {String? errorText}) async {
  if (_sessionAdminPassword != null && errorText == null) {
    return _sessionAdminPassword;
  }
  String? entered;
  await OddsFinderDialog(
    context: context,
    // 20261201 上下の余白を固定で付けると、キーボードが出たときに入りきらず、はみ出すエラーになったので付けない（豊田さんの実機）
    // paddingTop: MediaQuery.of(context).size.height * 0.25,
    // paddingBottom: MediaQuery.of(context).size.height * 0.25,
    widget: _AdminPasswordForm(errorText: errorText, onDecide: (String password) => entered = password),
  );
  if (entered != null && entered!.isNotEmpty) {
    _sessionAdminPassword = entered;
  }
  return _sessionAdminPassword;
}

/// サーバの返事が「管理者の確かめで止められた」ものなら、その案内の文を返す（そうでなければ null）。
///   パスワード違いのときは、覚えているパスワードも忘れる（次の操作で入れ直してもらう）。
///   20261201 案内の文は覚えておき、runWithAdminPassword がパスワードの画面に赤で出す（下にスナックバーを出すと、
///   ダイアログの画面と後ろの画面の両方に2つ出てしまうため。豊田さんの実機）
String? adminGuardErrorMessage(dynamic data) {
  if (data is! Map || data['success'] != false) {
    return null;
  }
  switch ((data['message'] ?? '').toString()) {
    case 'admin_wrong_password':
      forgetAdminPassword();
      _lastAdminGuardError = '管理者のパスワードが違います。';
      return _lastAdminGuardError;
    case 'admin_required':
      forgetAdminPassword();
      _lastAdminGuardError = '管理者のパスワードを入れてください。';
      return _lastAdminGuardError;
    default:
      return null;
  }
}

/// 20261201 管理者の操作をする。パスワードを聞いて [action] を呼び、パスワードが違っていたら、
///   赤い案内つきでもう一度聞いてやり直す。外をタップして閉じたら false。（豊田さん）
Future<bool> runWithAdminPassword(BuildContext context, Future<bool> Function(String adminPassword) action) async {
  String? errorText;
  while (true) {
    if (!context.mounted) {
      return false;
    }
    final String? adminPassword = await askAdminPassword(context, errorText: errorText);
    if (adminPassword == null) {
      return false;
    }
    _lastAdminGuardError = null;
    final bool ok = await action(adminPassword);
    final String? guardError = _lastAdminGuardError;
    _lastAdminGuardError = null;
    if (ok || guardError == null) {
      return ok;
    }
    errorText = guardError;
  }
}

/// 管理者のパスワードを入れてもらう小さい画面（「決定」で閉じる。外をタップすれば閉じる）。
class _AdminPasswordForm extends StatefulWidget {
  const _AdminPasswordForm({required this.onDecide, this.errorText});

  final void Function(String password) onDecide;

  /// パスワードが違ったときの案内（赤で出す）。
  final String? errorText;

  @override
  State<_AdminPasswordForm> createState() => _AdminPasswordFormState();
}

/// 管理者のパスワードを入れてもらう小さい画面の状態。
class _AdminPasswordFormState extends State<_AdminPasswordForm> {
  final TextEditingController _controller = TextEditingController();

  /// 入力欄の制御を破棄する。
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 決定する（空なら何もしない）。
  void _decide() {
    final String password = _controller.text.trim();
    if (password.isEmpty) {
      return;
    }
    widget.onDecide(password);
    Navigator.of(context).pop();
  }

  /// パスワードの入力欄と「決定」ボタンを組み立てる。
  @override
  Widget build(BuildContext context) {
    // 20261201 後ろの画面の文字が透けて読みにくいので、コースの変更ダイアログと同じ半透明の黒で囲む（豊田さん）
    // return Material(
    //   color: Colors.transparent,
    return Material(
      color: Colors.black.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(5),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
      ),
      // 20261201 キーボードで高さが足りなくなっても、はみ出さずにスクロールできるようにする（豊田さんの実機）
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('この操作には、ご自身（管理者）のパスワードが必要です。', style: TextStyle(fontSize: 12, color: Colors.white70)),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              obscureText: true,
              onSubmitted: (_) => _decide(),
              decoration: const InputDecoration(
                isDense: true,
                hintText: '管理者のパスワード',
                filled: true,
                border: OutlineInputBorder(),
              ),
              style: const TextStyle(fontSize: 13, color: Colors.white),
            ),
            const SizedBox(height: 12),

            // 20261201 豊田さんの簡単入力（login_screen.dart・member_number_alert.dart の「toyoda」ボタンと同じ。豊田さん依頼）。販売の前に必ず消す
            // ElevatedButton(onPressed: () => _controller.text = 'hidechy4819', child: const Text('toyoda')),   // @ANCHOR-20261207-HIDE-TOYODA-BUTTON2  外した（パスワードの文字が Web のアプリに入らないように）
            const SizedBox(height: 12),

            if (widget.errorText != null) ...<Widget>[
              Text(widget.errorText!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: _decide,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withValues(alpha: 0.3)),
                child: const Text('決定'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
