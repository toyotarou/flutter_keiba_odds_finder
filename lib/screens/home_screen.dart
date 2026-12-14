// =============================================================================
// ファイル名   : home_screen.dart
// 概要         : ホーム画面。開催日・競馬場・レースを選び、選んだレースの内容（RaceContentPage）を表示する。
//                左のメニューから各画面を開く。WebSocket でオッズ更新を受け取り、該当レースだけ取り直す。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-05-30
// 最終更新日   : 2026-12-01
// =============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/app_param/app_param.dart';
import '../controllers/controllers_mixin.dart';
import '../data/http/client.dart';
import '../data/http/path.dart';
import '../extensions/extensions.dart';
import '../models/ai_analysis_model.dart';
import '../models/developer_news_model.dart';
import '../models/horse_model.dart';
import '../models/login_user_model.dart';
import '../models/odds_model.dart';
import '../models/popularity_rank_odds_median_model.dart';
import '../models/push_notifier_user_model.dart';
import '../models/race_introspection_model.dart';
import '../models/race_model.dart';
import '../models/race_result_model.dart';
import '../models/schedule_model.dart';
import '../models/score_model.dart';
import '../models/summary_model.dart';
import '../services/odds_websocket_service.dart';
import '../utility/functions.dart';

// import 'components/admin_menu_alert.dart';   // 20261201 管理者メニューのダイアログをやめて、中身をドロアへ移した
// import 'components/ai_analysis_get_status_alert.dart';

import 'components/data_count_display_alert.dart';
import 'components/developer_news_minutes_display_alert.dart';
import 'components/horse_odds_ranking_display_alert.dart';
import 'components/login_user_list_display_alert.dart';
import 'components/medium_selection_list_alert.dart';
import 'components/member_number_alert.dart';
import 'components/past_race_odds_transition_alert.dart';
import 'components/push_notifier_user_list_display_alert.dart';
import 'components/specified_commercial_transactions_alert.dart';
import 'components/terms_alert.dart';
import 'components/weekend_race_calendar_alert.dart';
import 'page/race_content_page.dart';
import 'parts/error_confirm_dialog.dart';
import 'parts/odds_finder_dialog.dart';
import 'parts/odds_finder_overlay.dart';

/// レースタブ1つぶんの情報（レース番号など）。
class RaceTabInfo {
  RaceTabInfo(this.raceNumber, this.widget);

  int raceNumber;
  Widget widget;
}

/// ホーム画面。
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    required this.scheduleDateBashoMap,
    required this.raceMap,
    required this.horseMap,
    required this.oddsMap,
    required this.oddsGetTiming,

    required this.oddsDropRateHonmei,
    required this.oddsDropRateChuana,
    required this.oddsDropRateDaiana,

    required this.baganrikiBrain,

    required this.isRankingDialogOpen,
    required this.summaryMap,
    required this.summaryDateBashoMap,
    required this.raceResultMap,
    required this.loginUserMap,
    required this.loggedInUserId,
    required this.onLogout,
    required this.pushNotifierUserList,
    required this.popularityRankOddsMedianMap,
    required this.horseScoreMap,
    required this.jockeyScoreMap,
    required this.raceIntrospectionMap,
    required this.developerNewsKindMap,
    required this.developerNewsTimeMap,
    required this.aiAnalysisMap,
    required this.aiAnalysisMap2,
  });

  final Map<String, List<ScheduleModel>> scheduleDateBashoMap;
  final Map<String, List<RaceModel>> raceMap;
  final Map<String, List<HorseModel>> horseMap;
  final Map<String, List<OddsModel>> oddsMap;

  final String oddsGetTiming;

  final String oddsDropRateHonmei;
  final String oddsDropRateChuana;
  final String oddsDropRateDaiana;

  final String baganrikiBrain;

  final bool isRankingDialogOpen;
  final Map<String, List<SummaryModel>> summaryMap;
  final Map<String, List<String>> summaryDateBashoMap;
  final Map<String, List<RaceResultModel>> raceResultMap;
  final Map<String, LoginUserModel> loginUserMap;
  final List<PushNotifierUserModel> pushNotifierUserList;
  final Map<String, List<PopularityRankOddsMedianModel>> popularityRankOddsMedianMap;

  final Map<String, ScoreModel> horseScoreMap;
  final Map<String, ScoreModel> jockeyScoreMap;

  final Map<String, RaceIntrospectionModel> raceIntrospectionMap;

  final Map<String, List<DeveloperNewsModel>> developerNewsKindMap;
  final Map<String, List<DeveloperNewsModel>> developerNewsTimeMap;

  final Map<String, List<AiAnalysisModel>> aiAnalysisMap;
  final Map<String, List<AiAnalysisModel>> aiAnalysisMap2;

  final String loggedInUserId;
  final VoidCallback onLogout;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

/// ホーム画面の状態。
class _HomeScreenState extends ConsumerState<HomeScreen> with ControllersMixin<HomeScreen>, TickerProviderStateMixin {
  final List<RaceTabInfo> _raceTabs = <RaceTabInfo>[];
  TabController? _raceTabController;
  TabController? _raceTabControllerPendingDispose;
  String _raceTabMapKey = '';

  // 今の会場キーで、レース一覧がすでに届いていたか。
  // push通知から開いたときは、会場キーが先に決まり、レース一覧はあとから届く。
  // そのとき「会場キーが変わった」とは判定されないため、これを見てレース選択オーバーレイを出す。
  bool _raceTabsArrivedForKey = false;

  // レース一覧オーバーレイ
  final List<OverlayEntry> _firstEntries = <OverlayEntry>[];
  final List<OverlayEntry> _secondEntries = <OverlayEntry>[];
  Offset? _raceOverlayPosition;

  // 払戻金ダイアログ表示中に隠した場合、閉じたあとに戻すかどうか（隠す前に表示されていたときだけ true）
  bool _restoreRaceOverlay = false;

  // レース一覧オーバーレイのスクロール位置。
  // アラート表示中はオーバーレイを外して作り直すため、作り直したときにこの位置から表示する。
  ScrollController? _raceOverlayScrollController;
  double _raceOverlayScrollOffset = 0;

  // WebSocket
  final OddsWebSocketService _wsService = OddsWebSocketService();
  Timer? _wsDebounceTimer;

  // レース単位のデバウンス（同じレースの通知が短時間に重なったら1回だけ再取得する）
  final Map<String, Timer> _wsRaceDebounceTimers = <String, Timer>{};

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // ホーム画面左上の「通知」スイッチ（push 受信/非受信）
  // null = 取得前／取得失敗、count = このユーザーの登録端末数（0 なら通知が許可されていない）
  bool? _pushIsReceive;
  int _pushSubscriptionCount = 0;

  // @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE  左メニューの赤い印（件数）の問い合わせ（12/5）
  //   旧：FutureBuilder の future をその場で作っていたので、メニューを開いていなくても、
  //       ホーム画面が描き直されるたびに2つの問い合わせが飛んでいた（12/5 13:58〜13:59 に各250回。サーバの受け口が埋まった）。
  //   今：件数の Future をここに持ち、「メニューを開いたとき」と「ダイアログを閉じたとき」だけ読み直す。
  Future<int>? _pendingCourseCountFuture;
  Future<int>? _passwordResetCountFuture;
  bool _pushChanging = false;

