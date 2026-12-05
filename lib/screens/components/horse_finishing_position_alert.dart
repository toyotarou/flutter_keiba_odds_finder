import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/shutsuba_history_model.dart';
import '../../utility/functions.dart';

class HorseFinishingPositionAlert extends ConsumerStatefulWidget {
  const HorseFinishingPositionAlert({super.key, required this.shutsubaHistoryList});

  final List<ShutsubaHistoryModel> shutsubaHistoryList;

  @override
  ConsumerState<HorseFinishingPositionAlert> createState() => _HorseFinishingPositionAlertState();
}

class _HorseFinishingPositionAlertState extends ConsumerState<HorseFinishingPositionAlert> {
  ///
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
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[Text('直近レース成績'), SizedBox.shrink()],
                ),
                Divider(color: Colors.white.withOpacity(0.4), thickness: 5),

                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5)),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: _displayRaceTitleList()),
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

  ///
  List<Widget> _displayRaceTitleList() {
    final List<Widget> list = <Widget>[];

    for (final ShutsubaHistoryModel e in widget.shutsubaHistoryList) {
      list.add(
        Container(
          margin: const EdgeInsets.all(2),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(border: Border.all(color: Colors.white.withValues(alpha: 0.3))),
          child: DefaultTextStyle(
            style: const TextStyle(fontSize: 10, color: Colors.white),
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    height: 70,

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(e.date),

                        Text(
                          e.raceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),

                        ///BBB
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
                      ],
                    ),
                  ),

                  Divider(color: Colors.white.withOpacity(0.4), thickness: 5),

                  const SizedBox(height: 10),

                  ...List<Widget>.generate(
                    e.numHorses,
                    (int index) => Container(
                      width: double.infinity,
                      height: 8,
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        color: (index + 1 == e.finishingPosition) ? const Color(0xFFFBB6CE) : raceRankColor(index + 1),
                        border: Border.all(color: Colors.white.withOpacity(0.4)),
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

    return list;
  }
}
