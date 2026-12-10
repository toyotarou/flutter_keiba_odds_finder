// =============================================================================
// ファイル名   : widget_display_overlay.dart
// 概要         : タップした位置（またはボタンの上）に、指定したウィジェットを短時間だけ表示する関数。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-29
// 最終更新日   : 2026-12-08
// =============================================================================

import 'package:flutter/material.dart';

/// [tapPosition]（タップした位置）の横、または [buttonKey] のボタンの上に、[child] を表示する。
/// [displayDuration] のあいだ表示し、フェードで消す。
/// @ANCHOR-20261208-OVERLAY-TAP-TO-CLOSE  [closeOnTap] が true のときは時間では消さず、画面のどこかをもう一度タップしたら消す。
///   消えたときに [onClosed] を呼ぶ。どちらも省略すると今までと同じ動き（時間で消える）なので、ほかの画面は変わらない
void widgetDisplayOverlay({
  required BuildContext context,
  GlobalKey? buttonKey,
  Offset? tapPosition,
  required Widget child,
  Duration displayDuration = const Duration(seconds: 1),
  Duration fadeDuration = const Duration(milliseconds: 300),
  bool closeOnTap = false,
  VoidCallback? onClosed,
}) {
  final double top;
  final double? left;
  final double? right;

  if (tapPosition != null) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isRightSide = tapPosition.dx > screenWidth / 2;
    top = tapPosition.dy - 10;
    left = isRightSide ? null : tapPosition.dx + 10;
    right = isRightSide ? screenWidth - tapPosition.dx + 10 : null;
  } else if (buttonKey != null) {
    final RenderBox? renderBox = buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      return;
    }
    final Offset buttonOffset = renderBox.localToGlobal(Offset.zero);
    final Size buttonSize = renderBox.size;
    top = buttonOffset.dy - buttonSize.height - 10;
    left = null;
    right = 0;
  } else {
    return;
  }

  final AnimationController animationController = AnimationController(
    vsync: Navigator.of(context),
    duration: fadeDuration,
  );
  final CurvedAnimation curvedAnimation = CurvedAnimation(parent: animationController, curve: Curves.easeInOut);

  late OverlayEntry overlayEntry;
  bool isClosing = false;

  /// フェードで消して、後片付けをする（2回呼ばれても1回だけ動く）
  Future<void> close() async {
    if (isClosing) {
      return;
    }
    isClosing = true;
    await animationController.reverse();
    overlayEntry.remove();
    animationController.dispose();
    onClosed?.call();
  }

  // overlayEntry = OverlayEntry(
  //   builder: (_) => Positioned(
  //     left: left,
  //     right: right,
  //     top: top,
  //     child: Material(
  //       color: Colors.transparent,
  //       child: FadeTransition(opacity: curvedAnimation, child: child),
  //     ),
  //   ),
  // );   // 旧（〜12/8）
  overlayEntry = OverlayEntry(
    builder: (_) {
      final Widget positioned = Positioned(
        left: left,
        right: right,
        top: top,
        child: Material(
          color: Colors.transparent,
          child: FadeTransition(opacity: curvedAnimation, child: child),
        ),
      );
      if (!closeOnTap) {
        return positioned;
      }
      // 画面全体を透明な受け皿で覆い、どこをタップしても閉じる（下の画面にはタップを通さない）
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: close,
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            left: left,
            right: right,
            top: top,
            child: GestureDetector(
              onTap: close,
              child: Material(
                color: Colors.transparent,
                child: FadeTransition(opacity: curvedAnimation, child: child),
              ),
            ),
          ),
        ],
      );
    },
  );

  Overlay.of(context).insert(overlayEntry);
  animationController.forward();

  // // ignore: always_specify_types
  // Future.delayed(displayDuration, () async {
  //   await animationController.reverse();
  //   overlayEntry.remove();
  //   animationController.dispose();
  // });   // 旧（〜12/8）
  if (!closeOnTap) {
    // ignore: always_specify_types
    Future.delayed(displayDuration, close);
  }
}
