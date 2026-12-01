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
    _adminPasswordController.dispose();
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          '会員番号を発行するには、ご自身（管理者）のパスワードを入れてください。',
          style: TextStyle(fontSize: 12, color: Colors.white70),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _adminPasswordController,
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
    );
  }

  /// 発行ボタン・直前に発行した会員番号・発行した会員番号の一覧。
  Widget _buildMain() {
    return Column(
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

        if (_lastMemberNumber != null) ...<Widget>[
          const SizedBox(height: 16),
          _buildLastIssued(),
        ],

        const SizedBox(height: 24),
        const Text('発行した会員番号', style: TextStyle(fontSize: 12)),
        Divider(color: Colors.white.withValues(alpha: 0.4)),
        if (_members.isEmpty)
          const Text('まだありません', style: TextStyle(fontSize: 12, color: Colors.white54))
        else
          ..._members.map(_buildMemberRow),
      ],
    );
  }

  /// 直前に発行（または戻した）会員番号を大きく出し、LINE に貼れるようにコピーのボタンを付ける。
  Widget _buildLastIssued() {
    final String text = '馬眼力の会員番号：$_lastMemberNumber\n'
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
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(content: Text('コピーしました。LINE などに貼り付けて伝えてください。')),
                );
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

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.3))),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(userId, style: const TextStyle(fontSize: 16, letterSpacing: 2)),
                Text(statusLabel, style: TextStyle(fontSize: 10, color: statusColor)),
                if (resetRequestedAt != null)
                  Text(
                    'パスワードを戻してほしいというお願いあり（$resetRequestedAt）',
                    style: const TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.bold),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: _isBusy ? null : () => _confirmReset(userId),
            child: const Text('パスワードを戻す', style: TextStyle(fontSize: 11, color: Colors.orangeAccent)),
          ),
        ],
      ),
    );
  }

  /// パスワードを戻す前に、本当に戻すかを確かめる。
  Future<void> _confirmReset(String userId) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text('パスワードを戻しますか？', style: TextStyle(fontSize: 14, color: Colors.white)),
        content: Text(
          '会員番号 $userId のパスワードを「0000」に戻します。\n戻すと、今のパスワードでは入れなくなります。',
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
        // 「キャンセル」は置かない（画面の外を押せば閉じるため。12/1 豊田さん「統一してくれ」）
        actions: <Widget>[
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('実行'),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      await _reset(userId);
    }
  }

  /// 管理者の user_id とパスワード（サーバで確かめる）を付けて送る。
  Future<Map<String, dynamic>?> _post(APIPath path, {String? adminPassword, Map<String, String>? extra}) async {
    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data = (await client.post(
        path: path,
        body: <String, String>{
          'admin_user_id': widget.loggedInUserId,
          'admin_password': adminPassword ?? _adminPassword ?? '',
          ...?extra,
        },
      )) as Map<String, dynamic>;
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
        _members = ((data['data'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .toList();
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
    final Map<String, dynamic>? data = await _post(APIPath.resetMemberPassword, extra: <String, String>{'user_id': userId});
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
