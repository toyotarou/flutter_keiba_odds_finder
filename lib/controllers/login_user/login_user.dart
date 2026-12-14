// =============================================================================
// ファイル名   : login_user.dart
// 概要         : ログインユーザーを API から取得して保持する Riverpod の Notifier と、その状態クラス。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-18
// 最終更新日   : 2026-11-17
// =============================================================================

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/http/client.dart';
import '../../data/http/path.dart';
import '../../extensions/extensions.dart';
import '../../models/login_user_model.dart';
import '../../utility/functions.dart';
import '../../utility/utility.dart';

part 'login_user.freezed.dart';

part 'login_user.g.dart';

/// ログインユーザーの状態。
@freezed
class LoginUserState with _$LoginUserState {
  const factory LoginUserState({
    @Default(<LoginUserModel>[]) List<LoginUserModel> loginUserList,
    @Default(<String, LoginUserModel>{}) Map<String, LoginUserModel> loginUserMap,
  }) = _LoginUserState;
}

/// ログインユーザーを API から取得して保持する Notifier。
@riverpod
class LoginUser extends _$LoginUser {
  final Utility utility = Utility();

  /// 状態の初期値を返す。
  @override
  LoginUserState build() => const LoginUserState();

  //============================================== api

  /// API からログインユーザーを全件取得し、新しい状態を作って返す。
  /// 取得に失敗したときはエラーを表示し、例外を呼び出し元へ投げ直す。
  // Future<LoginUserState> fetchAllLoginUserData() async {   // 旧（〜20261214）
  /// @ANCHOR-20261214-OWN-USER-ONLY  [userId] を渡すと「自分の分だけ」を読む（アプリを開いたとき）。
  ///   [adminUserId]・[adminPassword] を渡すと、管理者の確かめ付きで全員分を読む（利用者リストを開くとき）。
  Future<LoginUserState> fetchAllLoginUserData({String? userId, String? adminUserId, String? adminPassword}) async {
    final HttpClient client = ref.read(httpClientProvider);

    try {
      final List<LoginUserModel> list = <LoginUserModel>[];

      final Map<String, LoginUserModel> map = <String, LoginUserModel>{};

      // ignore: always_specify_types
      // await client.get(path: APIPath.getHorseOddsFinderLoginUsers).then((value) {   // 旧（〜20261214：全員が全員分を読んでいた）
      final Future<dynamic> request = (adminUserId != null && adminPassword != null)
          ? client.post(
              path: APIPath.getHorseOddsFinderLoginUsersForAdmin,
              body: <String, dynamic>{'admin_user_id': adminUserId, 'admin_password': adminPassword},
            )
          : client.post(path: APIPath.getMyLoginUser, body: <String, dynamic>{'user_id': userId ?? ''});
      // ignore: always_specify_types
      await request.then((value) {
        // 管理者の確かめで止められたときは、案内の文を覚えさせて、例外で抜ける（一覧は変えない）
        if (adminGuardErrorMessage(value) != null) {
          throw Exception('admin_guard');
        }
        // ignore: avoid_dynamic_calls
        for (int i = 0; i < value['data'].length.toString().toInt(); i++) {
          // ignore: avoid_dynamic_calls
          final LoginUserModel val = LoginUserModel.fromJson(value['data'][i] as Map<String, dynamic>);

          list.add(val);

          map[val.userId] = val;
        }
      });

      return state.copyWith(loginUserList: list, loginUserMap: map);
    } catch (e) {
      // utility.showError('予期せぬエラーが発生しました');   // 旧（〜20261214）
      if (e.toString() != 'Exception: admin_guard') {
        utility.showError('予期せぬエラーが発生しました');
      }
      rethrow; // これにより呼び出し元でキャッチできる
    }
  }

  /// ログインユーザーを全件取得して状態に反映する。失敗したときは状態を変えない。
  // Future<void> getAllLoginUserData() async {   // 旧（〜20261214）
  Future<void> getAllLoginUserData({String? userId}) async {
    try {
      final LoginUserState newState = await fetchAllLoginUserData(userId: userId);

      state = newState;
    } catch (_) {}
  }

  /// @ANCHOR-20261214-OWN-USER-ONLY  管理者の確かめ付きで全員分を読む。読めたら true（runWithAdminPassword に渡す）。
  Future<bool> getAllLoginUserDataForAdmin({required String adminUserId, required String adminPassword}) async {
    try {
      final LoginUserState newState = await fetchAllLoginUserData(adminUserId: adminUserId, adminPassword: adminPassword);

      state = newState;
      return true;
    } catch (_) {
      return false;
    }
  }

  //============================================== api

