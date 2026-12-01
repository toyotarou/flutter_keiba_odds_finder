// =============================================================================
// ファイル名   : signup_screen.dart
// 概要         : 新規登録画面。ユーザーID・メールアドレス・パスワードを登録し、確認メールを送る。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-18
// 最終更新日   : 2026-11-17
// =============================================================================

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/http/client.dart';
import '../data/http/path.dart';
import '../extensions/extensions.dart';
import 'parts/error_confirm_dialog.dart';
import 'parts/odds_finder_dialog.dart';

/// 新規登録画面。
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

/// 新規登録画面の状態。
class _SignupScreenState extends ConsumerState<SignupScreen> {
  final TextEditingController _userIdController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final List<FocusNode> _focusNodes = List<FocusNode>.generate(3, (_) => FocusNode());
  bool _passwordObscure = true;
  bool _isLoading = false;

  /// 入力欄の制御とフォーカスを破棄する。
  @override
  void dispose() {
    _userIdController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    for (final FocusNode node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// 新規登録画面を組み立てる。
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
                  children: <Widget>[
                    SizedBox(height: context.screenSize.height * 0.38),
                    _buildInputCard(),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        TextButton(
                          onPressed: _isLoading ? null : () => Navigator.pop(context),
                          child: const Text('LOGIN', style: TextStyle(color: Colors.white70)),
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

  /// ユーザーID・メールアドレス・パスワードの入力欄と、登録ボタンを表示する。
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
                    hintText: 'ユーザーID',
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
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    hintText: 'メールアドレス',
                    filled: true,
                    border: OutlineInputBorder(),
                    focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white54)),
                  ),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  onTapOutside: (PointerDownEvent event) => FocusManager.instance.primaryFocus?.unfocus(),
                  focusNode: _focusNodes[1],
                  onTap: () => context.showKeyboard(_focusNodes[1]),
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
                  focusNode: _focusNodes[2],
                  onTap: () => context.showKeyboard(_focusNodes[2]),
                ),
                const SizedBox(height: 20),
                if (_isLoading)
                  const CircularProgressIndicator(color: Colors.greenAccent)
                else
                  ElevatedButton(
                    onPressed: _signup,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.greenAccent.withOpacity(0.3)),
                    child: const Text('SIGN UP'),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 入力内容を確認して新規登録する。成功したら確認メールの案内を出し、ログイン画面へ戻る。
  Future<void> _signup() async {
    final String userId = _userIdController.text.trim();
    final String email = _emailController.text.trim();
    final String password = _passwordController.text.trim();

    if (userId.isEmpty || email.isEmpty || password.isEmpty) {
      errorConfirmDialog(context: context, title: 'エラー', content: 'すべての項目を入力してください。');
      return;
    }

    if (!email.contains('@')) {
      errorConfirmDialog(context: context, title: 'エラー', content: '正しいメールアドレスを入力してください。');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final HttpClient client = ref.read(httpClientProvider);
      final Map<String, dynamic> data =
          (await client.post(
                path: APIPath.signup,
                body: <String, String>{'user_id': userId, 'email': email, 'password': password},
              ))
              as Map<String, dynamic>;

      if (data['success'] == true) {
        if (mounted) {
          // 20261201 小さいダイアログもアプリ共通の OddsFinderDialog で出す（上下の余白で大きさを縮める。豊田さん）
          //   「OK」ボタンは置かない（画面の外を押せば閉じるため。12/1 豊田さん「統一してくれ」）。閉じたらログイン画面へ戻る。
          await OddsFinderDialog(
            context: context,
            paddingTop: context.screenSize.height * 0.3,
            paddingBottom: context.screenSize.height * 0.3,
            widget: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: DefaultTextStyle(
                  style: const TextStyle(color: Colors.white),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text('確認メールを送信しました', style: TextStyle(fontSize: 12)),
                        Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 5),
                        const Expanded(
                          child: SingleChildScrollView(
                            child: Text(
                              'メール内のリンクをクリックして認証を完了してから、ログインしてください。',
                              style: TextStyle(fontSize: 12, color: Colors.white70),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          if (mounted) {
            Navigator.pop(context);
          }
        }
      } else {
        if (!mounted) {
          return;
        }
        final String msg = (data['message'] as String?) ?? '';
        if (msg.contains('email') || msg.contains('メールアドレス')) {
          errorConfirmDialog(context: context, title: 'エラー', content: 'すでに登録済みのメールアドレスです。');
        } else {
          errorConfirmDialog(context: context, title: 'エラー', content: '登録できませんでした。すでに使われているユーザーIDかもしれません。');
        }
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      errorConfirmDialog(context: context, title: 'エラー', content: '登録に失敗しました。通信環境を確認してください。');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
