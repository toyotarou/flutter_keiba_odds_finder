// =============================================================================
// ファイル名   : member_number_alert.dart
// 概要         : 会員番号の画面（管理者用）。メールアドレスを持たない人の会員番号を発行し、
//                発行した会員番号の一覧を見て、パスワードを忘れた人のパスワードを「0000」に戻す。
//                よっしーさんがスマホで使う前提の画面。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-12-01
// 最終更新日   : 2026-12-01
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/http/client.dart';
import '../../data/http/path.dart';
import '../../extensions/extensions.dart';
import '../parts/odds_finder_dialog.dart';

/// 会員番号の画面。
class MemberNumberAlert extends ConsumerStatefulWidget {
  const MemberNumberAlert({super.key, required this.loggedInUserId});

  final String loggedInUserId;

  @override
  ConsumerState<MemberNumberAlert> createState() => _MemberNumberAlertState();
}

/// 会員番号の画面の状態。
class _MemberNumberAlertState extends ConsumerState<MemberNumberAlert> {
  final TextEditingController _adminPasswordController = TextEditingController();

  /// 会員番号の絞り込み（前方一致。12/1 豊田さん）
  final TextEditingController _filterController = TextEditingController();
  String _filter = '';

  /// パスワードを戻してほしいというお願いがある会員だけを出すか（会員が増えたときに探しやすくする・12/1 豊田さん）
  bool _onlyResetRequested = false;

  /// 確かめ済みの管理者のパスワード（この画面を開いている間だけ覚える）。
  String? _adminPassword;

  bool _isBusy = false;
  String? _errorText;

  /// 直前に発行（またはパスワードを戻した）会員番号と、0000 の有効期限。
  String? _lastMemberNumber;
  String? _lastExpiresAt;
  String _lastActionLabel = '';

  List<Map<String, dynamic>> _members = <Map<String, dynamic>>[];

  /// 入力欄を破棄する。
  @override
  void dispose() {
    // 画面を閉じたらキーボードも閉じる（閉じた後もキーボードが出たままになっていた・12/1 豊田さんの実機）
    FocusManager.instance.primaryFocus?.unfocus();
    _adminPasswordController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  /// 会員番号の画面を組み立てる。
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
                const Text('会員番号の発行（メールなしの方）', style: TextStyle(fontSize: 12)),
                Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                Expanded(
                  child: SingleChildScrollView(
                    child: (_adminPassword == null) ? _buildAdminPasswordForm() : _buildMain(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 最初に、管理者のパスワードを入れてもらう（サーバで確かめる）。
  Widget _buildAdminPasswordForm() {
    // @ANCHOR-20261203-MEMBER-FORM-BOX  入力の所を半透明の黒で囲む（利用者リストと同じ。豊田さん 12/3）
    return _formBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('会員番号を発行するには、ご自身（管理者）のパスワードを入れてください。', style: TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 12),
          TextField(
            controller: _adminPasswordController,
            onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
            obscureText: true,
            decoration: const InputDecoration(
              isDense: true,
              hintText: '管理者のパスワード',
              filled: true,
              border: OutlineInputBorder(),
            ),
            style: const TextStyle(fontSize: 13, color: Colors.white),
          ),
          const SizedBox(height: 12),

          // @ANCHOR-20261207-HIDE-TOYODA-BUTTON2  管理者のパスワードの「toyoda」ボタンも外した（パスワードの文字が Web のアプリに入らないように。ログイン画面と同じ 12/6 の対応の残り）
          // // 豊田さんの簡単入力（login_screen.dart の「toyoda」ボタンと同じ。12/1 豊田さん依頼）。販売の前に必ず消す
          // ElevatedButton(
          // onPressed: () {
          // _adminPasswordController.text = 'hidechy4819';
          // },
          // child: const Text('toyoda'),
          // ),

          const SizedBox(height: 12),
          if (_errorText != null) ...<Widget>[
            Text(_errorText!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
            const SizedBox(height: 12),
          ],
          if (_isBusy)
            const CircularProgressIndicator(color: Colors.greenAccent)
          else
            ElevatedButton(
              onPressed: () async {
                final String password = _adminPasswordController.text.trim();
                if (password.isEmpty) {
                  setState(() => _errorText = 'パスワードを入れてください。');
                  return;
                }
                await _loadMembers(adminPassword: password);
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withValues(alpha: 0.3)),
              child: const Text('次へ'),
            ),
        ],
      ),
    );
  }

  /// @ANCHOR-20261203-MEMBER-FORM-BOX  入力の所を囲む半透明の黒（一覧の囲みと同じ見た目）。
  Widget _formBox({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: child,
    );
  }

  /// 発行ボタン・直前に発行した会員番号・発行した会員番号の一覧。
  Widget _buildMain() {
    // @ANCHOR-20261203-MEMBER-ONE-BOX  黒の囲みは画面の中身全体で1つにする（豊田さん 12/3 14:12）。中の囲みはやめた
    return _formBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // @ANCHOR-20261203-MEMBER-FORM-BOX  発行ボタン〜直前に発行した会員番号を、半透明の黒で囲む
          // _formBox(   // 旧（12/3 14:06〜14:12）
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (_isBusy)
                  const Center(child: CircularProgressIndicator(color: Colors.greenAccent))
                else
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _issue,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withValues(alpha: 0.3)),
                      child: const Text('会員番号を発行', style: TextStyle(fontSize: 14)),
                    ),
                  ),

                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(_errorText!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
                ],

