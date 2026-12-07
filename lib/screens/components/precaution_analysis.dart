// =============================================================================
// ファイル名   : precaution_analysis.dart
// 概要         : 「過去データからの分析について」の説明画面（Markdown）。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-07-13
// 最終更新日   : 2026-12-07
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 「過去データからの分析について」の説明画面。
class PrecautionAnalysis extends ConsumerStatefulWidget {
  const PrecautionAnalysis({super.key});

  @override
  ConsumerState<PrecautionAnalysis> createState() => _PrecautionAnalysisState();
}

/// 「過去データからの分析について」の説明画面の状態。
class _PrecautionAnalysisState extends ConsumerState<PrecautionAnalysis> {
  // @ANCHOR-20261207-EXPLAIN-STYLE  説明書の共通ルール（宿題20261207.md）：書ける範囲で書く／黄色（**太字**）は1段落・1項目に1か所まで（結論・画面の表示名・誤解されると困ることだけ。数字だけを黄色にしない）／最後は共通の「ご注意」4行
  static const List<String> _markdownContent = <String>[
    '## 過去データからの分析とは',
    '',
    '今回のオッズの並び方と **似ている過去のレース** を探し、同じ人気の馬がどれくらい3着以内に入ったかを出したものです。',
    '',
    '細かい計算や手順は馬眼力独自のものなので、公開していません。このページでは、考え方と画面の見方をご紹介します。',
    '',
    '---',
    '',
    '## オッズ断層',
    '',
    '人気順に並べたとき、隣り合う馬のオッズがどれくらい離れているかを見たものです。馬眼力では **オッズ断層** と呼んでいます。',
    '',
    '---',
    '',
    '## 類似の過去レース',
    '',
    'オッズ断層の並び方が、今回のレースと似ている過去のレースです。画面の **「類似の過去レース」** で見られます。',
    '',
    '---',
    '',
    '## 複勝率',
    '',
    '似ているレースで、同じ人気の馬が3着以内に入った割合です。似ているレースの件数と割合が一定以上ある馬だけを表示しています。',
    '',
    '似ているレースの **件数が多いほど、信頼性が高く** なります。',
    '',
    '---',
    '',
    '## オッズ変化率',
    '',
    '計測を始めた時点から直前までに、オッズがどれくらい変わったかを割合で表したものです。**マイナスは、人気が上がった** ことを表します。',
    '',
    '---',
    '',
    '## ご注意',
    '',
    '- この内容は、オッズの動きと過去のデータをもとにした **参考情報** です。当日の馬場状態・パドック・返し馬・血統などは考慮していません。',
    '- 的中を保証するものではありません。馬券の購入をおすすめするものでもありません。',
    '- 馬券の購入は、ご自身の判断と責任でお楽しみください。',
    '- 当サービスはJRAおよびその関連団体とは一切関係ありません。',
  ];

  /* 曖昧にした最初の版（12/7 11:30〜）：ページごとに言い回し・黄色の使い方がばらばらだったので、上の共通ルールでそろえた
  // @ANCHOR-20261207-EXPLAIN-VAGUE  お客様に見せる説明を曖昧にした（照合の期間・類似度・表示条件の数字・計算式を出さない）
  static const List<String> _markdownContent = <String>[
    '## 過去データからの分析について',
    '',
    '---',
    '',
    '### ① オッズ断層',
    '',
    '本日のレースの馬を人気順に並べ、**隣り合う馬のオッズがどれくらい離れているか** を見ます。馬眼力では「オッズ断層」と呼んでいます。',
    '',
    '---',
    '',
    '### ② 似ている過去レースを探す',
    '',
    'オッズ断層の並び方が **今回のレースと似ている過去のレース** を、馬眼力独自の方法で探します。',
    '',
    '見つかったレースは「類似の過去レース」として、別途表示しています。',
    '',
    '---',
    '',
    '### ③ 複勝率',
    '',
    '見つかった似ているレースで、**同じ人気の馬が3着以内に入った割合** です。',
    '',
    '似ているレースの件数と割合が一定以上ある馬だけを表示しています。件数が多いほど、信頼性が高くなります。',
    '',
    '---',
    '',
    '### ④ オッズ変化率',
    '',
    '計測を始めた時点から直前までに、**オッズがどれくらい変わったか** を割合で表したものです。',
    '',
    'マイナスは、計測を始めた時点より人気が上がったことを意味します。',
  ];
  */

  /* 詳しい版（〜20261207）：仕組みを詳しく書きすぎていたので、お客様に見せる文を曖昧にした（豊田さん 12/7）。元に戻すときは上を消さずにコメントにして、ここを戻す
  static const List<String> _markdownContent = <String>[
      '## 過去データからの分析について',
      '',
      '---',
      '',
      '### ① オッズ断層の算出',
      '',
      '本日のレースの馬を人気順に並べ、隣り合う馬のオッズを割り算します。',
      '',
      '> 例）1番人気2.4倍・2番人気4.8倍 → 4.8 ÷ 2.4 ＝ 2.00',
      '',
      'これを全頭分計算します。馬眼力では「オッズ断層」と呼んでいます。',
      '',
      '---',
      '',
      '### ② 過去レースとの照合',
      '',
      'オッズ断層を過去3年分のレースと1件ずつ見比べて、「オッズ断層の並び方が似ているレース」を探します。',
      '',
      '---',
      '',
      '### ③ 類似レースの抽出',
      '',
      '似ている度合いが**70%以上**のレースを「類似レース」として取り出します。',
      '',
      'この結果は「類似の過去レース」として、別途表示しています。',
      '',
      '---',
      '',
      '### ④ 複勝率の算出',
      '',
      '取り出した類似レースで、同じ人気順位の馬が実際に何回3着以内に入ったかを数えます。',
      '',
      '```',
      '複勝率 ＝ 3着以内の回数 ÷ 類似レース件数 × 100',
      '```',
      '',
      '---',
      '',
      '### ⑤ 表示条件',
      '',
      '類似レースが**2件以上**あり、複勝率が**50%以上**の馬だけを表示しています。',
      '',
      '類似レースの件数が多いほど信頼性が高くなります。',
      '',
      '---',
      '',
      '### ⑥ オッズ変化率の算出',
      '',
      '```',
      'オッズ変化率 ＝（直前オッズ - 計測開始前オッズ）÷ 計測開始前オッズ × 100',
      '```',
      '',
      'マイナスは計測開始前より人気が上がったことを意味します。',
    ];
  */

  /// 「過去データからの分析について」の説明画面を組み立てる。
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildHeader(context),

            Divider(color: Colors.white.withValues(alpha: 0.5), thickness: 5),
            const SizedBox(height: 16),

            Expanded(child: _buildBody()),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  /// 画面上部の見出しを表示する。
  Widget _buildHeader(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 12, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text('過去データからの分析について', style: TextStyle(color: Colors.white, fontSize: 12)),
          SizedBox.shrink(),
        ],
      ),
    );
  }

  /// 説明文（Markdown）をスクロールできる枠に表示する。
  Widget _buildBody() {
    return SingleChildScrollView(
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
            horizontalRuleDecoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white24)),
            ),
            codeblockDecoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white24),
            ),
            code: const TextStyle(fontSize: 10, color: Colors.white70, fontFamily: 'monospace'),
            blockquoteDecoration: const BoxDecoration(
              color: Colors.white10,
              border: Border(left: BorderSide(color: Colors.white38, width: 4)),
            ),
            blockquote: const TextStyle(fontSize: 11, color: Colors.white70),
          ),
        ),
      ),
    );
  }
}
