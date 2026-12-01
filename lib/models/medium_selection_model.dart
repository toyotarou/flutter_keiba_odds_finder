// =============================================================================
// ファイル名   : medium_selection_model.dart
// 概要         : medium コースの公開候補（サーバで計算した候補馬と理由）を保持するモデル。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-12-01
// 最終更新日   : 2026-12-01
// =============================================================================

/// medium コースの公開候補（1レース分）。
class MediumSelectionModel {
  MediumSelectionModel({
    required this.raceId,
    required this.targetCount,
    required this.status,
    required this.selected,
    required this.note,
  });

  factory MediumSelectionModel.fromJson(Map<String, dynamic> json) {
    final List<dynamic> list = (json['selected'] as List<dynamic>?) ?? <dynamic>[];
    return MediumSelectionModel(
      raceId: (json['race_id'] as String?) ?? '',
      targetCount: (json['target_count'] as num?)?.toInt() ?? 0,
      status: (json['status'] as String?) ?? '',
      selected: list.map((dynamic e) => MediumSelectionHorseModel.fromJson(e as Map<String, dynamic>)).toList(),
      note: (json['note'] as String?) ?? '',
    );
  }

  /// レースID（例 20261129-5-08-8-8）
  final String raceId;

  /// 規定の合計頭数（決まらないときは 0）
  final int targetCount;

  /// ok（規定の頭数まで選べた）/ partial（届かなかった）/ unavailable（選べなかった）
  final String status;

  /// 選ばれた候補馬（馬番の小さい順）
  final List<MediumSelectionHorseModel> selected;

  /// 規定の頭数に届かなかった理由など（無ければ空）
  final String note;
}

/// medium コースの候補馬1頭分。
class MediumSelectionHorseModel {
  MediumSelectionHorseModel({
    required this.horseNo,
    required this.horseName,
    required this.band,
    required this.popularity6m,
    required this.winOdds6m,
    required this.reason,
  });

  factory MediumSelectionHorseModel.fromJson(Map<String, dynamic> json) {
    return MediumSelectionHorseModel(
      horseNo: (json['horse_no'] as num?)?.toInt() ?? 0,
      horseName: (json['horse_name'] as String?) ?? '',
      band: (json['band'] as String?) ?? '',
      popularity6m: (json['popularity_6m'] as num?)?.toInt() ?? 0,
      winOdds6m: (json['win_odds_6m'] as num?)?.toDouble() ?? 0,
      reason: (json['reason'] as String?) ?? '',
    );
  }

  /// 馬番
  final int horseNo;

  /// 馬名
  final String horseName;

  /// 人気帯（A / B）
  final String band;

  /// 発走6分前の単勝人気
  final int popularity6m;

  /// 発走6分前の単勝オッズ
  final double winOdds6m;

  /// 採用した理由（1行）
  final String reason;
}
