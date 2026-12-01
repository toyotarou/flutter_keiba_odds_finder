// =============================================================================
// ファイル名   : login_user_list_display_alert.dart
// 概要         : 利用者リストの画面（管理者用）。管理者フラグ・削除フラグを切り替えられる。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-19
// 最終更新日   : 2026-11-17
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../controllers/controllers_mixin.dart';
import '../../extensions/extensions.dart';
import '../../models/login_user_model.dart';
import '../../utility/functions.dart';
import '../parts/error_confirm_dialog.dart';
import '../parts/odds_finder_dialog.dart';

/// 利用者リストの画面。
class LoginUserListDisplayAlert extends ConsumerStatefulWidget {
  const LoginUserListDisplayAlert({super.key, required this.loggedInUserId});

  final String loggedInUserId;

  @override
  ConsumerState<LoginUserListDisplayAlert> createState() => _LoginUserListDisplayAlertState();
}

/// 利用者リストの画面の状態。
class _LoginUserListDisplayAlertState extends ConsumerState<LoginUserListDisplayAlert>
    with ControllersMixin<LoginUserListDisplayAlert> {
  /// 利用者リストの画面を組み立てる。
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
                const Text('利用者リスト', style: TextStyle(fontSize: 12)),
                Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                Expanded(child: displayLoginUserList()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 利用者の一覧を表示する。管理者フラグ・削除フラグをその場で切り替えられる。
  Widget displayLoginUserList() {
    final List<Widget> list = <Widget>[];

    appParamState.keepLoginUserMap.forEach((String key, LoginUserModel value) {
      list.add(
        Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
          ),
          padding: const EdgeInsets.symmetric(vertical: 6),

          child: Stack(
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 12,
                    child: Text(value.id.toString(), style: const TextStyle(fontSize: 10, color: Colors.white)),
                  ),

                  const SizedBox(width: 10),

                  Expanded(child: Text(value.userId)),
                ],
              ),

              // 20261201 下にコースのボタンの段を足したので、Positioned から Padding に替えた
              //   （Positioned のままだと、行の高さが名前の高さのままで、足した段が切れるため）
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const SizedBox.shrink(),
                    Column(
                      children: <Widget>[
                    Row(
                      children: <Widget>[
                        GestureDetector(
                          onTap: () async {
                            if (value.userId == widget.loggedInUserId) {
                              errorConfirmDialog(context: context, title: 'エラー', content: 'ご自身の管理権限を変更することはできません');
                              return;
                            }

                            final int newIsAdmin = value.isAdmin == 1 ? 0 : 1;

                            await loginUserNotifier.changeAdmin(id: value.id, isAdmin: newIsAdmin);

                            final Map<String, LoginUserModel> newMap = Map<String, LoginUserModel>.from(
                              appParamState.keepLoginUserMap,
                            );

                            newMap[value.userId] = LoginUserModel(
                              id: value.id,
                              userId: value.userId,
                              isAdmin: newIsAdmin,
                              isDelete: value.isDelete,
                              course: value.course,
                            );

                            appParamNotifier.setKeepLoginUserMap(map: newMap);
                          },
                          child: Container(
                            width: 40,
                            margin: const EdgeInsets.all(5),
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: (value.isAdmin == 1) ? Colors.green[900] : Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                            ),
                            child: const Center(child: Text('管理者', style: TextStyle(fontSize: 8))),
                          ),
                        ),

                        GestureDetector(
                          onTap: () async {
                            if (value.userId == widget.loggedInUserId) {
                              errorConfirmDialog(context: context, title: 'エラー', content: 'ご自身の有効/無効を切り替えることはできません');
                              return;
                            }

                            final int newIsDelete = value.isDelete == 1 ? 0 : 1;

                            await loginUserNotifier.changeDelete(id: value.id, isDelete: newIsDelete);

                            final Map<String, LoginUserModel> newMap = Map<String, LoginUserModel>.from(
                              appParamState.keepLoginUserMap,
                            );

                            newMap[value.userId] = LoginUserModel(
                              id: value.id,
                              userId: value.userId,
                              isAdmin: value.isAdmin,
                              isDelete: newIsDelete,
                              course: value.course,
                            );

                            appParamNotifier.setKeepLoginUserMap(map: newMap);
                          },
                          child: Container(
                            width: 40,
                            margin: const EdgeInsets.all(5),
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: (value.isDelete == 0) ? Colors.green[900] : Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                            ),
                            child: const Center(child: Text('有効', style: TextStyle(fontSize: 8))),
                          ),
                        ),
                      ],
                    ),

                    // @ANCHOR-20261201-COURSE-BUTTONS  コース（3分け）のボタン1つ。左端は「管理者」の左、右端は「有効」の右にそろえる。
                    //   押すと小さいダイアログでコースを選べる。選んだらサーバ（DB の course）も変える（豊田さん 12/1）
                    GestureDetector(
                      onTap: () => _openCourseDialog(value),
                      child: Container(
                        width: 90,
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          // color: Colors.black.withValues(alpha: 0.5),   // 旧（20261201 午後まで）
                          color: courseColor(value.displayCourse),   // コースの色（ホーム画面右上の枠と同じ。豊田さん 12/1）
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                        ),
                        child: Center(child: Text(value.displayCourse, style: const TextStyle(fontSize: 8))),
                      ),
                    ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });

    return SingleChildScrollView(child: Column(children: list));
  }

  /// @ANCHOR-20261201-COURSE-CHANGE  コースを選ぶ小さいダイアログを開く。今のコースのラジオボタンが選ばれた状態で出る。
  ///   ラジオボタンを押したら、サーバ（DB の course）を変えて、画面の一覧も変えて、ダイアログを閉じる。
  Future<void> _openCourseDialog(LoginUserModel value) async {
    await OddsFinderDialog(
      context: context,
      paddingTop: context.screenSize.height * 0.25,
      paddingBottom: context.screenSize.height * 0.25,
      widget: Builder(
        builder: (BuildContext dialogContext) => Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('コースの変更（${value.userId}）', style: const TextStyle(fontSize: 12)),
                    Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                    Expanded(
                      child: SingleChildScrollView(
                        child: RadioGroup<String>(
                          // DB が空（まだ決めていない）ときも、standard が選ばれている形で出す（空欄＝standard。12/1 豊田さん）
                          groupValue: value.displayCourse,
                          onChanged: (String? course) async {
                            if (course == null || course == value.course) {
                              Navigator.of(dialogContext).pop();
                              return;
                            }

                            final bool ok = await loginUserNotifier.changeCourse(id: value.id, course: course);

                            if (ok) {
                              final Map<String, LoginUserModel> newMap = Map<String, LoginUserModel>.from(
                                appParamState.keepLoginUserMap,
                              );

                              newMap[value.userId] = LoginUserModel(
                                id: value.id,
                                userId: value.userId,
                                isAdmin: value.isAdmin,
                                isDelete: value.isDelete,
                                course: course,
                              );

                              appParamNotifier.setKeepLoginUserMap(map: newMap);
                            }

                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          },
                          child: Column(
                            children: <String>['standard', 'medium', 'premium', 'eternal'].map((String course) {   // eternal：永遠の premium（20261201 豊田さん）
                              return RadioListTile<String>(
                                value: course,
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(course, style: const TextStyle(fontSize: 13, color: Colors.white)),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
