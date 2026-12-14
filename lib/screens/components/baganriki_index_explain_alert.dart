// =============================================================================
// ファイル名   : baganriki_index_explain_alert.dart
// 概要         : 「馬眼力指数について」の説明画面（Markdown）。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-08-24
// 最終更新日   : 2026-11-17
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 「馬眼力指数について」の説明画面。
class BaganrikiIndexExplainAlert extends ConsumerWidget {
  const BaganrikiIndexExplainAlert({super.key});

  // @ANCHOR-20261214-EXPLAIN-UPDATE  旧（〜20261214）：12/5 までの「馬眼力指数」（オッズの動きから出していた別の数字）の説明。今の馬眼力指数（強化スコア）と合わないので使わない
  /*
  static const List<String> _markdownContent = <String>[
    '## 馬眼力指数とは',
    '',
    '馬眼力オリジナルの指数で、**「いま、市場（馬券を買っている人たち）がこの馬をどれだけ熱く支持しているか」** を1つの数字にしたものです。',
    '',
    '人気順やその時点のオッズだけでは見えない、**「お金の集まり方」** に注目しています。',
    '',
    'なお、この指数は **画面に表示するための指標** です。AI予想の材料としてAIに渡しているわけではありません。',
    '',
    '---',
    '',
    '## 数値の目安',
    '',
    '|指数|目安|',
    '|---|---|',
    '|**150以上**|◎ 有力|',
    '|**120以上**|○ 注目|',
    '|**100前後**|△ 様子見|',
    '|**100未満**|✕ 妙味薄|',
    '',
    '**100がふつう（過去の同じ人気の馬と同じくらい）** の目安です。数字が大きいほど、ほかの同じ立場の馬よりも厚く支持されていることを表します。',
    '',
    '---',
    '',
    '## 何を見ているの？',
    '',
    '次の4つを掛け算して計算しています。',
    '',
    '### 1. 過去の同じ人気の馬と比べたオッズ（OPI）',
    '',
    'いつもの同じ人気の馬よりオッズが低ければ（＝よく買われていれば）、指数が上がります。',
    '',
    '### 2. 直前にかけてのオッズの動き',
    '',
    '発走21分前から6分前にかけて、単勝オッズがどれだけ下がったか（＝買われたか）を見ます。オッズが下がっていれば指数が上がり、上がっていれば（売られていれば）指数が下がります。',
    '',
    '### 3. 複勝での支持の強さ',
    '',
    '単勝の人気と、複勝の人気を比べます。',
    '',
    'たとえば **単勝は6番人気なのに、複勝では3番人気** という馬は、「勝ちきるかは分からないけど、3着以内には来そう」と見ている人が多いということ。こういう馬は指数が上がります。',
    '',
    '逆に、単勝の人気に比べて複勝の人気が低い馬は、指数が下がります。',
    '',
    '### 4. オッズの壁（断層）の位置',
    '',
    '人気順に並べたとき、隣どうしのオッズが2倍以上離れている場所を **「断層（オッズの壁）」** と呼んでいます。壁の上にいる馬は、それより下の馬とはハッキリ評価が分かれている、ということです。',
    '',
    '- **壁より上の馬** → 指数を1割アップ',
    '- **壁より下の馬** → 指数を1割ダウン',
    '- **壁が見当たらないレース、単勝と複勝で壁の出方が食い違うレース** → 増減なし',
    '',
    '---',
    '',
    '## OPIとは',
    '',
    '**O**ver **P**opularity **I**ndex（人気の過熱度）の略です。',
    '',
    '**過去の同じ人気順の馬の平均オッズ** を、**今回のオッズ** で割って計算します。',
    '',
    'たとえば、3番人気の馬の過去の平均単勝オッズが8倍だとします。',
    '',
    '- 今日の3番人気が **4倍** なら → OPIは **2.0**。いつもの3番人気より、ずっと買われている',
    '- 今日の3番人気が **8倍** なら → OPIは **1.0**。いつもどおり',
    '- 今日の3番人気が **16倍** なら → OPIは **0.5**。いつもの3番人気ほどは買われていない',
    '',
    '数字が大きいほど「いつもより人気が集まっている」、小さいほど「いつもより人気がない」という意味です。',
    '',
    '---',
    '',
    '## ご注意',
    '',
    '- この指数は、**オッズの動きだけ** から計算しています。馬の実力・騎手・馬場・展開などは考慮していません。',
    '- 指数が高いのは、「この馬が強い」という意味ではなく、**「この馬に多くのお金が集まっている」** という意味です。',
    '- 人気が集まっている馬は、そのぶん配当が安くなります。指数だけでなく、オッズとのバランスも見ながらご活用ください。',
    '- オッズが取得できていないなど、計算に必要なデータがそろわない馬は、指数が表示されないことがあります。',
    '- 指数はあくまで参考情報です。馬券の購入は、ご自身の判断と責任でお楽しみください。',
  ];
  */

