// =============================================================================
// ファイル名   : login_user_model.dart
// 概要         : ログインユーザー1件分（ユーザーID・管理者フラグ・削除フラグ）を保持するモデル。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-18
// 最終更新日   : 2026-11-17
// =============================================================================

/// ログインユーザー1件分。
class LoginUserModel {
  LoginUserModel({
    required this.id,
    required this.userId,
    required this.isAdmin,
    required this.isDelete,
    this.course = '',
    this.courseExpiresAt = '',
  });

  factory LoginUserModel.fromJson(Map<String, dynamic> json) {
    return LoginUserModel(
      id: (json['id'] as int?) ?? 0,
      userId: (json['user_id'] as String?) ?? '',
      isAdmin: (json['is_admin'] as int?) ?? 0,
      isDelete: (json['is_delete'] as int?) ?? 0,
      // 20261201 コース。DB の値そのまま（空＝まだ決めていない）。画面に出すときは displayCourse を使う
      course: (json['course'] as String?) ?? '',
      // 20261201 有効期限（例 2026-12-31 23:59:59）。DB の値そのまま（空＝期限なし）
      courseExpiresAt: (json['course_expires_at'] as String?) ?? '',
    );
  }

  /// レコードID
  final int id;
  /// ユーザーID
  final String userId;
  /// 管理者フラグ
  final int isAdmin;
  /// 削除フラグ
  final int isDelete;
  /// コース（standard / medium / premium / special）。DB の値そのまま（空＝まだ決めていない。昔の名前 eternal や知らない文字が入っていることもある → 判定には displayCourse を使う）— 20261201
  final String course;

  /// 有効期限（例 2026-12-31 23:59:59）。DB の値そのまま（空＝期限なし）— 20261201
  final String courseExpiresAt;

  /// 有効期限の日付だけ（例 2026-12-31）。空なら空 — 20261201
  String get courseExpiresDate => (courseExpiresAt.length >= 10) ? courseExpiresAt.substring(0, 10) : '';

  /// コースが今使えるか — 20261201
  ///   special は期限に関係なく使える。それ以外は、有効期限が入っていて、まだ過ぎていないときだけ使える
  ///   （期限が空＝まだ払っていない、も使えない。11/28 に決めたとおり）。
  bool isCourseActive(DateTime now) {
    if (displayCourse == 'special') {
      return true;
    }
    final DateTime? expiresAt = DateTime.tryParse(courseExpiresAt.replaceFirst(' ', 'T'));
    return expiresAt != null && !now.isAfter(expiresAt);
  }

  /// 画面に出すコース。DB が空（まだ決めていない）のときは standard と出す — 20261201
  // String get displayCourse => course.isEmpty ? 'standard' : course;   // 旧（20261203 まで）
  /// @ANCHOR-20261203-COURSE-SPECIAL  20261203 premium の上のコースの名前を eternal から special に変えた（豊田さん）。
  ///   DB に決まった4つ（standard / medium / premium / special）以外の文字が入っていても困らないよう、ここで読み替える：
  ///   ・昔の名前の eternal は special として扱う（DB に残っている分のため）
  ///   ・空・そのほかの知らない文字は standard として扱う
  ///   画面の判定はすべてこの displayCourse を見る（course を直接見ない）。
  String get displayCourse => switch (course) {
    'standard' || 'medium' || 'premium' || 'special' => course,
    'eternal' => 'special',
    _ => 'standard',
  };
}
