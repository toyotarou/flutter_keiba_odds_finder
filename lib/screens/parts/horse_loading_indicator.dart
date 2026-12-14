// =============================================================================
// ファイル名   : horse_loading_indicator.dart
// 概要         : 読み込み中に表示する、馬が走るアニメーション（ぐるぐるの代わり）。
//                assets/horse_run/ の15コマ（マイブリッジの連続写真を白いシルエットにしたもの）を
//                順番に切り替えて走らせる。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-12-10
// 最終更新日   : 2026-12-14
// =============================================================================

import 'package:flutter/material.dart';

/// 読み込み中に表示する、馬が走るアニメーション。
class HorseLoadingIndicator extends StatefulWidget {
  const HorseLoadingIndicator({
    super.key,
    this.width = 160,
    this.color = Colors.white,
    this.strideDuration = const Duration(milliseconds: 1000),
    // this.opacity = 0.2,   // 旧（〜12/12）：暗い背景の上で薄すぎて見えない（豊田さん 12/12）
    this.opacity = 0.7,   // @ANCHOR-20261212-HORSE-LOADING-OPACITY
  });

  /// @ANCHOR-20261214-HORSE-LOADING-MINIMUM  読み込みがすぐ終わっても、馬を見せておく最低の時間（豊田さん 12/14 A：最低1秒）
  static const Duration minimumDisplay = Duration(milliseconds: 1000);

  /// 馬の横幅。高さは画像の縦横比から決まる。
  final double width;

  /// 馬の色。
  final Color color;

  /// 15コマを1周する時間（短いほど速く走る）。
  final Duration strideDuration;

  /// 馬の不透明度（1.0＝くっきり、0.0＝見えない）。
  final double opacity;

  @override
  State<HorseLoadingIndicator> createState() => _HorseLoadingIndicatorState();
}

class _HorseLoadingIndicatorState extends State<HorseLoadingIndicator> with SingleTickerProviderStateMixin {
  /// コマの数。
  static const int _frameCount = 15;

  /// 画像の縦横比（846×495）。
  static const double _imageAspectRatio = 846 / 495;

  /// 15コマの画像の場所。
  static final List<String> _framePathList = List<String>.generate(
    _frameCount,
    (int index) => 'assets/horse_run/horse_run_${index.toString().padLeft(2, '0')}.png',
  );

  late final AnimationController _controller;

  /// 画像を先読みしたか。
  bool _isPrecached = false;

  /// 1周の時間でアニメーションをくり返し始める。
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.strideDuration)..repeat();
  }

  /// 最初の1周でコマが抜けて見えないように、15コマを先に読み込んでおく。
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isPrecached) {
      _isPrecached = true;
      for (final String path in _framePathList) {
        precacheImage(AssetImage(path), context);
      }
    }
  }

  /// 1周の時間が変わったら、新しい速さでくり返し直す。
  @override
  void didUpdateWidget(covariant HorseLoadingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.strideDuration != widget.strideDuration) {
      _controller.duration = widget.strideDuration;
      _controller.repeat();
    }
  }

  /// アニメーションを止めて破棄する。
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 今の時間に合うコマを表示する。
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.width / _imageAspectRatio,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final int frameIndex = (_controller.value * _frameCount).floor() % _frameCount;
          return Image.asset(
            _framePathList[frameIndex],
            color: widget.color.withValues(alpha: widget.opacity.clamp(0.0, 1.0)),
            colorBlendMode: BlendMode.srcIn,
            gaplessPlayback: true,
            fit: BoxFit.contain,
          );
        },
      ),
    );
  }
}