  /// 指定したユーザーの管理者フラグを変更する。変えられたら true。失敗したときはエラーを表示して false。
  /// 20261201 管理者の user_id とパスワードも送る（サーバで確かめる。豊田さん）
  Future<bool> changeAdmin({
    required int id,
    required int isAdmin,
    required String adminUserId,
    required String adminPassword,
  }) async {
    final HttpClient client = ref.read(httpClientProvider);

    try {
      final dynamic data = await client.post(
        path: APIPath.changeAdmin,
        body: <String, dynamic>{
          'id': id,
          'is_admin': isAdmin,
          'admin_user_id': adminUserId,
          'admin_password': adminPassword,
        },
      );
      // 20261201 管理者の確かめで止められたときは、ここでは出さない（runWithAdminPassword がパスワードの画面に赤で出す）
      if (adminGuardErrorMessage(data) != null) {
        return false;
      }

      // 20261201 持っている一覧の管理者フラグも変える（変えないと、home_screen の上書きで元の色に戻るため。changeCourse と同じ）
      _replaceUser(
        id: id,
        change: (LoginUserModel e) =>
            LoginUserModel(
              id: e.id,
              userId: e.userId,
              isAdmin: isAdmin,
              isDelete: e.isDelete,
              course: e.course,
              courseExpiresAt: e.courseExpiresAt,
            ),
      );
      return true;
    } catch (e) {
      utility.showError('予期せぬエラーが発生しました');
      return false;
    }
  }

  /// 指定したユーザーの削除フラグを変更する。変えられたら true。失敗したときはエラーを表示して false。
  /// 20261201 管理者の user_id とパスワードも送る（サーバで確かめる。豊田さん）
  Future<bool> changeDelete({
    required int id,
    required int isDelete,
    required String adminUserId,
    required String adminPassword,
  }) async {
    final HttpClient client = ref.read(httpClientProvider);

    try {
      final dynamic data = await client.post(
        path: APIPath.changeDelete,
        body: <String, dynamic>{
          'id': id,
          'is_delete': isDelete,
          'admin_user_id': adminUserId,
          'admin_password': adminPassword,
        },
      );
      // 20261201 管理者の確かめで止められたときは、ここでは出さない（runWithAdminPassword がパスワードの画面に赤で出す）
      if (adminGuardErrorMessage(data) != null) {
        return false;
      }

      // 20261201 持っている一覧の削除フラグも変える（変えないと、home_screen の上書きで元の色に戻るため。changeCourse と同じ）
      _replaceUser(
        id: id,
        change: (LoginUserModel e) =>
            LoginUserModel(
              id: e.id,
              userId: e.userId,
              isAdmin: e.isAdmin,
              isDelete: isDelete,
              course: e.course,
              courseExpiresAt: e.courseExpiresAt,
            ),
      );
      return true;
    } catch (e) {
      utility.showError('予期せぬエラーが発生しました');
      return false;
    }
  }

  /// @ANCHOR-20261201-COURSE-CHANGE  指定したユーザーのコース（standard / medium / premium / special）と有効期限を変更する。
  /// [expiresDate] は YYYY-MM-DD（その日の終わりまで見られる）。空なら期限なし。special のときはサーバが期限を触らない。
  /// 変えられたら true。失敗したときはエラーを表示して false。
  /// 20261201 管理者の user_id とパスワードも送る（サーバで確かめる。豊田さん）
  Future<bool> changeCourse({
    required int id,
    required String course,
    required String expiresDate,
    required String adminUserId,
    required String adminPassword,
  }) async {
    final HttpClient client = ref.read(httpClientProvider);

    try {
      final Map<String, dynamic> data =
          (await client.post(
                path: APIPath.changeCourse,
                body: <String, dynamic>{
                  'id': id,
                  'course': course,
                  'course_expires_at': expiresDate,
                  'admin_user_id': adminUserId,
                  'admin_password': adminPassword,
                },
              ))
              as Map<String, dynamic>;
      // 20261201 管理者の確かめで止められたときは、ここでは出さない（runWithAdminPassword がパスワードの画面に赤で出す）
      if (adminGuardErrorMessage(data) != null) {
        return false;
      }
      if (data['success'] == true) {
        // 持っている一覧のコースも変える。
        //   home_screen は、親（main.dart）から渡されるこの一覧で、画面の一覧（AppParam の keepLoginUserMap）を
        //   何度も上書きする。ここを変えないと、ボタンの文字が元のコースに戻ってしまう（12/1 豊田さんの実機）。
        final String courseExpiresAt = (data['course_expires_at'] as String?) ?? '';
        _replaceUser(
          id: id,
          change: (LoginUserModel e) => LoginUserModel(
            id: e.id,
            userId: e.userId,
            isAdmin: e.isAdmin,
            isDelete: e.isDelete,
            course: course,
            courseExpiresAt: courseExpiresAt,
          ),
        );
        return true;
      }
      utility.showError('コースを変更できませんでした');
      return false;
    } catch (e) {
      utility.showError('予期せぬエラーが発生しました');
      return false;
    }
  }

  /// 20261201 持っている一覧（loginUserList・loginUserMap）のうち、[id] のユーザーだけを [change] で作り直す。
  ///   home_screen は、親（main.dart）から渡されるこの一覧で、画面の一覧（AppParam の keepLoginUserMap）を何度も上書きするため、
  ///   サーバを変えたらここも変えておく（管理者・有効・コース）。
  void _replaceUser({required int id, required LoginUserModel Function(LoginUserModel e) change}) {
    LoginUserModel replace(LoginUserModel e) => (e.id == id) ? change(e) : e;

    state = state.copyWith(
      loginUserList: state.loginUserList.map(replace).toList(),
      loginUserMap: state.loginUserMap.map(
        (String key, LoginUserModel e) => MapEntry<String, LoginUserModel>(key, replace(e)),
      ),
    );
  }
}