                if (_lastMemberNumber != null) ...<Widget>[const SizedBox(height: 16), _buildLastIssued()],
              ],
            ),
          ),

          const SizedBox(height: 24),
          const Text('発行した会員番号', style: TextStyle(fontSize: 12)),
          Divider(color: Colors.white.withValues(alpha: 0.4)),
          // @ANCHOR-20261203-MEMBER-FORM-BOX  絞り込みのボタンと入力欄を、半透明の黒で囲む
          // _formBox(   // 旧（12/3 14:06〜14:12）
          SizedBox(
            width: double.infinity,
            child: Column(
              children: <Widget>[
                // パスワードを戻してほしいというお願いがある会員だけに絞るボタン（件数つき。お願いが無いときは押せない）
                Builder(
                  builder: (BuildContext context) {
                    final int requestCount = _members
                        .where((Map<String, dynamic> m) => m['reset_requested_at'] != null)
                        .length;
                    return SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: (requestCount == 0 && !_onlyResetRequested)
                            ? null
                            : () => setState(() => _onlyResetRequested = !_onlyResetRequested),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _onlyResetRequested ? Colors.redAccent.withValues(alpha: 0.3) : null,
                          side: BorderSide(color: requestCount > 0 ? Colors.redAccent : Colors.white24),
                        ),
                        child: Text(
                          _onlyResetRequested ? 'すべての会員番号を表示' : 'パスワードを戻すユーザーだけを表示（$requestCount件）',
                          style: TextStyle(
                            fontSize: 12,
                            color: requestCount > 0 || _onlyResetRequested ? Colors.redAccent : Colors.white38,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                // 会員番号の絞り込み：入れた数字で始まる会員番号だけを一覧に出す（前方一致）
                TextField(
                  controller: _filterController,
                  onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '会員番号で絞り込み（頭から入力）',
                    filled: true,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _filter.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _filterController.clear();
                              setState(() => _filter = '');
                            },
                          ),
                  ),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  onChanged: (String v) => setState(() => _filter = v.trim()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // if (_members.isEmpty)
          //   const Text('まだありません', style: TextStyle(fontSize: 12, color: Colors.white54))
          // else
          //   ..._members.map(_buildMemberRow),   // 旧（20261201 11:30 まで）
          if (_members.isEmpty)
            const Text('まだありません', style: TextStyle(fontSize: 12, color: Colors.white54))
          else if (_filteredMembers.isEmpty)
            const Text('当てはまる会員番号はありません', style: TextStyle(fontSize: 12, color: Colors.white54))
          // 20261201 一覧全体を1つの半透明の黒で囲む（利用者リストと同じ囲み方。豊田さん）
          else
            // Container(   // 旧（〜12/4）：囲みをやめたので SizedBox に
            SizedBox(
              width: double.infinity,
              // padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              // decoration: BoxDecoration(
              //   color: Colors.black.withValues(alpha: 0.5),
              //   borderRadius: BorderRadius.circular(5),
              //   border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              // ),   // 旧（〜12/3 14:12）：一覧だけの黒の囲み。全体を1つで囲んだのでやめた
              child: Column(children: _filteredMembers.map(_buildMemberRow).toList()),
            ),
        ],
      ),
    );
  }

  /// 絞り込みの数字で始まる会員番号だけ（何も入れていなければ全部）。
  // List<Map<String, dynamic>> get _filteredMembers => _filter.isEmpty
  //     ? _members
  //     : _members.where((Map<String, dynamic> m) => (m['user_id'] ?? '').toString().startsWith(_filter)).toList();   // 旧（20261201 11:37 まで）
  /// 「お願いだけ」を押していれば、お願いがある会員だけに絞る。
  List<Map<String, dynamic>> get _filteredMembers => _members
      .where((Map<String, dynamic> m) => _filter.isEmpty || (m['user_id'] ?? '').toString().startsWith(_filter))
      .where((Map<String, dynamic> m) => !_onlyResetRequested || m['reset_requested_at'] != null)
      .toList();

  /// 直前に発行（または戻した）会員番号を大きく出し、LINE に貼れるようにコピーのボタンを付ける。
  Widget _buildLastIssued() {
    final String text =
        '馬眼力の会員番号：$_lastMemberNumber\n'
        '初期パスワード：0000\n'
        '最初のログインで、ご自身のパスワードに変えてください。\n'
        '（0000 は $_lastExpiresAt まで使えます）';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(_lastActionLabel, style: const TextStyle(fontSize: 12, color: Colors.greenAccent)),
          const SizedBox(height: 8),
          SelectableText(
            _lastMemberNumber!,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, letterSpacing: 4),
          ),
          const SizedBox(height: 4),
          Text('初期パスワード：0000（$_lastExpiresAt まで）', style: const TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (mounted) {
                ScaffoldMessenger.maybeOf(
                  context,
                )?.showSnackBar(const SnackBar(content: Text('コピーしました。LINE などに貼り付けて伝えてください。')));
              }
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('伝える文をコピー'),
          ),
        ],
      ),
    );
  }

  /// 発行した会員番号の1行（会員番号・状態・パスワードを戻すボタン）。
  Widget _buildMemberRow(Map<String, dynamic> m) {
    final String userId = (m['user_id'] ?? '').toString();
    final String status = (m['status'] ?? '').toString();
    final String? expiresAt = m['expires_at'] as String?;
    // @ANCHOR-20261201-PASSWORD-RESET  パスワードを戻してほしいというお願いがあれば、赤く出す
    final String? resetRequestedAt = m['reset_requested_at'] as String?;
    // @ANCHOR-20261203-MEMBER-SHOW-DELETED  無効にした会員番号は「無効」と出して暗くする（パスワードを戻すボタンは出さない）
    final bool isDeleted = m['is_delete'] == true;

    final String statusLabel = switch (status) {
      'initial' => '0000 のまま（${expiresAt ?? ''} まで）',
      'expired' => '0000 のまま・期限切れ',
      'changed' => 'パスワード変更済み',
      _ => status,
    };
    final Color statusColor = switch (status) {
      'initial' => Colors.yellowAccent,
      'expired' => Colors.redAccent,
      _ => Colors.white54,
    };

    // return Container(
    //   decoration: BoxDecoration(
    //     border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
    //   ),
    //   padding: const EdgeInsets.symmetric(vertical: 8),   // 旧（20261201 11:28 まで）
    // 20261201 黒の囲みは一覧全体に1つだけにしたので、1件ずつは下線で区切る（豊田さん）
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Opacity(
        // opacity: isDeleted ? 0.4 : 1.0,   // 旧（12/3 14:10 豊田さん「文字が見にくい」）
        opacity: isDeleted ? 0.7 : 1.0,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // Text(userId, style: const TextStyle(fontSize: 16, letterSpacing: 2)),   // 旧（〜12/3）
                  Row(
                    children: <Widget>[
                      Text(userId, style: const TextStyle(fontSize: 16, letterSpacing: 2)),
                      if (isDeleted) ...<Widget>[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          // 札は塗りつぶして読みやすく（12/3 14:10）
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text(
                            '無効',
                            style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(statusLabel, style: TextStyle(fontSize: 10, color: statusColor)),
                  if (resetRequestedAt != null)
                    Text(
                      'パスワードを戻してほしいというお願いあり（$resetRequestedAt）',
                      style: const TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.bold),
                    ),
                ],
              ),
            ),
            if (!isDeleted)
              TextButton(
                onPressed: _isBusy ? null : () => _confirmReset(userId),
                child: const Text('パスワードを戻す', style: TextStyle(fontSize: 11, color: Colors.orangeAccent)),
              ),
          ],
        ),
      ),
    );
  }

  /// パスワードを戻す前に、本当に戻すかを確かめる。
  Future<void> _confirmReset(String userId) async {
    // 小さいダイアログもアプリ共通の OddsFinderDialog で出す（上下の余白で大きさを縮める。12/1 豊田さん）
    bool ok = false;
    await OddsFinderDialog(
      context: context,
      paddingTop: context.screenSize.height * 0.3,
      paddingBottom: context.screenSize.height * 0.3,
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
                    const Text('パスワードを戻しますか？', style: TextStyle(fontSize: 12)),
                    Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                    // @ANCHOR-20261203-RESET-CONFIRM-BOX  見出しと太線の下を半透明の黒で囲む（豊田さん 12/3 14:47）
                    Expanded(
                      child: _formBox(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '会員番号 $userId のパスワードを「0000」に戻します。\n戻すと、今のパスワードでは入れなくなります。',
                                style: const TextStyle(fontSize: 12, color: Colors.white70),
                              ),
                              const SizedBox(height: 16),
                              // 「キャンセル」は置かない（画面の外を押せば閉じるため。12/1 豊田さん「統一してくれ」）
                              Align(
                                alignment: Alignment.centerRight,
                                child: ElevatedButton(
                                  onPressed: () {
                                    ok = true;
                                    Navigator.of(dialogContext).pop();
                                  },
                                  child: const Text('実行'),
                                ),
                              ),
                            ],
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
    if (ok) {
      await _reset(userId);
    }
  }

  /// 管理者の user_id とパスワード（サーバで確かめる）を付けて送る。
  Future<Map<String, dynamic>?> _post(APIPath path, {String? adminPassword, Map<String, String>? extra}) async {
    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data =
          (await client.post(
                path: path,
                body: <String, String>{
                  'admin_user_id': widget.loggedInUserId,
                  'admin_password': adminPassword ?? _adminPassword ?? '',
                  ...?extra,
                },
              ))
              as Map<String, dynamic>;
      return data;
    } catch (_) {
      return null;
    }
  }

  /// サーバの返事の message を、画面に出す日本語にする。
  String _messageOf(Map<String, dynamic>? data, String fallback) {
    if (data == null) {
      return '通信に失敗しました。通信環境を確認してください。';
    }
    return switch ((data['message'] ?? '').toString()) {
      'admin_wrong_password' => '管理者のパスワードが違います。',
      'admin_required' => '管理者のパスワードを入れてください。',
      'not_found' => 'その会員番号は見つかりません。',
      'admin_cannot_reset' => '管理者のパスワードは戻せません。',
      'Too Many Attempts.' => '回数が多すぎます。1分ほど待ってから、もう一度お試しください。',
      _ => fallback,
    };
  }

  /// 発行した会員番号の一覧を読む。最初の1回は、管理者のパスワードの確かめも兼ねる。
  Future<void> _loadMembers({String? adminPassword}) async {
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    final Map<String, dynamic>? data = await _post(APIPath.getMemberNumbers, adminPassword: adminPassword);
    if (!mounted) {
      return;
    }
    setState(() {
      _isBusy = false;
      if (data != null && data['success'] == true) {
        if (adminPassword != null) {
          _adminPassword = adminPassword;
          _adminPasswordController.clear();
        }
        _members = ((data['data'] as List<dynamic>?) ?? <dynamic>[]).whereType<Map<String, dynamic>>().toList();
      } else {
        _errorText = _messageOf(data, '一覧を読めませんでした。');
      }
    });
  }

  /// 会員番号を発行する。
  Future<void> _issue() async {
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    final Map<String, dynamic>? data = await _post(APIPath.issueMemberNumber);
    if (!mounted) {
      return;
    }
    if (data != null && data['success'] == true) {
      setState(() {
        _lastMemberNumber = (data['user_id'] ?? '').toString();
        _lastExpiresAt = (data['expires_at'] ?? '').toString();
        _lastActionLabel = '会員番号を発行しました';
      });
      await _loadMembers();
    } else {
      setState(() {
        _isBusy = false;
        _errorText = _messageOf(data, '会員番号を発行できませんでした。');
      });
    }
  }

  /// パスワードを「0000」に戻す。
  Future<void> _reset(String userId) async {
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    final Map<String, dynamic>? data = await _post(
      APIPath.resetMemberPassword,
      extra: <String, String>{'user_id': userId},
    );
    if (!mounted) {
      return;
    }
    if (data != null && data['success'] == true) {
      setState(() {
        _lastMemberNumber = (data['user_id'] ?? '').toString();
        _lastExpiresAt = (data['expires_at'] ?? '').toString();
        _lastActionLabel = 'パスワードを 0000 に戻しました';
      });
      await _loadMembers();
    } else {
      setState(() {
        _isBusy = false;
        _errorText = _messageOf(data, 'パスワードを戻せませんでした。');
      });
    }
  }
}
