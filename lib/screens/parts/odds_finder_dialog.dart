// =============================================================================
// ファイル名   : odds_finder_dialog.dart
// 概要         : アプリ共通の見た目でダイアログを表示する関数。
//                表示中はレース選択オーバーレイを隠すこともできる。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-05-31
// 最終更新日   : 2026-11-17
// =============================================================================

import 'package:flutter/material.dart';

import 'odds_finder_overlay.dart';

// hideRaceOverlay: true で開いているダイアログの数。1以上の間、レース選択オーバーレイを隠す。
// ダイアログが重なって開いても、全部閉じるまでは戻さないように数えている。
int _raceOverlayHideCount = 0;

/// @ANCHOR-20261203-RACE-OVERLAY-RESET  レース選択オーバーレイの「隠す」の印を、全部「隠していない」に戻す。
///   ホーム画面を作り直したとき（ログインし直したとき）に呼ぶ。
///   ログアウトはドロアを開いたまま行うので、「ドロアが開いている＝隠す」の印が残ったままになり、
///   次にログインしたときにレース選択オーバーレイが出なかった（12/3 豊田さんの実機・よっしーさんの報告と同じ現象）。
void resetRaceOverlayHidden() {
  _raceOverlayHideCount = 0;
  raceOverlayDrawerOpen = false;
  raceOverlayHiddenNotifier.value = false;
}

/// アプリ共通の見た目（半透明の背景・角丸）でダイアログを表示する。
/// [hideRaceOverlay] が true の間は、レース選択オーバーレイを隠す（閉じたら戻す）。
// ignore: non_constant_identifier_names
Future<void> OddsFinderDialog({
  required BuildContext context,
  required Widget widget,
  double paddingTop = 0,
  double paddingRight = 0,
  double paddingBottom = 0,
  double paddingLeft = 0,
  bool clearBarrierColor = false,
  bool hideRaceOverlay = false,
}) {
  // 表示中はレース選択オーバーレイ（home_screen）を隠す
  if (hideRaceOverlay) {
    _raceOverlayHideCount++;
    raceOverlayHiddenNotifier.value = true;
  }

  // ignore: inference_failure_on_function_invocation
  return showDialog(
    context: context,
    barrierColor: clearBarrierColor ? Colors.transparent : Colors.blueGrey.withOpacity(0.3),
    // builder: (_) {
    //   return Container(
    //     padding: EdgeInsets.only(top: paddingTop, right: paddingRight, bottom: paddingBottom, left: paddingLeft),   // 旧（〜12/3）
    builder: (BuildContext dialogContext) {
      // @ANCHOR-20261203-DIALOG-KEYBOARD  キーボードが出ている間は、上下の余白（ダイアログを縮める分）を外す。
      //   余白のままだと、キーボードの分と合わせて中身の高さが足りず、はみ出していた（パスワードの変更・12/3 豊田さんの実機）
      final bool keyboardOpen = MediaQuery.viewInsetsOf(dialogContext).bottom > 0;
      return Container(
        padding: EdgeInsets.only(
          top: keyboardOpen ? 0 : paddingTop,
          right: paddingRight,
          bottom: keyboardOpen ? 0 : paddingBottom,
          left: paddingLeft,
        ),
        child: Dialog(
          backgroundColor: Colors.blueGrey.withOpacity(0.3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
          insetPadding: const EdgeInsets.all(30),
          child: widget,
        ),
      );
    },
    // ignore: always_specify_types
  ).then((value) {
    // 閉じたらレース選択オーバーレイを戻す（他にも隠す指定のダイアログが開いていれば戻さない）
    if (hideRaceOverlay) {
      // _raceOverlayHideCount--;   // 旧（20261203 まで）
      // 20261203 途中で resetRaceOverlayHidden が呼ばれていても、0より小さくしない
      _raceOverlayHideCount = (_raceOverlayHideCount > 0) ? _raceOverlayHideCount - 1 : 0;
      // ドロアが開いている間は戻さない
      raceOverlayHiddenNotifier.value = _raceOverlayHideCount > 0 || raceOverlayDrawerOpen;
    }
  });
}
