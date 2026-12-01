// // =============================================================================
// // ファイル名   : admin_menu_alert.dart
// // 概要         : 管理者メニュー。利用者リスト・プッシュ通知ユーザー・データ件数・開発者向けお知らせ・
// //                AI 分析の取得状況の各画面を開く。
// // 作成者       : Hideyuki Toyoda
// // 作成日       : 2026-06-25
// // 最終更新日   : 2026-12-01
// // =============================================================================
//
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../data/http/client.dart';
// import '../../data/http/path.dart';
//
// import '../../extensions/extensions.dart';
// import '../parts/odds_finder_dialog.dart';
// import 'ai_analysis_get_status_alert.dart';
// import 'data_count_display_alert.dart';
// import 'developer_news_minutes_display_alert.dart';
// import 'login_user_list_display_alert.dart';
// import 'member_number_alert.dart';
// import 'push_notifier_user_list_display_alert.dart';
//
// /// 管理者メニューの画面。
// class AdminMenuAlert extends ConsumerStatefulWidget {
//   const AdminMenuAlert({super.key, required this.loggedInUserId});
//
//   final String loggedInUserId;
//
//   @override
//   ConsumerState<AdminMenuAlert> createState() => _AdminMenuAlertState();
// }
//
// /// 管理者メニューの画面の状態。
// class _AdminMenuAlertState extends ConsumerState<AdminMenuAlert> {
//   /// @ANCHOR-20261201-PASSWORD-RESET  パスワードを戻してほしいというお願いの件数（会員番号のボタンに赤い印で出す）
//   int _resetRequestCount = 0;
//
//   /// 開いたときに、お願いの件数を読む。
//   @override
//   void initState() {
//     super.initState();
//     _loadResetRequestCount();
//   }
//
//   /// お願いの件数をサーバから読む。読めないときは 0 のまま（赤い印を出さない）。
//   Future<void> _loadResetRequestCount() async {
//     try {
//       final HttpClient client = ref.read(httpClientProvider);
//       final Map<String, dynamic> data =
//           (await client.get(path: APIPath.getPasswordResetRequestCount)) as Map<String, dynamic>;
//       final int count = (data['count'] as num?)?.toInt() ?? 0;
//       if (mounted) {
//         setState(() => _resetRequestCount = count);
//       }
//     } catch (_) {
//       // 件数が読めなくても、メニューはそのまま使える
//     }
//   }
//
//   /// 管理者メニューの画面（各画面を開くボタンの一覧）を組み立てる。
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: Colors.transparent,
//       body: SafeArea(
//         child: DefaultTextStyle(
//           style: const TextStyle(color: Colors.white),
//           child: Padding(
//             padding: const EdgeInsets.all(20),
//             // @ANCHOR-20261201-MEMBER-NUMBER  ボタンを1つ足したので、キーボードが出て高さが減ると下がはみ出していた（12/1 豊田さんのスマホ）。
//             //   はみ出さないよう、縦に動かせるようにする。
//             child: SingleChildScrollView(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: <Widget>[
//                 const Text('管理者メニュー', style: TextStyle(fontSize: 12)),
//                 Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
//
//                 _buildMenuButton(
//                   label: '利用者リスト',
//                   onTap: () => OddsFinderDialog(
//                     context: context,
//                     widget: LoginUserListDisplayAlert(loggedInUserId: widget.loggedInUserId),
//                   ),
//                 ),
//
//                 SizedBox(height: context.screenSize.height * 0.02),
//
//                 // @ANCHOR-20261201-MEMBER-NUMBER  メールアドレスを持たない人の会員番号の発行・パスワードを戻す
//                 _buildMenuButton(
//                   label: '会員番号の発行（メールなしの方）',
//                   badgeCount: _resetRequestCount,   // @ANCHOR-20261201-PASSWORD-RESET  パスワードを戻してほしいというお願いの件数
//                   color: Colors.greenAccent.withValues(alpha: 0.1),
//                   onTap: () async {
//                     await OddsFinderDialog(
//                       context: context,
//                       widget: MemberNumberAlert(loggedInUserId: widget.loggedInUserId),
//                     );
//                     // 会員番号の画面でパスワードを戻したら件数が減るので、閉じたら読み直す
//                     await _loadResetRequestCount();
//                   },
//                 ),
//
//                 SizedBox(height: context.screenSize.height * 0.02),
//
//                 _buildMenuButton(
//                   label: 'プッシュ通知ユーザーリスト',
//                   onTap: () => OddsFinderDialog(
//                     context: context,
//                     widget: PushNotifierUserListDisplayAlert(loggedInUserId: widget.loggedInUserId),
//                   ),
//                 ),
//
//                 SizedBox(height: context.screenSize.height * 0.02),
//
//                 _buildMenuButton(
//                   label: 'サマリーテーブル確認',
//                   color: Colors.yellowAccent.withValues(alpha: 0.1),
//                   onTap: () => OddsFinderDialog(context: context, widget: const DataCountDisplayAlert()),
//                 ),
//
//                 SizedBox(height: context.screenSize.height * 0.02),
//
//                 _buildMenuButton(
//                   label: 'developer news',
//                   color: Colors.purpleAccent.withValues(alpha: 0.1),
//                   onTap: () => OddsFinderDialog(context: context, widget: const DeveloperNewsMinutesDisplayAlert()),
//                 ),
//
//                 SizedBox(height: context.screenSize.height * 0.02),
//
//                 _buildMenuButton(
//                   label: 'ai analysis',
//                   color: Colors.lightBlueAccent.withValues(alpha: 0.1),
//                   onTap: () => OddsFinderDialog(context: context, widget: const AiAnalysisGetStatusAlert()),
//                 ),
//               ],
//             ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
//
//   /// メニューのボタン1つぶんを表示する。[color] を渡すと背景に色を付ける。
//   /// [badgeCount] が1以上なら、右上に赤い印（件数）を出す。
//   Widget _buildMenuButton({required String label, required VoidCallback onTap, Color? color, int badgeCount = 0}) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         width: double.infinity,
//         height: context.screenSize.height * 0.1,
//         decoration: BoxDecoration(
//           border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
//           borderRadius: BorderRadius.circular(5),
//           color: color,
//         ),
//         padding: const EdgeInsets.symmetric(vertical: 6),
//         child: Stack(
//           children: <Widget>[
//             Center(child: Text(label, style: const TextStyle(fontSize: 12))),
//             if (badgeCount > 0)
//               Positioned(
//                 top: 0,
//                 right: 6,
//                 child: Container(
//                   padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
//                   decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
//                   child: Text('$badgeCount', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
//                 ),
//               ),
//           ],
//         ),
//       ),
//     );
//   }
// }
