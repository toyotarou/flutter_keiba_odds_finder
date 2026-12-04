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
  // const LoginUserListDisplayAlert({super.key, required this.loggedInUserId});   // 旧（〜12/4）
  const LoginUserListDisplayAlert({super.key, required this.loggedInUserId, this.initialCourseFilter = 'すべて'});

  final String loggedInUserId;

  /// @ANCHOR-20261204-PENDING-COURSE-BADGE  開いたときの絞り込み（赤い印から開いたときは「期限設定なし」）
  final String initialCourseFilter;

  @override
  ConsumerState<LoginUserListDisplayAlert> createState() => _LoginUserListDisplayAlertState();
}

/// 利用者リストの画面の状態。
class _LoginUserListDisplayAlertState extends ConsumerState<LoginUserListDisplayAlert>
    with ControllersMixin<LoginUserListDisplayAlert> {
  /// @ANCHOR-20261201-USER-LIST-FILTER  絞り込み（豊田さん 12/1・おまかせ B）。
  ///   文字：ユーザーIDが入れた文字で始まる人だけ（前方一致・英字の大文字・小文字は区別しない。12/1 豊田さん「頭一致でいい」）。
  ///   コース：すべて / standard / medium / premium / special / 期限なし（special 以外で期限が空の人）。文字と組み合わせて使える。
  final TextEditingController _filterController = TextEditingController();
  String _filterText = '';
  // String _courseFilter = 'すべて';   // 旧（〜12/4）
  late String _courseFilter = _courseFilters.contains(widget.initialCourseFilter) ? widget.initialCourseFilter : 'すべて';

  // static const List<String> _courseFilters = <String>['すべて', 'standard', 'medium', 'premium', 'special', '期限なし'];   // 旧（〜12/3）
  // @ANCHOR-20261203-NO-EXPIRES-LABEL  「期限なし」だと永久に使えるように見えるので「期限設定なし」に（豊田さん 12/3）
  static const List<String> _courseFilters = <String>['すべて', 'standard', 'medium', 'premium', 'special', '期限設定なし'];

  /// 入力欄の制御を破棄する（閉じたらキーボードも閉じる）。
  @override
  void dispose() {
    FocusManager.instance.primaryFocus?.unfocus();
    _filterController.dispose();
    super.dispose();
  }

  /// 絞り込みの条件に合う利用者か。
  bool _matchesFilter(LoginUserModel value) {
    if (_filterText.isNotEmpty && !value.userId.toLowerCase().startsWith(_filterText.toLowerCase())) {
      return false;
    }
    return switch (_courseFilter) {
      'すべて' => true,
      '期限設定なし' => value.displayCourse != 'special' && value.courseExpiresDate.isEmpty,
      _ => value.displayCourse == _courseFilter,
    };
  }

  /// 絞り込みの入力欄と、コースの切り替えボタンを表示する。
  Widget _buildFilter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: _filterController,
          onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
          onChanged: (String text) => setState(() => _filterText = text.trim()),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'ユーザーIDで絞り込み（前方一致）',
            filled: true,
            border: const OutlineInputBorder(),
            suffixIcon: _filterText.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () {
                      _filterController.clear();
                      setState(() => _filterText = '');
                    },
                  ),
          ),
          style: const TextStyle(fontSize: 13, color: Colors.white),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: _courseFilters.map((String f) {
            final bool selected = f == _courseFilter;
            return GestureDetector(
              onTap: () => setState(() => _courseFilter = f),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                decoration: BoxDecoration(
                  color: selected ? Colors.green[900] : Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                ),
                child: Text(f, style: const TextStyle(fontSize: 10)),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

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
                // 20261201 見出しと太線は、半透明の黒の外（上）に出す（豊田さん）
                const Text('利用者リスト', style: TextStyle(fontSize: 12)),
                Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                // 20261201 後ろの画面の文字が透けて読みにくいので、コースの変更ダイアログと同じ半透明の黒で中身を囲む（豊田さん）
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _buildFilter(),
                        Expanded(child: displayLoginUserList()),
                      ],
                    ),
                  ),
                ),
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
      // 絞り込みの条件に合わない人は出さない（20261201）
      if (!_matchesFilter(value)) {
        return;
      }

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

                            // 20261201 管理者のパスワードを確かめてから変える（違っていたら聞き直す。豊田さん）
                            final bool ok = await runWithAdminPassword(
                              context,
                              (String adminPassword) => loginUserNotifier.changeAdmin(
                                id: value.id,
                                isAdmin: newIsAdmin,
                                adminUserId: widget.loggedInUserId,
                                adminPassword: adminPassword,
                              ),
                            );
                            if (!ok) {
                              return;
                            }

                            final Map<String, LoginUserModel> newMap = Map<String, LoginUserModel>.from(
                              appParamState.keepLoginUserMap,
                            );

                            newMap[value.userId] = LoginUserModel(
                              id: value.id,
                              userId: value.userId,
                              isAdmin: newIsAdmin,
                              isDelete: value.isDelete,
                              course: value.course,
                              courseExpiresAt: value.courseExpiresAt,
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

                            // 20261201 管理者のパスワードを確かめてから変える（違っていたら聞き直す。豊田さん）
                            final bool ok = await runWithAdminPassword(
                              context,
                              (String adminPassword) => loginUserNotifier.changeDelete(
                                id: value.id,
                                isDelete: newIsDelete,
                                adminUserId: widget.loggedInUserId,
                                adminPassword: adminPassword,
                              ),
                            );
                            if (!ok) {
                              return;
                            }

                            final Map<String, LoginUserModel> newMap = Map<String, LoginUserModel>.from(
                              appParamState.keepLoginUserMap,
                            );

                            newMap[value.userId] = LoginUserModel(
                              id: value.id,
                              userId: value.userId,
                              isAdmin: value.isAdmin,
                              isDelete: newIsDelete,
                              course: value.course,
                              courseExpiresAt: value.courseExpiresAt,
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

                    // 有効期限（ボタンの下）。special のときは何も出さない。期限が空なら「期限なし」と出す
                    //   （振込の確かめ漏れにひと目で気づけるように。豊田さん 12/1）
                    if (value.displayCourse != 'special')
                      Text(
                        // value.courseExpiresDate.isEmpty ? '期限なし' : '〜${value.courseExpiresDate}',   // 旧（〜12/3）
                        value.courseExpiresDate.isEmpty ? '期限設定なし' : '〜${value.courseExpiresDate}',
                        style: const TextStyle(fontSize: 10, color: Colors.white),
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

  /// @ANCHOR-20261201-COURSE-CHANGE  コースと有効期限を変えるダイアログを開く。今のコース・期限が選ばれた状態で出る。
  ///   ラジオボタンとカレンダーで選んで「決定」を押したら、サーバ（DB の course・course_expires_at）を変えて、画面の一覧も変えて閉じる。
  Future<void> _openCourseDialog(LoginUserModel value) async {
    await OddsFinderDialog(
      context: context,
      paddingTop: context.screenSize.height * 0.05,
      paddingBottom: context.screenSize.height * 0.05,
      widget: _CourseEditDialog(
        user: value,
        onDecide: (String course, String expiresDate) async {
          // 20261201 管理者のパスワードを確かめてから変える（違っていたら聞き直す。豊田さん）
          final bool ok = await runWithAdminPassword(
            context,
            (String adminPassword) => loginUserNotifier.changeCourse(
              id: value.id,
              course: course,
              expiresDate: expiresDate,
              adminUserId: widget.loggedInUserId,
              adminPassword: adminPassword,
            ),
          );

          if (ok) {
            final Map<String, LoginUserModel> newMap = Map<String, LoginUserModel>.from(appParamState.keepLoginUserMap);

            // 期限はサーバと同じ決まりで作る（special は期限を触らない・空は期限なし・日付はその日の 23:59:59 まで）
            newMap[value.userId] = LoginUserModel(
              id: value.id,
              userId: value.userId,
              isAdmin: value.isAdmin,
              isDelete: value.isDelete,
              course: course,
              courseExpiresAt: (course == 'special')
                  ? value.courseExpiresAt
                  : (expiresDate.isEmpty ? '' : '$expiresDate 23:59:59'),
            );

            appParamNotifier.setKeepLoginUserMap(map: newMap);
          }

          return ok;
        },
      ),
    );
  }
}

/// @ANCHOR-20261201-COURSE-CHANGE  コースと有効期限を変えるダイアログの中身。
///   ラジオボタンで選んでも閉じない。コースと期限を選んでから「決定」で両方を保存する（おまかせ B。豊田さん 12/1）。
///   期限は選んだ日の終わり（23:59:59）まで。special のときは期限の欄を出さない（期限に関係なく見られるため）。
class _CourseEditDialog extends StatefulWidget {
  const _CourseEditDialog({required this.user, required this.onDecide});

  final LoginUserModel user;

  /// 「決定」で呼ぶ。コースと期限（YYYY-MM-DD・空なら期限なし）を渡す。保存できたら true。
  final Future<bool> Function(String course, String expiresDate) onDecide;

  @override
  State<_CourseEditDialog> createState() => _CourseEditDialogState();
}

/// コースと有効期限を変えるダイアログの状態。
class _CourseEditDialogState extends State<_CourseEditDialog> {
  late String _course = widget.user.displayCourse;
  late DateTime? _expiresDate = DateTime.tryParse(widget.user.courseExpiresDate);
  bool _sending = false;

  /// 日付を YYYY-MM-DD にする。
  String _format(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// 「決定」：サーバに送って、保存できたら閉じる。
  Future<void> _decide() async {
    setState(() => _sending = true);
    final bool ok = await widget.onDecide(_course, (_expiresDate == null) ? '' : _format(_expiresDate!));
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _sending = false);
    }
  }

  /// ダイアログの中身を組み立てる。
  @override
  Widget build(BuildContext context) {
    final DateTime today = DateTime.now();
    final DateTime initial = _expiresDate ?? today;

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
                Text('コースの変更（${widget.user.userId}）', style: const TextStyle(fontSize: 12)),
                Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                Expanded(
                  child: SingleChildScrollView(
                    // 20261201 利用者リストの上に重ねて出すので、後ろの文字が透けて読みにくかった（豊田さんのスマホ）。
                    //   中身の周りだけ、会員番号の一覧と同じ半透明の黒で囲む（ダイアログ全体は黒くしない）。
                    //   Container の色で囲むと、ラジオボタンの行（ListTile）が「背景や押したときの効果が隠れる」という
                    //   エラーを出すので、Material で囲む（見た目は同じ）。
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        RadioGroup<String>(
                          // DB が空（まだ決めていない）ときも、standard が選ばれている形で出す（空欄＝standard）
                          groupValue: _course,
                          onChanged: (String? course) {
                            if (course != null) {
                              setState(() => _course = course);
                            }
                          },
                          child: Column(
                            children: <String>['standard', 'medium', 'premium', 'special'].map((String course) {
                              return RadioListTile<String>(
                                value: course,
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(course, style: const TextStyle(fontSize: 13, color: Colors.white)),
                              );
                            }).toList(),
                          ),
                        ),

                        if (_course != 'special') ...<Widget>[
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '有効期限：${(_expiresDate == null) ? 'なし' : '${_format(_expiresDate!)} まで'}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              // 20261201 期限を空に戻すボタン（豊田さん「期限を空にできません」）。押してから「決定」で保存する
                              if (_expiresDate != null)
                                GestureDetector(
                                  onTap: () => setState(() => _expiresDate = null),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                                    ),
                                    // child: const Text('期限なし', style: TextStyle(fontSize: 10)),   // 旧（〜12/3）
                                    child: const Text('期限設定なし', style: TextStyle(fontSize: 10)),
                                  ),
                                ),
                            ],
                          ),
                          CalendarDatePicker(
                            // 期限の日が変わったら作り直す（選んだ日の月を出すため）
                            key: ValueKey<String>((_expiresDate == null) ? 'none' : _format(_expiresDate!)),
                            initialDate: initial,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                            onDateChanged: (DateTime d) => setState(() => _expiresDate = d),
                          ),
                        ],

                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: _sending
                              ? const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                                )
                              : ElevatedButton(onPressed: _decide, child: const Text('決定')),
                        ),
                      ],
                    ),
                    ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
