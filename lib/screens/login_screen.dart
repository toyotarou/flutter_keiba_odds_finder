// =============================================================================
// ファイル名   : login_screen.dart
// 概要         : ログイン画面。ユーザーIDとパスワードでログインし、新規登録画面へも進める。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-18
// 最終更新日   : 2026-12-01
// =============================================================================

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/http/client.dart';
import '../data/http/path.dart';
import '../extensions/extensions.dart';
import '../services/fcm_service.dart';
import 'parts/error_confirm_dialog.dart';
import 'parts/odds_finder_dialog.dart';
import 'signup_screen.dart';

/// ログイン画面。
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, required this.onLoginSuccess});

  final void Function(String userId) onLoginSuccess;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

/// ログイン画面の状態。
class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _userIdController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final List<FocusNode> _focusNodes = List<FocusNode>.generate(2, (_) => FocusNode());
  bool _passwordObscure = true;
  bool _isLoading = false;

  /// 入力欄の制御とフォーカスを破棄する。
  @override
  void dispose() {
    _userIdController.dispose();
    _passwordController.dispose();
    for (final FocusNode node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// ログイン画面を組み立てる。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          child: Stack(
            children: <Widget>[
              Image.asset('assets/images/gold_title.png'),
              SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(height: context.screenSize.height * 0.38),
                    _buildInputCard(),
                    const SizedBox(height: 20),

                    // @ANCHOR-20261206-HIDE-TOYODA-BUTTON  豊田のIDとパスワードを入れる簡単ログインのボタンは出さない（12/5 豊田。お客様に見せる時期が近いため）
                    //   コメントにしたので、IDとパスワードの文字は Web のアプリ（main.dart.js）にも入らなくなる
                    // ElevatedButton(
                    //   onPressed: () {
                    //     _userIdController.text = 'toyohide';
                    //     _passwordController.text = 'hidechy4819';
                    //   },
                    //   child: const Text('toyoda'),
                    // ),

                    // const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        TextButton(
                          onPressed: _isLoading ? null : _goToSignup,
                          child: const Text('SIGN UP', style: TextStyle(color: Colors.white70)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ユーザーID・パスワードの入力欄と、ログイン・新規登録のボタンを表示する。
  Widget _buildInputCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      decoration: BoxDecoration(
        boxShadow: <BoxShadow>[BoxShadow(blurRadius: 24, spreadRadius: 16, color: Colors.black.withOpacity(0.2))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(
            width: context.screenSize.width,
            margin: const EdgeInsets.all(5),
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.5),
            ),
            child: Column(
              children: <Widget>[
                const SizedBox(height: 20),
                TextField(
                  controller: _userIdController,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    // hintText: 'ユーザーID',   // 旧（20261201 まで）
                    hintText: 'ユーザーID（会員番号）',
                    filled: true,
                    border: OutlineInputBorder(),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white54)),
                  ),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
                  focusNode: _focusNodes[0],
                  onTap: () => context.showKeyboard(_focusNodes[0]),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _passwordController,
                  obscureText: _passwordObscure,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    hintText: 'パスワード',
                    filled: true,
                    border: const OutlineInputBorder(),
                    focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white54)),
                    suffixIcon: IconButton(
                      icon: Icon(_passwordObscure ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _passwordObscure = !_passwordObscure),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
                  focusNode: _focusNodes[1],
                  onTap: () => context.showKeyboard(_focusNodes[1]),
                ),
                const SizedBox(height: 20),
                if (_isLoading)
                  const CircularProgressIndicator(color: Colors.greenAccent)
                else
                  ElevatedButton(
                    onPressed: _login,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withOpacity(0.3)),
                    child: const Text('LOGIN'),
                  ),
                // @ANCHOR-20261201-PASSWORD-RESET  パスワードをお忘れの方の受付
                TextButton(
                  onPressed: _isLoading
                      ? null
                      // 小さいダイアログもアプリ共通の OddsFinderDialog で出す（上下の余白で大きさを縮める。12/1 豊田さん）
                      : () => OddsFinderDialog(
                          context: context,
                          widget: const _ForgotPasswordDialog(),
                          paddingTop: context.screenSize.height * 0.2,
                          paddingBottom: context.screenSize.height * 0.2,
                        ),
                  child: const Text('パスワードをお忘れの方はこちら', style: TextStyle(fontSize: 12, color: Colors.white70)),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 新規登録画面を開く。登録できたら、そのユーザーIDとパスワードを入力欄に入れる。
  Future<void> _goToSignup() async {
    final Map<String, String>? result = await Navigator.push<Map<String, String>>(
      context,
      // ignore: inference_failure_on_instance_creation, always_specify_types
      MaterialPageRoute(builder: (_) => const SignupScreen()),
    );
    if (result != null && mounted) {
      _userIdController.text = result['user_id'] ?? '';
      _passwordController.text = result['password'] ?? '';
    }
  }

  /// 入力したユーザーIDとパスワードでログインする。成功したらユーザーIDを端末に保存し、ホーム画面へ進む。
  Future<void> _login() async {
    final String userId = _userIdController.text.trim();
    final String password = _passwordController.text.trim();

    if (userId.isEmpty || password.isEmpty) {
      errorConfirmDialog(context: context, title: 'エラー', content: 'ユーザーIDとパスワードを入力してください。');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data =
          (await client.post(path: APIPath.signin, body: <String, String>{'user_id': userId, 'password': password}))
              as Map<String, dynamic>;

      if (data['success'] == true) {
        final String loggedInUserId = data['user_id'] as String;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('loggedInUserId', loggedInUserId);

        unawaited(FcmService.registerToken(userId: loggedInUserId));

        if (mounted) {
          widget.onLoginSuccess(loggedInUserId);
        }
      } else if (data['message'] == 'unverified') {
        if (!mounted) {
          return;
        }
        errorConfirmDialog(context: context, title: 'エラー', content: 'メールアドレスの確認が完了していません。\n届いたメール内のリンクをクリックしてください。');
      } else if (data['message'] == 'password_change_required') {
        // @ANCHOR-20261201-MEMBER-NUMBER  初期パスワード（0000）のままなので、パスワードの変更を強制する（サーバもログインさせない）
        if (!mounted) {
          return;
        }
        final String? newPassword = await _showChangePasswordDialog(userId: userId, currentPassword: password);
        if (newPassword != null && mounted) {
          _passwordController.text = newPassword;
          setState(() => _isLoading = false);
          await _login();
          return;
        }
      } else if (data['message'] == 'initial_password_expired') {
        if (!mounted) {
          return;
        }
        errorConfirmDialog(
          context: context,
          title: 'エラー',
          content: '初期パスワード（0000）の有効期限（7日）が切れています。\n会員番号を受け取った方に、パスワードを戻すよう頼んでください。',
        );
      } else if (data['message'] == 'Too Many Attempts.') {
        if (!mounted) {
          return;
        }
        errorConfirmDialog(context: context, title: 'エラー', content: 'ログインの回数が多すぎます。\n1分ほど待ってから、もう一度お試しください。');
      } else {
        if (!mounted) {
          return;
        }
        errorConfirmDialog(context: context, title: 'エラー', content: 'ユーザーIDまたはパスワードが正しくありません。');
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      errorConfirmDialog(context: context, title: 'エラー', content: 'ログインに失敗しました。通信環境を確認してください。');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  /// @ANCHOR-20261201-MEMBER-NUMBER  パスワード変更フォーム（初期パスワード 0000 でログインしたときに必ず出す）。
  /// 変更できたら新しいパスワードを返す。閉じたら null。
  //   入力欄の制御は、フォーム（_ChangePasswordDialog）の側で作って、閉じ終わってから破棄する
  //   （ここで閉じた直後に破棄すると、閉じる動きの途中で「破棄した入力欄を使った」エラーになった・12/1 豊田さんの実機）。
  Future<String?> _showChangePasswordDialog({required String userId, required String currentPassword}) async {
    // 画面の外を押せば閉じる（ほかのダイアログとそろえる。閉じてもサーバは 0000 のままではログインさせないので、変更の強制は崩れない）
    // 小さいダイアログもアプリ共通の OddsFinderDialog で出す（上下の余白で大きさを縮める。12/1 豊田さん）
    String? newPassword;
    await OddsFinderDialog(
      context: context,
      widget: _ChangePasswordDialog(
        userId: userId,
        currentPassword: currentPassword,
        onChanged: (String value) => newPassword = value,
      ),
      paddingTop: context.screenSize.height * 0.2,
      paddingBottom: context.screenSize.height * 0.2,
    );
    return newPassword;
  }
}

/// @ANCHOR-20261201-MEMBER-NUMBER  パスワード変更フォーム。入力欄の制御はここで持ち、フォームが閉じ終わったときに破棄する。
class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog({required this.userId, required this.currentPassword, required this.onChanged});

  final String userId;
  final String currentPassword;

  /// 変更できたときに、新しいパスワードを呼び出し側へ渡す。
  final ValueChanged<String> onChanged;

  @override
  ConsumerState<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

/// パスワード変更フォームの状態。
class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  String? _errorText;
  bool _sending = false;

  /// 入力欄の制御を破棄する（フォームが閉じ終わってから呼ばれる）。
  @override
  void dispose() {
    FocusManager.instance.primaryFocus?.unfocus(); // 閉じたらキーボードも閉じる
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  /// 新しいパスワードを確かめてから、サーバに送る。変更できたら新しいパスワードを返して閉じる。
  Future<void> _submit() async {
    final String newPassword = _newController.text.trim();
    final String confirm = _confirmController.text.trim();
    if (newPassword.length < 4) {
      setState(() => _errorText = '新しいパスワードは4文字以上にしてください。');
      return;
    }
    if (newPassword == '0000') {
      setState(() => _errorText = '「0000」は使えません。別のパスワードにしてください。');
      return;
    }
    if (newPassword != confirm) {
      setState(() => _errorText = '確認用のパスワードが一致しません。');
      return;
    }
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data =
          (await client.post(
                path: APIPath.changePassword,
                body: <String, String>{
                  'user_id': widget.userId,
                  'current_password': widget.currentPassword,
                  'new_password': newPassword,
                },
              ))
              as Map<String, dynamic>;
      if (!mounted) {
        return;
      }
      if (data['success'] == true) {
        widget.onChanged(newPassword);
        Navigator.of(context).pop();
        return;
      }
      final String message = (data['message'] ?? '').toString();
      setState(() {
        _sending = false;
        _errorText = switch (message) {
          'initial_password_expired' => '初期パスワードの有効期限（7日）が切れています。会員番号を受け取った方に、パスワードを戻すよう頼んでください。',
          'too_short' => '新しいパスワードは4文字以上にしてください。',
          'same_password' => '「0000」と今のパスワードは使えません。',
          'Too Many Attempts.' => '回数が多すぎます。1分ほど待ってから、もう一度お試しください。',
          _ => 'パスワードを変更できませんでした。',
        };
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _sending = false;
        _errorText = '通信に失敗しました。通信環境を確認してください。';
      });
    }
  }

  /// パスワード変更フォームを組み立てる。
  @override
  Widget build(BuildContext context) {
    return _smallDialogFrame(
      title: 'パスワードを変更してください',
      children: <Widget>[
        const Text(
          '初期パスワード（0000）のままでは使えません。\nご自身だけが知っているパスワード（4文字以上）に変えてください。',
          style: TextStyle(fontSize: 12, color: Colors.white70),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _newController,
          onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
          obscureText: true,
          decoration: const InputDecoration(
            isDense: true,
            hintText: '新しいパスワード',
            filled: true,
            border: OutlineInputBorder(),
          ),
          style: const TextStyle(fontSize: 13, color: Colors.white),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirmController,
          onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
          obscureText: true,
          decoration: const InputDecoration(
            isDense: true,
            hintText: '新しいパスワード（確認のためもう一度）',
            filled: true,
            border: OutlineInputBorder(),
          ),
          style: const TextStyle(fontSize: 13, color: Colors.white),
        ),
        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(_errorText!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
        ],
        const SizedBox(height: 16),
        // 「キャンセル」は置かない（画面の外を押せば閉じるため。12/1 豊田さん「統一してくれ」）
        Align(
          alignment: Alignment.centerRight,
          child: _sending
              ? const Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withOpacity(0.3)),
                  child: const Text('変更'),
                ),
        ),
      ],
    );
  }
}

/// @ANCHOR-20261201-PASSWORD-RESET  パスワードをお忘れの方の受付。会員番号またはメールアドレスを入れて送る。
///   メールアドレスの人には、パスワードを決め直すリンクがメールで届く。
///   会員番号の人は、管理者がご本人を確かめてからパスワードを「0000」に戻す（自分で押しても戻らない＝乗っ取りを防ぐ）。
///   入れた番号・アドレスが実在するかどうかは、画面に出さない。
class _ForgotPasswordDialog extends ConsumerStatefulWidget {
  const _ForgotPasswordDialog();

  @override
  ConsumerState<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

/// パスワードをお忘れの方の受付の状態。
class _ForgotPasswordDialogState extends ConsumerState<_ForgotPasswordDialog> {
  final TextEditingController _identifierController = TextEditingController();
  String? _errorText;
  bool _sending = false;
  bool _done = false;

  static const String _notice = 'パスワードを戻すまでに、3日ほどかかる場合があります。';

  /// 入力欄の制御を破棄する（受付の画面が閉じ終わってから呼ばれる）。
  @override
  void dispose() {
    FocusManager.instance.primaryFocus?.unfocus(); // 閉じたらキーボードも閉じる
    _identifierController.dispose();
    super.dispose();
  }

  /// 入れた会員番号またはメールアドレスをサーバに送る。
  Future<void> _submit() async {
    final String identifier = _identifierController.text.trim();
    if (identifier.isEmpty) {
      setState(() => _errorText = '会員番号またはメールアドレスを入れてください。');
      return;
    }
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data =
          (await client.post(path: APIPath.requestPasswordReset, body: <String, String>{'identifier': identifier}))
              as Map<String, dynamic>;
      if (!mounted) {
        return;
      }
      setState(() {
        _sending = false;
        if (data['success'] == true) {
          _done = true;
        } else {
          _errorText = ((data['message'] ?? '').toString() == 'Too Many Attempts.')
              ? '回数が多すぎます。1分ほど待ってから、もう一度お試しください。'
              : '受け付けられませんでした。もう一度お試しください。';
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _sending = false;
        _errorText = '通信に失敗しました。通信環境を確認してください。';
      });
    }
  }

  /// 受付の画面を組み立てる（送る前は入力欄、送った後は受け付けた案内）。
  @override
  Widget build(BuildContext context) {
    return _smallDialogFrame(
      title: _done ? '受け付けました' : 'パスワードをお忘れの方',
      children: <Widget>[
        if (_done) ...<Widget>[
          const Text(
            'メールアドレスの方：届いたメールのリンクから、新しいパスワードを決めてください（リンクの有効期限は24時間です）。\n\n'
            '会員番号の方：管理者がご本人を確認してから、パスワードを「0000」に戻します。戻ったら、会員番号と「0000」でログインして、新しいパスワードを決めてください。',
            style: TextStyle(fontSize: 12, color: Colors.white70),
          ),
          const SizedBox(height: 12),
          const Text(_notice, style: TextStyle(fontSize: 12, color: Colors.yellowAccent)),
        ] else ...<Widget>[
          const Text('会員番号またはメールアドレスを入れて、「送信」を押してください。', style: TextStyle(fontSize: 12, color: Colors.white70)),
          const SizedBox(height: 8),
          const Text(_notice, style: TextStyle(fontSize: 12, color: Colors.yellowAccent)),
          const SizedBox(height: 16),
          TextField(
            controller: _identifierController,
            onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: const InputDecoration(
              isDense: true,
              hintText: '会員番号またはメールアドレス',
              filled: true,
              border: OutlineInputBorder(),
            ),
            style: const TextStyle(fontSize: 13, color: Colors.white),
          ),
          if (_errorText != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(_errorText!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
          ],
          const SizedBox(height: 16),
          // 「やめる」「閉じる」は置かない（画面の外を押せば閉じるため。12/1 豊田さん）
          Align(
            alignment: Alignment.centerRight,
            child: _sending
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withOpacity(0.3)),
                    child: const Text('送信'),
                  ),
          ),
        ],
      ],
    );
  }
}

/// @ANCHOR-20261201-SMALL-DIALOG  小さいダイアログの中身の共通の枠（見出し・線・スクロール）。OddsFinderDialog の中に置く。
Widget _smallDialogFrame({required String title, required List<Widget> children}) {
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
              Text(title, style: const TextStyle(fontSize: 12)),
              Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
              // Expanded(
              //   child: SingleChildScrollView(
              //     child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
              //   ),
              // ),   // 旧（20261203 まで）
              // 20261203 後ろのロゴや入力欄が透けて読みにくいので、見出しと太線の下を半透明の黒で囲む（利用者リストと同じ。豊田さん）
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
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