  String get _mapKey => '${appParamState.selectedScheduleDate}_${appParamState.selectedScheduleKaisuuBashoDay}';

  /// 各データの取得、「通知」スイッチの初期値の取得、WebSocket の接続を始める。
  @override
  void initState() {
    super.initState();

    // @ANCHOR-20261203-RACE-OVERLAY-RESET  前のログインのときの「隠す」の印が残っていると、レース選択オーバーレイが出ないので、最初に戻す（豊田さん 12/3）
    resetRaceOverlayHidden();

    raceOverlayHiddenNotifier.addListener(_onRaceOverlayHiddenChanged);

    scheduleNotifier.getAllScheduleData();
    raceNotifier.getAllRaceData();
    horseNotifier.getAllHorseData();
    oddsNotifier.getAllOddsData();
    laravelConfigNotifier.getAllLaravelConfigData();
    oddsGetTimingNotifier.getAllOddsGetTimingData();

    // summary（全期間・1万件超）は起動時に取得しない。
    // 使用するのは PastRaceOddsTransitionAlert のみで、同画面を開いたときに未取得なら取得している。
    raceResultNotifier.getAllRaceResultData();
    // loginUserNotifier.getAllLoginUserData();
    // pushNotifierUserNotifier.getAllPushNotifierUserData();   // 旧（〜20261214：全員が、利用者とプッシュ通知の一覧を丸ごと読んでいた）
    // @ANCHOR-20261214-OWN-USER-ONLY  開いたときは自分の分だけ読む。一覧は、管理メニューで開くときに管理者のパスワード付きで読む
    loginUserNotifier.getAllLoginUserData(userId: widget.loggedInUserId);
    popularityRankOddsMedianNotifier.getAllPopularityRankOddsMedianData();
    horseBestWeightNotifier.getAllHorseBestWeightData();

    jockeyScoreNotifier.getAllJockeyScoreData();

    // 振り返り（全期間の長文）は起動時に取得しない。
    // 使用する各ダイアログ（AI分析表示・振り返り表示・過去レース）を開いたときに未取得なら取得する。

    developerNewsNotifier.getAllDeveloperNewsData();

    // 「通知」スイッチの初期値を取得する
    unawaited(_loadPushReceive(retry: 1));

    // AI分析の全件（1st / 2nd）は管理者用「AI取得ステータス」でしか使わないため起動時に取得しない。
    // 同ダイアログを開いたときに取得する。

    // WebSocket接続を開始し、オッズ更新イベントを受信したら再フェッチする
    _wsService.onOddsUpdated = (Map<String, dynamic>? data) {
      if (!mounted) {
        return;
      }

      // 通知に含まれるレース情報を使い、そのレースのオッズだけを再取得する
      final String date = (data?['date'] ?? '').toString();
      final String kaisuu = (data?['kaisuu'] ?? '').toString();
      final String basho = (data?['basho'] ?? '').toString();
      final String day = (data?['day'] ?? '').toString();
      final int race = int.tryParse((data?['race'] ?? '').toString()) ?? 0;

      if (date.isNotEmpty && kaisuu.isNotEmpty && basho.isNotEmpty && day.isNotEmpty && race > 0) {
        final String raceKey = '${date}_${kaisuu}_${basho}_${day}_$race';
        _wsRaceDebounceTimers[raceKey]?.cancel();
        _wsRaceDebounceTimers[raceKey] = Timer(const Duration(milliseconds: 500), () {
          _wsRaceDebounceTimers.remove(raceKey);
          if (mounted) {
            oddsNotifier.refreshRaceOdds(date: date, kaisuu: kaisuu, basho: basho, day: day, race: race);
          }
        });
        return;
      }

      // レース情報が読み取れない通知は従来どおり全件再取得
      _wsDebounceTimer?.cancel();
      // 500ms以内に複数イベントが届いた場合まとめて1回だけ再フェッチする
      _wsDebounceTimer = Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          oddsNotifier.getAllOddsData();
        }
      });
    };
    _wsService.connect();

    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAppParam());
    if (widget.isRankingDialogOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }

        appParamNotifier.setIsShowUpperBox2(flag: true);

        // 表示中はレース選択オーバーレイを隠し、閉じたら出す（レースの「list」ボタンから開いたときと同じ）
        OddsFinderDialog(context: context, widget: const HorseOddsRankingDisplayAlert(), hideRaceOverlay: true).then((
          _,
        ) async {
          final SharedPreferences prefs = await SharedPreferences.getInstance();
          await prefs.setBool('isRankingDialogOpen', false);
        });
      });
    }
  }

  /// 親から渡されたデータが変わったら、共有の状態（AppParam）に反映し直す。
  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 以前は一部の項目（schedule / race / horse / odds / timing / median）の変化時だけ同期していたため、
    // loginUser・騎手/馬スコア・開発者ニュース・push通知ユーザーなどが後から届くと appParam に反映されなかった。
    // 各 setter が「値（インスタンス）が同じなら何もしない」ようになったので、毎回すべて同期しても余計な再描画は起きない。
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAppParam());
  }

  /// 監視・タイマー・WebSocket・オーバーレイ・タブの制御を片付ける。
  @override
  void dispose() {
    raceOverlayHiddenNotifier.removeListener(_onRaceOverlayHiddenChanged);
    _wsDebounceTimer?.cancel();
    for (final Timer t in _wsRaceDebounceTimers.values) {
      t.cancel();
    }
    _wsRaceDebounceTimers.clear();
    _wsService.dispose();
    for (final OverlayEntry e in _firstEntries) {
      try {
        e.remove();
      } on Object catch (_) {}
    }
    _firstEntries.clear();
    _raceOverlayScrollController?.dispose();
    try {
      _raceTabController?.removeListener(_onRaceTabChanged);
      _raceTabController?.dispose();
      _raceTabControllerPendingDispose?.removeListener(_onRaceTabChanged);
      _raceTabControllerPendingDispose?.dispose();
    } catch (e) {
      debugPrint('dispose error: $e');
    }
    super.dispose();
  }

  /// ログアウトしてよいかを確認するダイアログを表示する。
  void _confirmLogout() {
    errorConfirmDialog(
      context: context,
      title: '確認',
      content: 'ログアウトします。よろしいですか？',
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('いいえ', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            final SharedPreferences prefs = await SharedPreferences.getInstance();
            await prefs.setString('loggedInUserId', '');
            widget.onLogout();
          },
          child: const Text('はい', style: TextStyle(color: Colors.greenAccent, fontSize: 12)),
        ),
      ],
    );
  }

  /// 親から渡された取得済みデータを、共有の状態（AppParam）に反映する。
  void _syncAppParam() {
    if (!mounted) {
      return;
    }
    appParamNotifier.setKeepScheduleDateBashoMap(map: widget.scheduleDateBashoMap);
    appParamNotifier.setKeepRaceMap(map: widget.raceMap);
    appParamNotifier.setKeepHorseMap(map: widget.horseMap);
    appParamNotifier.setKeepOddsMap(map: widget.oddsMap);
    appParamNotifier.setConfigOddsGetTiming(oddsGetTiming: widget.oddsGetTiming);

    appParamNotifier.setConfigOddsDropRate(
      oddsDropRateHonmei: widget.oddsDropRateHonmei,
      oddsDropRateChuana: widget.oddsDropRateChuana,
      oddsDropRateDaiana: widget.oddsDropRateDaiana,
    );

    appParamNotifier.setConfigBaganrikiBrain(str: widget.baganrikiBrain);

    appParamNotifier.setKeepSummaryMap(map: widget.summaryMap);
    appParamNotifier.setKeepSummaryDateBashoMap(map: widget.summaryDateBashoMap);
    appParamNotifier.setKeepLoginUserMap(map: widget.loginUserMap);
    appParamNotifier.setKeepPushNotifierUserList(list: widget.pushNotifierUserList);
    appParamNotifier.setKeepPopularityRankOddsMedianMap(map: widget.popularityRankOddsMedianMap);

    appParamNotifier.setKeepHorseScoreMap(map: widget.horseScoreMap);
    appParamNotifier.setKeepJockeyScoreMap(map: widget.jockeyScoreMap);

    appParamNotifier.setKeepRaceIntrospectionMap(map: widget.raceIntrospectionMap);

    appParamNotifier.setKeepDeveloperNews(map: widget.developerNewsKindMap, map2: widget.developerNewsTimeMap);

    appParamNotifier.setKeepAiAnalysisMap(map: widget.aiAnalysisMap);
    appParamNotifier.setKeepAiAnalysisMap2(map: widget.aiAnalysisMap2);
  }

  /// 選択中の開催のレース一覧から、レースタブの情報を作る。
  void _makeRaceTab() {
    _raceTabs.clear();
    try {
      final List<RaceModel>? races = widget.raceMap[_mapKey];
      if (races == null || races.isEmpty) {
        return;
      }
      for (final RaceModel race in races) {
        _raceTabs.add(
          RaceTabInfo(
            race.race,
            RaceContentPage(
              key: ValueKey<String>('race_${_mapKey}_${race.race}'),
              raceNumber: race.race,
              mapKey: _mapKey,
              raceMap: widget.raceMap,
              oddsMap: widget.oddsMap,
              horseMap: widget.horseMap,
              oddsGetTiming: widget.oddsGetTiming,
              oddsDropRateHonmei: widget.oddsDropRateHonmei,
              oddsDropRateChuana: widget.oddsDropRateChuana,
              oddsDropRateDaiana: widget.oddsDropRateDaiana,
              raceResultMap: widget.raceResultMap,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('_makeRaceTab error: $e');
    }
  }

  /// レースタブが切り替わったら、選択中のレース番号を更新する。
  void _onRaceTabChanged() {
    try {
      final TabController? c = _raceTabController;
      if (c != null && !c.indexIsChanging) {
        final int index = c.index;
        if (_raceTabs.isNotEmpty && index >= 0 && index < _raceTabs.length) {
          appParamNotifier.setSelectedRaceNumber(num: _raceTabs[index].raceNumber);
        }
      }
    } catch (e) {
      debugPrint('_onRaceTabChanged error: $e');
    }
  }

  /// 開催やレース数が変わったときだけ、レースタブの制御を作り直す。
  void _updateRaceTabController() {
    final String currentMapKey = _mapKey;

    // 同じ会場キーのまま、レース一覧があとから届いた（push通知から開いた直後など）
    final bool racesArrivedLater = currentMapKey == _raceTabMapKey && !_raceTabsArrivedForKey && _raceTabs.isNotEmpty;

    final bool needsNewController =
        _raceTabController == null ||
        currentMapKey != _raceTabMapKey ||
        _raceTabController!.length != _raceTabs.length ||
        racesArrivedLater;

    if (needsNewController) {
      // 会場変更またはレース数変化: 正しい initialIndex で新しいコントローラーを作成
      _raceTabControllerPendingDispose = _raceTabController;

      final int selected = appParamState.selectedRaceNumber;
      int initialIdx = 0;
      if (selected > 0 && _raceTabs.isNotEmpty) {
        final int idx = _raceTabs.indexWhere((RaceTabInfo t) => t.raceNumber == selected);
        if (idx >= 0) {
          initialIdx = idx;
        }
      }

      _raceTabController = TabController(
        length: _raceTabs.isEmpty ? 1 : _raceTabs.length,
        vsync: this,
        initialIndex: initialIdx,
      );
      _raceTabController!.addListener(_onRaceTabChanged);

      // 会場が選ばれた（会場キーが変わった）時、または同じ会場でレース一覧があとから届いた時に
      // レース一覧オーバーレイを表示する
      if (currentMapKey != _raceTabMapKey || racesArrivedLater) {
        final bool hasRaces = _raceTabs.isNotEmpty;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          if (hasRaces) {
            // 会場が変わったときは従来どおり先頭から表示する
            _raceOverlayScrollOffset = 0;
            // 隠す指定のダイアログ（push通知から開いた人気順位の推移など）の表示中は、
            // ここでは出さず、閉じたときに _onRaceOverlayHiddenChanged で出す
            if (raceOverlayHiddenNotifier.value) {
              _restoreRaceOverlay = true;
              return;
            }
            _showRaceListOverlay();
          } else {
            for (final OverlayEntry e in _firstEntries) {
              try {
                e.remove();
              } on Object catch (_) {}
            }
            setState(_firstEntries.clear);
          }
        });
      }

      _raceTabMapKey = currentMapKey;
      _raceTabsArrivedForKey = _raceTabs.isNotEmpty;

      // 旧コントローラーを次フレーム後に破棄（現フレームはまだ旧コントローラーを使用中）
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _raceTabControllerPendingDispose?.removeListener(_onRaceTabChanged);
        _raceTabControllerPendingDispose?.dispose();
        _raceTabControllerPendingDispose = null;
      });
    }
  }

  /// 画面の背景（画像と半透明の重ね）を表示する。
  List<Widget> _buildBackgroundLayers() {
    return <Widget>[
      Positioned(
        top: 40,
        left: 20,
        child: Opacity(opacity: 0.6, child: SizedBox(width: 130, child: Image.asset('assets/images/gold_title.png'))),
      ),

      Positioned(
        top: 70,
        left: 0,
        right: 0,
        child: Center(
          child: Transform.scale(
            scaleX: 1.0,
            scaleY: 4.0,
            child: Text(
              'ODDS FINDER',
              style: TextStyle(fontSize: 14, color: const Color(0xFFFFD700).withValues(alpha: 0.5)),
            ),
          ),
        ),
      ),

      Opacity(
        opacity: 0.3,
        child: SizedBox(
          width: context.screenSize.width,
          height: context.screenSize.height,
          child: Center(
            child: Transform.scale(
              scale: 1.5,
              child: Image.asset('assets/images/bg3.png', width: context.screenSize.width),
            ),
          ),
        ),
      ),

      Positioned(
        bottom: 0,
        right: 0,
        child: Opacity(opacity: 0.4, child: Image.asset('assets/images/bg.png', width: 220)),
      ),
    ];
  }

  /// 「通知」スイッチの状態をサーバーから取得する
  /// 起動直後は push の登録（main.dart の FcmService.registerToken）が終わっていないことがあるため、
  /// 登録端末数が 0 のときは少し待ってもう一度だけ取り直す。
  Future<void> _loadPushReceive({int retry = 0}) async {
    if (widget.loggedInUserId.isEmpty) {
      return;
    }

    final ({bool isReceive, int count})? result = await pushNotifierUserNotifier.fetchMyPushReceive(
      userId: widget.loggedInUserId,
    );

    if (!mounted || result == null) {
      return;
    }

    setState(() {
      _pushIsReceive = result.isReceive;
      _pushSubscriptionCount = result.count;
    });

    if (result.count == 0 && retry > 0) {
      await Future<void>.delayed(const Duration(seconds: 5));
      if (mounted) {
        await _loadPushReceive(retry: retry - 1);
      }
    }
  }

  /// 「通知」スイッチを切り替えたとき
  Future<void> _onChangePushReceive(bool value) async {
    if (_pushChanging) {
      return;
    }

    final bool? before = _pushIsReceive;

    setState(() {
      _pushChanging = true;
      _pushIsReceive = value;
    });

    final bool ok = await pushNotifierUserNotifier.changeMyPushReceive(userId: widget.loggedInUserId, isReceive: value);

    if (!mounted) {
      return;
    }

    if (!ok) {
      setState(() => _pushIsReceive = before);
    }

    setState(() => _pushChanging = false);

    // 実際の値で表示を合わせる
    await _loadPushReceive();
  }

  /// ホーム画面左上の「通知」スイッチ
  Widget _buildPushReceiveSwitch() {
    if (widget.loggedInUserId.isEmpty) {
      return const SizedBox.shrink();
    }

    // 登録端末が無い（通知が許可されていない）ときは押せないようにする
    final bool enabled = _pushIsReceive != null && _pushSubscriptionCount > 0 && !_pushChanging;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // スイッチを左、文言を右に入れ替え
        SizedBox(
          height: 24,
          child: FittedBox(
            child: Switch(
              value: _pushIsReceive ?? false,
              onChanged: enabled ? _onChangePushReceive : null,
              activeTrackColor: Colors.greenAccent.withValues(alpha: 0.6),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          (_pushIsReceive != null && _pushSubscriptionCount == 0) ? 'push通知を受信する（未許可）' : 'push通知を受信する',
          style: const TextStyle(fontSize: 12, color: Colors.white),
        ),
      ],
    );
  }

  /// 開催日を選ぶボタンの行を表示する。
  Widget _buildDateRow() {
    return Row(
      children: widget.scheduleDateBashoMap.entries.map((MapEntry<String, List<ScheduleModel>> e) {
        return Expanded(
          child: GestureDetector(
            onTap: () {
              appParamNotifier.setSelectedScheduleDate(date: e.key);
              appParamNotifier.setSelectedScheduleKaisuuBashoDay(kbd: '', name: '');
              appParamNotifier.setSelectedRaceNumber(num: 0);
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 5.0),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: (appParamState.selectedScheduleDate == e.key)
                    ? Colors.greenAccent.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.3),
                border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(3),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  e.key,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 選択中の開催日の競馬場を選ぶボタンの行を表示する。
  Widget _buildVenueRow() {
    final List<ScheduleModel> venues = widget.scheduleDateBashoMap[appParamState.selectedScheduleDate]!;
    return Row(
      children: venues.map((ScheduleModel e) {
        final String label = '${e.kaisuu}回 ${e.bashoName} ${e.day}日';
        return Expanded(
          child: GestureDetector(
            onTap: () {
              appParamNotifier.setSelectedScheduleKaisuuBashoDay(kbd: '${e.kaisuu}_${e.basho}_${e.day}', name: label);
              appParamNotifier.setSelectedRaceNumber(num: 0);
            },
            child: Container(
              margin: const EdgeInsets.all(5),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                color: (appParamState.selectedScheduleKaisuuBashoDay == '${e.kaisuu}_${e.basho}_${e.day}')
                    ? Colors.greenAccent.withValues(alpha: 0.3)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(3),
              ),
              alignment: Alignment.center,
              child: Text(label, style: const TextStyle(color: Colors.white)),
            ),
          ),
        );
      }).toList(),
    );
  }

  /// 指定した位置のレースタブを選択する。
  void _selectRaceByIndex(int idx) {
    if (_raceTabController == null || idx < 0 || idx >= _raceTabs.length) {
      return;
    }
    _raceTabController!.animateTo(idx);
    appParamNotifier.setSelectedRaceNumber(num: _raceTabs[idx].raceNumber);
  }

  /// raceOverlayHiddenNotifier の変化でレース選択オーバーレイを外す／戻す。
  /// 位置は _raceOverlayPosition に残っているので、戻したときは同じ場所に出る。
  void _onRaceOverlayHiddenChanged() {
    if (!mounted) {
      return;
    }

    if (raceOverlayHiddenNotifier.value) {
      // 隠す: 表示中のときだけ外す（ユーザーが × で閉じていた場合は、戻すときも出さない）
      if (_firstEntries.isEmpty) {
        return;
      }
      _restoreRaceOverlay = true;
      for (final OverlayEntry e in _firstEntries) {
        try {
          e.remove();
        } on Object catch (_) {}
      }
      setState(_firstEntries.clear);
    } else if (_restoreRaceOverlay) {
      _restoreRaceOverlay = false;
      _showRaceListOverlay();
    }
  }

  /// レースを選ぶ一覧を、移動できるオーバーレイで表示する。
  void _showRaceListOverlay() {
    if (_raceTabs.isEmpty) {
      return;
    }

    // @ANCHOR-20261203-INACTIVE-NO-OVERLAY  有効期限が切れた人・期限が入っていない人には、レース選択オーバーレイを出さない
    if (_isCourseInactive) {
      return;
    }

    // 前回のスクロール位置から表示するため、毎回その位置で ScrollController を作る。
    // 古いコントローラーは外したオーバーレイから切り離された後（次フレーム後）に破棄する。
    final ScrollController? oldScrollController = _raceOverlayScrollController;
    final ScrollController scrollController = ScrollController(initialScrollOffset: _raceOverlayScrollOffset);
    scrollController.addListener(() {
      if (scrollController.hasClients) {
        _raceOverlayScrollOffset = scrollController.offset;
      }
    });
    _raceOverlayScrollController = scrollController;
    if (oldScrollController != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => oldScrollController.dispose());
    }

    addFirstOverlay(
      context: context,
      firstEntries: _firstEntries,
      secondEntries: _secondEntries,
      setStateCallback: setState,
      width: context.screenSize.width * 0.25,
      height: context.screenSize.height * 0.4,
      color: Colors.blueGrey.withValues(alpha: 0.3),
      initialPosition: _raceOverlayPosition ?? Offset(context.screenSize.width * 0.75, context.screenSize.height * 0.3),
      widget: Consumer(
        builder: (BuildContext context, WidgetRef ref, Widget? child) {
          final int selectedRaceNumber = ref.watch(appParamProvider.select((AppParamState s) => s.selectedRaceNumber));
          return _buildRaceListOverlayContent(selectedRaceNumber: selectedRaceNumber);
        },
      ),
      onPositionChanged: (Offset newPos) => _raceOverlayPosition = newPos,
      title: 'race',
      draggingColor: Colors.white.withValues(alpha: 0.2),
      minY: 50,
      headerColor: const Color(0xFF4CAF50).withValues(alpha: 0.2),
      scrollController: scrollController,
    );
  }

  /// レース選択オーバーレイの中身（レース番号・発走時刻・レース名の一覧）を表示する。
  Widget _buildRaceListOverlayContent({required int selectedRaceNumber}) {
    // 未選択(0)の時は先頭レースが選択されている扱い
    final int currentIndex = (selectedRaceNumber > 0)
        ? _raceTabs.indexWhere((RaceTabInfo t) => t.raceNumber == selectedRaceNumber)
        : 0;

    return Column(
      children: _raceTabs.asMap().entries.map((MapEntry<int, RaceTabInfo> e) {
        return GestureDetector(
          onTap: () => _selectRaceByIndex(e.key),
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.all(5),
            padding: const EdgeInsets.all(5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
              // 会場下のRowボタン(黒背景上の greenAccent α0.3)と同じ見た目になる不透明色
              color: (e.key == currentIndex) ? const Color(0xFF204834) : Colors.transparent,
            ),
            child: Text('${e.value.raceNumber}R', style: const TextStyle(fontSize: 12, color: Colors.white)),
          ),
        );
      }).toList(),
    );
  }

  /// @ANCHOR-20261201-COURSE-EXPIRED  ログイン中の人のコースが使えない状態か（有効期限切れ・期限なし）。
  ///   利用者の一覧がまだ届いていないときは false（今まで通りレースを出す）。
  /// @ANCHOR-20261206-COURSE-KNOWN-FIRST  ログイン中の人のコースが分かったか（利用者の一覧が届いたか）。
  bool get _isCourseKnown => appParamState.keepLoginUserMap[widget.loggedInUserId] != null;

  /// @ANCHOR-20261206-COURSE-KNOWN-FIRST  日付・会場を選ばせてよいか。初めは出さず、コースが分かって、使える人にだけ出す（12/5 豊田の方針）。
  bool get _canChooseRace => _isCourseKnown && !_isCourseInactive;

  bool get _isCourseInactive {
    final LoginUserModel? user = appParamState.keepLoginUserMap[widget.loggedInUserId];
    return user != null && !user.isCourseActive(DateTime.now());
  }

  /// コースが使えない人に出す案内（文言は仮。振込先などの案内は、あとで足す）。
  Widget _buildCourseInactiveNotice() {
    // @ANCHOR-20261203-INACTIVE-NO-OVERLAY  利用者の一覧があとから届いて案内に切り替わったときは、出ているオーバーレイを外す
    if (_firstEntries.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isCourseInactive) {
          return;
        }
        _restoreRaceOverlay = false;
        for (final OverlayEntry e in _firstEntries) {
          try {
            e.remove();
          } on Object catch (_) {}
        }
        setState(_firstEntries.clear);
      });
    }

    final LoginUserModel? user = appParamState.keepLoginUserMap[widget.loggedInUserId];
    final String expires = user?.courseExpiresDate ?? '';
    return Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              expires.isEmpty ? 'ご利用の有効期限が設定されていません。' : 'ご利用の有効期限（$expires）が過ぎています。',
              style: const TextStyle(fontSize: 13, color: Colors.yellowAccent, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text('コースのお申し込み・ご入金を確認したあと、ご利用いただけます。', style: TextStyle(fontSize: 12, color: Colors.white)),
            // 20261201 登録しただけの人・期限が切れた人への案内（豊田さん）
            const SizedBox(height: 10),
            const Text('馬眼力事務局へご連絡ください。', style: TextStyle(fontSize: 12, color: Colors.white)),
            // 20261201 連絡先（特定商取引法にもとづく表記 specified_commercial_transactions_alert.dart と同じ。変えるときは両方）（豊田さん）
            const SizedBox(height: 8),
            const SelectableText('電話番号：044-380-0248', style: TextStyle(fontSize: 12, color: Colors.white)),
            const SelectableText('メール：kabunaruki427@outlook.jp', style: TextStyle(fontSize: 12, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  /// 選択中のレースの内容（RaceContentPage）をタブで切り替えて表示する。
  Widget _buildRaceTabSection() {
    if (_raceTabController == null || _raceTabs.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: <Widget>[
        if (appParamState.isShowUpperBox) ...<Widget>[
          const SizedBox(height: 5),
          Divider(color: Colors.white.withValues(alpha: 0.5)),
        ],
        Expanded(
          child: TabBarView(
            controller: _raceTabController,
            children: _raceTabs.map((RaceTabInfo tab) => tab.widget).toList(),
          ),
        ),
      ],
    );
  }

  /// ホーム画面（開催日・競馬場の選択とレースの内容）を組み立てる。
  @override
  Widget build(BuildContext context) {
    ref.listen<int>(appParamProvider.select((AppParamState s) => s.selectedRaceNumber), (int? prev, int next) {
      if (next > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _raceTabController == null || _raceTabs.isEmpty) {
            return;
          }
          final int idx = _raceTabs.indexWhere((RaceTabInfo t) => t.raceNumber == next);
          if (idx >= 0 && idx != _raceTabController!.index) {
            _raceTabController!.animateTo(idx);
          }
        });
      }
    });

    try {
      _makeRaceTab();
    } catch (e) {
      debugPrint('_makeRaceTab error: $e');
    }

    try {
      _updateRaceTabController();
    } catch (e) {
      debugPrint('_updateRaceTabController error: $e');
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.black,

      body: Stack(
        children: <Widget>[
          ..._buildBackgroundLayers(),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: DefaultTextStyle(
                style: const TextStyle(fontSize: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (appParamState.isShowUpperBox) ...<Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          // push 通知の受信/非受信スイッチ
                          _buildPushReceiveSwitch(),

                          Row(
                            children: <Widget>[
                              // @ANCHOR-20261201-HOME-COURSE  ログイン中の人のコース（standard / medium / premium）を角丸の枠で出す（カレンダーのアイコンのすぐ左）。
                              //   利用者の一覧がまだ届いていないときは出さない
                              //   色は1〜3着の色（raceRankColor）：premium＝1着・medium＝2着・standard＝3着（豊田さん 12/1）
                              if (appParamState.keepLoginUserMap[widget.loggedInUserId] != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10),
                                  decoration: BoxDecoration(
                                    // special＝赤系・premium＝1着・medium＝2着・standard＝3着（functions.dart の courseColor。利用者リストと同じ色）
                                    color: courseColor(
                                      appParamState.keepLoginUserMap[widget.loggedInUserId]!.displayCourse,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    appParamState.keepLoginUserMap[widget.loggedInUserId]!.displayCourse,
                                    style: const TextStyle(fontSize: 12, color: Colors.white),
                                  ),
                                ),

                              const SizedBox(width: 20),

                              GestureDetector(
                                // 表示中はレース選択オーバーレイを隠す
                                onTap: () => OddsFinderDialog(
                                  context: context,
                                  widget: const WeekendRaceCalendarAlert(),
                                  hideRaceOverlay: true,
                                ),
                                child: const Icon(Icons.event_note, color: Colors.white),
                              ),

                              const SizedBox(width: 20),

                              GestureDetector(
                                onTap: () {
                                  appParamNotifier.setSelectedDrawerRace(race: '');

                                  _scaffoldKey.currentState!.openDrawer();
                                },
                                child: const Icon(Icons.list, color: Colors.greenAccent),
                              ),

                              const SizedBox(width: 10),
                            ],
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),
                      // _buildDateRow(),   // 旧（〜12/6）
                      // @ANCHOR-20261206-COURSE-KNOWN-FIRST  日付の行は、コースが分かって、使える人にだけ出す
                      if (_canChooseRace) _buildDateRow(),
                      const SizedBox(height: 5),
                    ],

                    // if (widget.scheduleDateBashoMap[appParamState.selectedScheduleDate] != null) ...<Widget>[   // 旧（〜12/6）
                    if (!_canChooseRace) ...<Widget>[
                      // @ANCHOR-20261206-COURSE-KNOWN-FIRST  コースが分からないあいだ・使えない人には、会場の行も「選択してください」も出さない
                    ] else if (widget.scheduleDateBashoMap[appParamState.selectedScheduleDate] != null) ...<Widget>[
                      if (appParamState.isShowUpperBox) _buildVenueRow(),
                    ] else ...<Widget>[
                      if (widget.scheduleDateBashoMap.isNotEmpty)
                        const Text('日付を選択してください', style: TextStyle(fontSize: 12, color: Colors.greenAccent)),
                    ],

                    // @ANCHOR-20261201-COURSE-EXPIRED  有効期限が切れた人・期限が入っていない人には、レースの中身の代わりに案内を出す
                    //   （special は期限に関係なく見られる。利用者の一覧がまだ届いていないときは、今まで通り）
                    // if (_raceTabs.isNotEmpty && _isCourseInactive)   // 旧（〜12/6：レースのタブができてから案内を出していた）
                    // @ANCHOR-20261206-COURSE-KNOWN-FIRST  使えない人には、日付・会場を選ぶ前から案内を出す（12/5 豊田）
                    if (_isCourseInactive)
                      Expanded(child: _buildCourseInactiveNotice())
                    else if (!_isCourseKnown)
                      const SizedBox.shrink()
                    else if (_raceTabs.isNotEmpty)
                      Expanded(child: _buildRaceTabSection())
                    else if (widget.scheduleDateBashoMap[appParamState.selectedScheduleDate] != null)
                      const Text('会場を選択してください', style: TextStyle(fontSize: 12, color: Colors.greenAccent)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      drawer: _dispDrawer(),
      // ドロア表示時はレース選択オーバーレイを隠し、非表示時に戻す（ダイアログと同じ仕組み）
      onDrawerChanged: (bool isOpened) {
        raceOverlayDrawerOpen = isOpened;
        raceOverlayHiddenNotifier.value = isOpened;
        // @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE  メニューを開いたときだけ、赤い印の件数を読み直す
        if (isOpened && mounted) {
          setState(_reloadAdminBadgeCounts);
        }
      },

      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Divider(color: Colors.white.withValues(alpha: 0.5)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    GestureDetector(
                      onTap: () {
                        // 表示中はレース選択オーバーレイを隠す
                        OddsFinderDialog(context: context, widget: const TermsAlert(), hideRaceOverlay: true);
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Text('利用規約', style: TextStyle(fontSize: 12, color: Colors.white54)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 左から開くメニュー（各画面へのボタン・管理者メニュー・ログアウト）を表示する。
  /// @ANCHOR-20261201-ADMIN-IN-DRAWER  ドロアの1行（頭に馬のアイコン・下線。ほかの行と同じ見た目）。
  /// [badgeCount] が1以上なら、行の右に赤い印（件数）を出す。
  /// 20261201 [trailing] を渡すと、ラベルの右に置く（medium の候補馬の日付・会場など）。（豊田さん）
  /// @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE  件数を1つ読む（読めないときは 0）。
  Future<int> _fetchAdminBadgeCount(APIPath path) async {
    try {
      final Map<String, dynamic> data = (await ref.read(httpClientProvider).get(path: path)) as Map<String, dynamic>;
      return (data['count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE  左メニューの赤い印の件数を読み直す（メニューを開いたとき・ダイアログを閉じたときだけ呼ぶ）。
  void _reloadAdminBadgeCounts() {
    _pendingCourseCountFuture = _fetchAdminBadgeCount(APIPath.getPendingCourseUserCount);
    _passwordResetCountFuture = _fetchAdminBadgeCount(APIPath.getPasswordResetRequestCount);
  }

  Widget _buildDrawerRow({required String label, required VoidCallback onTap, int badgeCount = 0, Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.5))),
          ),
          child: Row(
            children: <Widget>[
              Image.asset('assets/images/jockey.png', width: 35),
              const SizedBox(width: 20),
              Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
              if (trailing != null) Padding(padding: const EdgeInsets.only(right: 6), child: trailing),
              if (badgeCount > 0)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // 20261203 日付・会場はダイアログの中で選ぶ形にしたので使わない（豊田さん）
  // /// 20261201 medium の候補馬の一覧に使う日付・会場のうち、そろっていないものの説明を返す。全部そろっていれば空。（豊田さん）
  // List<String> _mediumSelectionMissingItems() {
  //   final String date = appParamState.selectedScheduleDate;
  //   final String kbd = appParamState.selectedScheduleKaisuuBashoDay;
  //   final ({String kaisuu, String basho, String day}) parts = parseKbdParts(kbd);
  //   final List<String> missing = <String>[];
  //   if (date.isEmpty) {
  //     missing.add('・日付が選ばれていません。');
  //   }
  //   if (parts.kaisuu.isEmpty || parts.basho.isEmpty || parts.day.isEmpty) {
  //     missing.add('・会場が選ばれていません。');
  //   }
  //   if (missing.isEmpty && (appParamState.keepRaceMap['${date}_$kbd'] ?? <RaceModel>[]).isEmpty) {
  //     missing.add('・この日付・会場のレース一覧がまだ読み込まれていません。');
  //   }
  //   return missing;
  // }

  // 20261203 日付・会場はダイアログの中で選ぶ形にしたので使わない（豊田さん）
  // /// 20261201 medium の候補馬の行の右に出す2行（日付・会場）。そろっていないものは「日付なし」「会場なし」。（豊田さん）
  // List<String> _mediumSelectionTargetLines() {
  //   final String date = appParamState.selectedScheduleDate;
  //   // 20261201 kbd の会場はコード（08 など）なので、会場ボタンで選んだときの名前（例：5回 京都 8日）を、空白を詰めて使う（豊田さん）
  //   // final ({String kaisuu, String basho, String day}) parts = parseKbdParts(appParamState.selectedScheduleKaisuuBashoDay);
  //   // final String placeText = (parts.kaisuu.isEmpty || parts.basho.isEmpty || parts.day.isEmpty)
  //   //     ? '会場なし'
  //   //     : '${parts.kaisuu}回${parts.basho}${parts.day}日目';
  //   final String placeName = appParamState.selectedScheduleKaisuuBashoDayName.replaceAll(' ', '');
  //   final String placeText = (appParamState.selectedScheduleKaisuuBashoDay.isEmpty || placeName.isEmpty)
  //       ? '会場なし'
  //       : placeName;
  //   return <String>[if (date.isEmpty) '日付なし' else date, placeText];
  // }

  // 20261201 行の下に「日付　会場　レース数」を出すのはやめた（豊田さん「0レース、はいらない」）
  // /// 20261201 medium の候補馬の行の下に出す文（例：2026-11-29　5回東京8日目　12レース）。（豊田さん）
  // String _mediumSelectionTargetText() {
  //   final String date = appParamState.selectedScheduleDate;
  //   final String kbd = appParamState.selectedScheduleKaisuuBashoDay;
  //   final ({String kaisuu, String basho, String day}) parts = parseKbdParts(kbd);
  //   final String dateText = date.isEmpty ? '日付なし' : date;
  //   final String placeText = (parts.kaisuu.isEmpty || parts.basho.isEmpty || parts.day.isEmpty)
  //       ? '会場なし'
  //       : '${parts.kaisuu}回${parts.basho}${parts.day}日目';
  //   final int raceCount = (appParamState.keepRaceMap['${date}_$kbd'] ?? <RaceModel>[]).length;
  //   return '$dateText　$placeText　${raceCount}レース';
  // }

  Widget _dispDrawer() {
    return Drawer(
      backgroundColor: Colors.blueGrey.withOpacity(0.2),
      child: Container(
        padding: const EdgeInsets.only(left: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 60),

            if (appParamState.keepLoginUserMap[widget.loggedInUserId] != null &&
                appParamState.keepLoginUserMap[widget.loggedInUserId]!.isAdmin == 1) ...<Widget>[
              // ElevatedButton(
              //   onPressed: () {
              //     OddsFinderDialog(
              //       context: context,
              //       widget: AdminMenuAlert(loggedInUserId: widget.loggedInUserId),
              //     );
              //   },
              //   child: const Text('管理'),
              // ),   // 旧（20261201 まで）
              // // @ANCHOR-20261201-PASSWORD-RESET  パスワードを戻してほしいというお願いがあれば、「管理」に赤い印（件数）を出す
              // //   左のメニューを開くたびに件数を読む。読めないときは印を出さない。
              // FutureBuilder<int>(
              //   future: () async {
              //     try {
              //       final Map<String, dynamic> data =
              //           (await ref.read(httpClientProvider).get(path: APIPath.getPasswordResetRequestCount))
              //               as Map<String, dynamic>;
              //       return (data['count'] as num?)?.toInt() ?? 0;
              //     } catch (_) {
              //       return 0;
              //     }
              //   }(),
              //   builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
              //     final int count = snapshot.data ?? 0;
              //     return Stack(
              //       clipBehavior: Clip.none,
              //       children: <Widget>[
              //         ElevatedButton(
              //           onPressed: () {
              //             OddsFinderDialog(
              //               context: context,
              //               widget: AdminMenuAlert(loggedInUserId: widget.loggedInUserId),
              //             );
              //           },
              //           child: const Text('管理'),
              //         ),
              //         if (count > 0)
              //           Positioned(
              //             top: -6,
              //             right: -6,
              //             child: Container(
              //               padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              //               decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)),
              //               child: Text(
              //                 '$count',
              //                 style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
              //               ),
              //             ),
              //           ),
              //       ],
              //     );
              //   },
              // ),   // 旧（20261201 午後まで。管理者メニューのダイアログを開いていた）

              // @ANCHOR-20261201-ADMIN-IN-DRAWER  管理者メニューのダイアログをやめて、中身をドロアに並べる（豊田さん 12/1。文言はそのまま・頭は馬のアイコン）
              //   管理者用の6つは枠線で囲む（豊田さん 12/1）。管理者のときだけ出る（この if の中）
              //   枠の上・左に、小さく「管理メニュー」と出す（豊田さん 12/1）
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 2),
                child: Text('管理メニュー', style: TextStyle(fontSize: 10, color: Colors.white70)),
              ),
              Container(
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Column(
                  children: <Widget>[
                    // _buildDrawerRow(
                    //   label: '利用者リスト',
                    //   onTap: () => OddsFinderDialog(
                    //     context: context,
                    //     widget: LoginUserListDisplayAlert(loggedInUserId: widget.loggedInUserId),
                    //   ),
                    // ),   // 旧（〜12/4）
                    // @ANCHOR-20261204-PENDING-COURSE-BADGE  期限の入っていないメール登録の人がいれば、赤い印（件数）を出す（豊田さん 12/4）
                    //   印があるときは「期限設定なし」で絞った状態で開く。閉じたら件数を読み直す。読めないときは印を出さない。
                    FutureBuilder<int>(
                      // future: () async {
                      //   try {
                      //     final Map<String, dynamic> data =
                      //         (await ref.read(httpClientProvider).get(path: APIPath.getPendingCourseUserCount))
                      //             as Map<String, dynamic>;
                      //     return (data['count'] as num?)?.toInt() ?? 0;
                      //   } catch (_) {
                      //     return 0;
                      //   }
                      // }(),   // 旧（〜12/5）：描き直すたびに問い合わせていた
                      future: _pendingCourseCountFuture,   // @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE
                      builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
                        final int pendingCount = snapshot.data ?? 0;
                        return _buildDrawerRow(
                          label: '利用者リスト',
                          badgeCount: pendingCount,
                          onTap: () async {
                            // @ANCHOR-20261214-OWN-USER-ONLY  開く前に、管理者のパスワードで全員分を読む（読めなければ開かない）
                            final bool loaded = await runWithAdminPassword(
                              context,
                              (String adminPassword) => loginUserNotifier.getAllLoginUserDataForAdmin(
                                adminUserId: widget.loggedInUserId,
                                adminPassword: adminPassword,
                              ),
                            );
                            if (!loaded || !context.mounted) {
                              return;
                            }
                            await OddsFinderDialog(
                              context: context,
                              widget: LoginUserListDisplayAlert(
                                loggedInUserId: widget.loggedInUserId,
                                initialCourseFilter: (pendingCount > 0) ? '期限設定なし' : 'すべて',
                              ),
                            );
                            if (mounted) {
                              // setState(() {});   // 旧（〜12/5）
                              setState(_reloadAdminBadgeCounts);   // @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE  閉じたら読み直す
                            }
                          },
                        );
                      },
                    ),

                    // @ANCHOR-20261201-PASSWORD-RESET  パスワードを戻してほしいというお願いがあれば、赤い印（件数）を出す
                    //   左のメニューを開くたびに件数を読む。読めないときは印を出さない。
                    FutureBuilder<int>(
                      // future: () async {
                      //   try {
                      //     final Map<String, dynamic> data =
                      //         (await ref.read(httpClientProvider).get(path: APIPath.getPasswordResetRequestCount))
                      //             as Map<String, dynamic>;
                      //     return (data['count'] as num?)?.toInt() ?? 0;
                      //   } catch (_) {
                      //     return 0;
                      //   }
                      // }(),   // 旧（〜12/5）：描き直すたびに問い合わせていた
                      future: _passwordResetCountFuture,   // @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE
                      builder: (BuildContext context, AsyncSnapshot<int> snapshot) {
                        return _buildDrawerRow(
                          label: '会員番号の発行（メールなしの方）',
                          badgeCount: snapshot.data ?? 0,
                          onTap: () async {
                            await OddsFinderDialog(
                              context: context,
                              widget: MemberNumberAlert(loggedInUserId: widget.loggedInUserId),
                            );
                            // 会員番号の画面でパスワードを戻したら件数が減るので、閉じたら読み直す
                            if (mounted) {
                              // setState(() {});   // 旧（〜12/5）
                              setState(_reloadAdminBadgeCounts);   // @ANCHOR-20261205-DRAWER-BADGE-FETCH-ONCE
                            }
                          },
                        );
                      },
                    ),

                    _buildDrawerRow(
                      label: 'プッシュ通知ユーザーリスト',
                      // onTap: () => OddsFinderDialog(
                      //   context: context,
                      //   widget: PushNotifierUserListDisplayAlert(loggedInUserId: widget.loggedInUserId),
                      // ),   // 旧（〜20261214）
                      // @ANCHOR-20261214-OWN-USER-ONLY  開く前に、管理者のパスワードで一覧を読む（読めなければ開かない）
                      onTap: () async {
                        final bool loaded = await runWithAdminPassword(
                          context,
                          (String adminPassword) => pushNotifierUserNotifier.getAllPushNotifierUserDataForAdmin(
                            adminUserId: widget.loggedInUserId,
                            adminPassword: adminPassword,
                          ),
                        );
                        if (!loaded || !mounted) {
                          return;
                        }
                        await OddsFinderDialog(
                          context: context,
                          widget: PushNotifierUserListDisplayAlert(loggedInUserId: widget.loggedInUserId),
                        );
                      },
                    ),

                    _buildDrawerRow(
                      label: 'サマリーテーブル確認',
                      onTap: () => OddsFinderDialog(context: context, widget: const DataCountDisplayAlert()),
                    ),

                    _buildDrawerRow(
                      label: 'developer news',
                      onTap: () => OddsFinderDialog(context: context, widget: const DeveloperNewsMinutesDisplayAlert()),
                    ),

                    // @ANCHOR-20261201-MEDIUM-SELECTION-ADMIN  medium の候補馬の一覧。special で管理者の人だけに出す（豊田さん 12/1）
                    //   今選んでいる日付・会場の全レースについて、medium の人が見ている候補馬と理由を並べる
                    if (appParamState.keepLoginUserMap[widget.loggedInUserId]?.displayCourse == 'special') ...<Widget>[
                      // @ANCHOR-20261203-MEDIUM-LIST-PICKER  日付・会場は、開いたダイアログの中で選ぶ形にした（豊田さん 12/3）。
                      //   行の右の日付・会場の表示と、そろっていないときのエラーはやめた（下にコメントで残す）。
                      _buildDrawerRow(
                        label: 'medium の候補馬',
                        onTap: () => OddsFinderDialog(
                          context: context,
                          hideRaceOverlay: true,
                          widget: MediumSelectionListAlert(loggedInUserId: widget.loggedInUserId),
                        ),
                      ),
                      // 旧（20261203 まで）
                      // _buildDrawerRow(
                      //   label: 'medium の候補馬',
                      //   // 20261201 右に、表示に使う日付・会場を縦に黄色で出す（豊田さん）
                      //   trailing: Column(
                      //     crossAxisAlignment: CrossAxisAlignment.end,
                      //     children: _mediumSelectionTargetLines()
                      //         .map(
                      //           (String line) =>
                      //               Text(line, style: const TextStyle(fontSize: 10, color: Colors.yellowAccent)),
                      //         )
                      //         .toList(),
                      //   ),
                      //   // 20261201 日付・会場・レース一覧がそろっていないときは、一覧を開かずにエラーを出す（豊田さん）
                      //   onTap: () {
                      //     final List<String> missing = _mediumSelectionMissingItems();
                      //     if (missing.isNotEmpty) {
                      //       errorConfirmDialog(
                      //         context: context,
                      //         title: 'medium の候補馬を表示できません',
                      //         content: missing.join('\n'),
                      //       );
                      //       return;
                      //     }
                      //     OddsFinderDialog(
                      //       context: context,
                      //       hideRaceOverlay: true,
                      //       widget: MediumSelectionListAlert(loggedInUserId: widget.loggedInUserId),
                      //     );
                      //   },
                      // ),
                      // 20261201 行の下に出すのはやめて、行の右に出すことにした（豊田さん）
                      // Padding(
                      //   padding: const EdgeInsets.only(left: 63, right: 8),
                      //   child: Text(_mediumSelectionTargetText(), style: const TextStyle(fontSize: 10, color: Colors.white)),
                      // ),
                    ],

                    // _buildDrawerRow(
                    //   label: 'ai analysis',
                    //   onTap: () => OddsFinderDialog(context: context, widget: const AiAnalysisGetStatusAlert()),
                    // ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],

            Padding(
              padding: const EdgeInsets.all(8.0),
              child: GestureDetector(
                onTap: () => OddsFinderDialog(context: context, widget: const PastRaceOddsTransitionAlert()),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.5))),
                  ),
                  child: Row(
                    children: <Widget>[
                      Image.asset('assets/images/jockey.png', width: 35),
                      const SizedBox(width: 20),
                      const Text('過去レースのオッズ遷移表', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(8.0),
              child: GestureDetector(
                onTap: () => OddsFinderDialog(context: context, widget: const SpecifiedCommercialTransactionsAlert()),
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.5))),
                  ),
                  child: Row(
                    children: <Widget>[
                      // SizedBox(width: 35, child: Icon(Icons.description_outlined, size: 30, color: Colors.white70)),   // 旧（20261201 まで）
                      Image.asset('assets/images/jockey.png', width: 35),
                      // 20261201 頭は全行、馬のアイコン（豊田さん）
                      const SizedBox(width: 20),
                      const Text('特定商取引法にもとづく表記', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),

            const Spacer(),

            Divider(color: Colors.white.withValues(alpha: 0.5), thickness: 5),

            Padding(
              padding: const EdgeInsets.all(8.0),
              child: GestureDetector(
                onTap: () {
                  _confirmLogout();
                },

                child: const SizedBox(
                  width: double.infinity,

                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      SizedBox.shrink(),
                      Text('ログアウト', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }
}