  // @ANCHOR-20261214-EXPLAIN-UPDATE  今の馬眼力指数（強化スコア・第6.2.1版で全頭）の説明。計算の式・表の数字は出さない
  static const List<String> _markdownContent = <String>[
    '## 馬眼力指数とは',
    '',
    // '馬眼力オリジナルの点数です。**「その人気の馬が、過去にどれくらい3着以内に来ているか」** と **「発走6分前の単勝オッズ」** を合わせて、**3着以内に来る見込みの目安** を1つの数字にしています。',   // 旧（〜20261215）
    '馬眼力オリジナルの点数です。過去のデータと発走6分前の単勝オッズから、**3着以内に来る見込みの目安** を1つの数字にしています。',   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES  材料の組み合わせは出さない
    '',
    '細かい計算や手順は馬眼力独自のものなので、公開していません。このページでは、考え方と画面の見方をご紹介します。',
    '',
    '---',
    '',
    '## 考え方',
    '',
    '- 人気が上の馬ほど、ふだんから3着以内に来やすいので、点数は高めになります。',
    '- 同じ人気でも、**いつもより多く買われている（オッズが低い）** 馬は点数が上がり、**いつもより買われていない** 馬は点数が下がります。',
    '- 点数は0〜100の間で、大きいほど有力です。人気が下の馬ほど小さくなりやすいので、近い人気の馬どうしで比べるのがおすすめです。',
    '',
    '---',
    '',
    '## 画面の見方',
    '',
    '- レース画面の上の **「馬眼力指数（全頭）」** の箱に、点数の高い順に並びます。',
    '- 右下の丸い数字は、全体の順位です（同じ点数なら同じ順位）。上位6頭に印が付きます。',
    // '- 2026年12月14日から、**出走する全頭** に出しています（それまでは14〜18頭立ての1〜6番人気だけでした）。',   // 旧（〜20261215）
    '- **出走する全頭** に出しています。',   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES  以前の対象範囲は出さない
    '- 1頭でも単勝オッズがそろわない馬がいるレースでは、箱ごと出しません。',
    '',
    '---',
    '',
    '## 予想での使い方',
    '',
    // '- **premium・special のAI予想**：人気の帯ごとの **最後の1枠** を決めるときに、採点を中心に、馬眼力指数も参考にします。',   // 旧（〜20261215）
    '- **premium・special のAI予想**・**medium の候補馬**：選び方の **参考** にしています（中心は採点・市場の評価です）。',   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES  どこで使うかの細部は出さない
    // '- **medium の候補馬**：14〜18頭立ての1〜6番人気どうしを比べるときに使います。',   // 旧（〜20261215）   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES（出さない）
    '- **standard**：画面に表示するだけです。',
    '',
    '---',
    '',
    '## ご注意',
    '',
    '- この点数は、**オッズと過去の傾向だけ** から出しています。馬の実力・騎手・馬場・展開などは考慮していません。',
    '- 点数が高いのは、「必ず来る」という意味ではありません。人気が集まっている馬は、そのぶん配当が安くなります。',
    '- 指数はあくまで参考情報です。的中を保証するものではありません。馬券の購入は、ご自身の判断と責任でお楽しみください。',
    '- 当サービスはJRAおよびその関連団体とは一切関係ありません。',
  ];

  /// 「馬眼力指数について」の説明画面を組み立てる。
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 12, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text('馬眼力指数について', style: TextStyle(color: Colors.white, fontSize: 12)),
                  SizedBox.shrink(),
                ],
              ),
            ),

            Divider(color: Colors.white.withValues(alpha: 0.5), thickness: 5),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Container(
                  margin: const EdgeInsets.all(3),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5)),
                  child: MarkdownBody(
                    data: _markdownContent.join('\n'),
                    styleSheet: MarkdownStyleSheet(
                      h2: const TextStyle(fontSize: 13, color: Colors.greenAccent, fontWeight: FontWeight.bold),
                      h3: const TextStyle(fontSize: 12, color: Colors.yellowAccent, fontWeight: FontWeight.bold),
                      p: const TextStyle(fontSize: 11, color: Colors.white),
                      strong: const TextStyle(fontSize: 11, color: Colors.yellowAccent, fontWeight: FontWeight.bold),
                      listBullet: const TextStyle(fontSize: 11, color: Colors.white70),
                      tableHead: const TextStyle(fontSize: 11, color: Colors.greenAccent, fontWeight: FontWeight.bold),
                      tableBody: const TextStyle(fontSize: 11, color: Colors.white),
                      tableBorder: TableBorder.all(color: Colors.white24),
                      horizontalRuleDecoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: Colors.white24)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
