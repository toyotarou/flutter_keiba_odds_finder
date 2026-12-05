// =============================================================================
// ファイル名   : horse_detail_display_alert.dart
// 概要         : 馬の詳細画面。基本情報・血統・条件別成績・過去の出走履歴を表示する。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-06-01
// 最終更新日   : 2026-11-17
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../controllers/controllers_mixin.dart';
import '../../data/http/client.dart';
import '../../data/http/path.dart';
import '../../extensions/extensions.dart';
import '../../models/horse_detail_model.dart';
import '../../models/shutsuba_history_model.dart';
import '../../utility/functions.dart';
import '../parts/odds_finder_dialog.dart';
import 'horse_finishing_position_alert.dart';

/// 馬の詳細画面。
class HorseDetailDisplayAlert extends ConsumerStatefulWidget {
  const HorseDetailDisplayAlert({super.key});

  @override
  ConsumerState<HorseDetailDisplayAlert> createState() => _HorseDetailDisplayAlertState();
}

/// 馬の詳細画面の状態。
class _HorseDetailDisplayAlertState extends ConsumerState<HorseDetailDisplayAlert>
    with ControllersMixin<HorseDetailDisplayAlert> {
  List<ShutsubaHistoryModel>? _shutsubaHistoryList;
  String _fetchedHorseName = '';

  bool _isRaceRecordExpanded = false;

  /// 指定した馬の過去の出走履歴を API から取得する。
  Future<void> _fetchShutsubaHistory(String horseName) async {
    if (horseName.isEmpty) {
      return;
    }
    try {
      final dynamic response = await ref
          .read(httpClientProvider)
          .get(path: APIPath.getHorseOddsFinderShutsubaHistory, queryParameters: <String, dynamic>{'names': horseName});
      final List<dynamic> dataList = (response as Map<String, dynamic>)['data'] as List<dynamic>? ?? <dynamic>[];
      final List<ShutsubaHistoryModel> list = dataList
          .map((dynamic item) => ShutsubaHistoryModel.fromJson(item as Map<String, dynamic>))
          .where((ShutsubaHistoryModel m) => m.name == horseName)
          .toList();
      if (mounted) {
        setState(() => _shutsubaHistoryList = list);
      }
    } catch (_) {}
  }

  /// 馬の詳細画面を組み立てる。表示する馬が変わったときは出走履歴を取り直す。
  @override
  Widget build(BuildContext context) {
    final HorseDetailModel? detail = horseState.horseDetail;

    if (detail != null && detail.horseName != _fetchedHorseName) {
      _fetchedHorseName = detail.horseName;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _fetchShutsubaHistory(detail.horseName);
        }
      });
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: DefaultTextStyle(
          style: const TextStyle(color: Colors.white),
          child: Padding(
            padding: const EdgeInsets.all(20),

            child: (detail != null)
                ? Container(
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: _buildContent(context, detail),
                    ),
                  )
                : const Text('詳細情報が取得できませんでした。', style: TextStyle(color: Colors.yellowAccent, fontSize: 12)),
          ),
        ),
      ),
    );
  }

  /// 馬の詳細の各セクション（基本情報・血統・成績・出走履歴）を並べる。
  List<Widget> _buildContent(BuildContext context, HorseDetailModel detail) {
    return <Widget>[
      _buildBasicInfo(detail),
      Divider(color: Colors.white.withValues(alpha: 0.4), thickness: 2),

      if (_isRaceRecordExpanded)
        const SizedBox()
      else
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildInfoRow(label: '調教師名', value: detail.profile.trainer),
            const SizedBox(height: 5),
            _buildInfoRow(label: '総賞金', value: detail.prize.totalPrize.toCurrency(), layerDispValue: '円'),
            const SizedBox(height: 5),
            _buildInfoRow(label: '生産牧場', value: detail.profile.breeder),
            const SizedBox(height: 5),
            _buildInfoRow(label: '産地', value: detail.profile.origin),
            const SizedBox(height: 10),
            _buildSectionHeader('血統'),
            const SizedBox(height: 10),
            _buildPedigree(detail.profile),
            const SizedBox(height: 20),
          ],
        ),
      _buildRaceRecordHeader(title: '出走レース', detail: detail),
      const SizedBox(height: 5),
      _displayShutsubaHistoryList(),
    ];
  }

  /// 馬の基本情報（性別・年齢・調教師・馬主・賞金など）を表示する。
  Widget _buildBasicInfo(HorseDetailModel detail) {
    return DefaultTextStyle(
      style: const TextStyle(color: Colors.white, fontSize: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[Text(detail.cname), Text(detail.profile.owner)],
            ),
          ),
          Text(detail.horseName, style: const TextStyle(color: Colors.white, fontSize: 26)),

          Text(detail.profile.nameMeaning, style: const TextStyle(fontSize: 10)),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(detail.horseNameEn),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(detail.profile.sex),
                      Text(detail.profile.age),
                      const Text(' / '),
                      Text(detail.profile.coatColor),
                    ],
                  ),
                  Text(detail.profile.birthDate),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 見出しと値を1行で表示する。
  Widget _buildInfoRow({required String label, required String value, String? layerDispValue}) {
    return DefaultTextStyle(
      style: const TextStyle(fontSize: 12),
      child: Row(
        children: <Widget>[
          _labelCell(label),
          Expanded(
            flex: 2,
            child: _valueCell(text: value, layerDispValue: layerDispValue),
          ),
        ],
      ),
    );
  }

  /// 表の見出しセルを表示する。
  Widget _labelCell(String text) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(color: Colors.greenAccent.withValues(alpha: 0.2)),
        padding: const EdgeInsets.all(3),

        alignment: Alignment.center,
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  /// 表の値セルを表示する。layerDispValue があれば背景に重ねて表示する。
  Widget _valueCell({required String text, String? layerDispValue}) {
    return Stack(
      children: <Widget>[
        if (layerDispValue != null)
          Positioned(
            right: 10,
            top: 0,
            bottom: 0,
            child: Center(
              child: Text(layerDispValue, style: const TextStyle(color: Colors.white)),
            ),
          ),

        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.4))),
          ),
          padding: const EdgeInsets.only(left: 10, top: 3, bottom: 3),
          child: Text(text, style: const TextStyle(color: Colors.white)),
        ),
      ],
    );
  }

  /// セクションの見出しを表示する。
  Widget _buildSectionHeader(String title) {
    return Container(
      decoration: BoxDecoration(color: Colors.greenAccent.withValues(alpha: 0.2)),
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[Text(title), const SizedBox.shrink()],
      ),
    );
  }

  /// 成績セクションの見出しを表示する。
  Widget _buildRaceRecordHeader({required String title, required HorseDetailModel detail}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: Colors.greenAccent.withValues(alpha: 0.2)),
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(title),

          Row(
            children: <Widget>[
              GestureDetector(
                onTap: () => OddsFinderDialog(
                  context: context,
                  widget: HorseFinishingPositionAlert(
                    shutsubaHistoryList: _shutsubaHistoryList ?? <ShutsubaHistoryModel>[],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(right: 10, top: 5, bottom: 5),
                  child: Icon(Icons.grid_view, color: Colors.green[500]),
                ),
              ),

              const SizedBox(width: 5),

              GestureDetector(
                onTap: () {
                  setState(() => _isRaceRecordExpanded = !_isRaceRecordExpanded);
                },
                child: Padding(
                  padding: const EdgeInsets.only(right: 10, top: 5, bottom: 5),
                  child: Icon(
                    _isRaceRecordExpanded ? Icons.arrow_circle_down : Icons.arrow_circle_up,
                    color: Colors.green[500],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 血統（父・母・母の父・母の母）を表示する。
  Widget _buildPedigree(HorseDetailProfileModel profile) {
    return DefaultTextStyle(
      style: const TextStyle(fontSize: 10, color: Colors.white),
      child: Column(
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const _RoleAvatar(label: '母'),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[Text(profile.mother)]),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              const Expanded(child: SizedBox()),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(Icons.arrow_back),
                  const SizedBox(width: 5),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[Text(profile.maternalSire), Text(profile.maternalDam)],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const _RoleAvatar(label: '父'),
              const SizedBox(width: 10),
              Expanded(child: Text(profile.father)),
              const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ],
      ),
    );
  }

  /// 過去の出走履歴を一覧で表示する。取得中・データなしのときはその旨を表示する。
  Widget _displayShutsubaHistoryList() {
    final List<Widget> list = <Widget>[];

    if (_shutsubaHistoryList == null) {
      list.add(const Text('読み込み中...', style: TextStyle(color: Colors.white54, fontSize: 11)));
    } else if (_shutsubaHistoryList!.isEmpty) {
      list.add(const Text('出走履歴がありません。', style: TextStyle(color: Colors.white54, fontSize: 11)));
    } else {
      for (final ShutsubaHistoryModel e in _shutsubaHistoryList!) {
        list.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(5),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(5),
            ),

            child: DefaultTextStyle(
              style: const TextStyle(fontSize: 10, color: Colors.white),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      SizedBox(width: 60, child: Text(e.date)),

                      SizedBox(width: 60, child: Text('${e.basho} ${e.race}R')),

                      Expanded(
                        child: Text(
                          e.raceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Stack(
                        children: <Widget>[
                          Container(
                            width: 50,
                            margin: const EdgeInsets.only(top: 10, left: 10),
                            padding: const EdgeInsets.all(3),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(border: Border.all(color: Colors.white.withValues(alpha: 0.3))),
                            child: Text('${e.popularity} / ${e.numHorses}'),
                          ),

                          const Text('人気度'),
                        ],
                      ),

                      Stack(
                        children: <Widget>[
                          Container(
                            width: 50,
                            margin: const EdgeInsets.only(top: 10, left: 10),
                            padding: const EdgeInsets.all(3),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),

                              color: raceRankColor(e.finishingPosition > 0 ? e.finishingPosition : null, alpha: 0.3),
                            ),
                            child: Text('${e.finishingPosition} / ${e.numHorses}'),
                          ),

                          const Text('着順'),
                        ],
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: Column(
                          children: <Widget>[
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
                                    padding: const EdgeInsets.all(1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                                    ),
                                    child: Text('${e.corner1}'),
                                  ),
                                ),

                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
                                    padding: const EdgeInsets.all(1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                                    ),
                                    child: Text('${e.corner2}'),
                                  ),
                                ),

                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
                                    padding: const EdgeInsets.all(1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                                    ),
                                    child: Text('${e.corner3}'),
                                  ),
                                ),

                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
                                    padding: const EdgeInsets.all(1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                                    ),
                                    child: Text('${e.corner4}'),
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(
                              width: double.infinity,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  Text('${e.course} ${e.dist}'),
                                  Text('${e.horseWeight} / ${e.condition}'),
                                ],
                              ),
                            ),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[Text('time: ${e.time}'), Text(e.last3f)],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (e.finishingPosition == 1) ...<Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[Text('2着: ${e.finHorse}'), Text('2着との差: ${e.finTimeDiff}')],
                    ),
                  ] else ...<Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[Text('1着: ${e.finHorse}'), Text('1着との差: ${e.finTimeDiff}')],
                    ),
                  ],

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[Text('騎手: ${e.jockey}'), const SizedBox.shrink()],
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }

    return Expanded(
      child: SingleChildScrollView(child: Column(children: list)),
    );
  }
}

// ── 父・母ラベル用アバター ────────────────────────────────────────────

/// 役割（騎手・調教師など）を1文字で示す丸いアイコン。
class _RoleAvatar extends StatelessWidget {
  const _RoleAvatar({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 10,
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
    );
  }
}
