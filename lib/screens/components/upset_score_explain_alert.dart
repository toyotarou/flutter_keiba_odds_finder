// =============================================================================
// ファイル名   : upset_score_explain_alert.dart
// 概要         : 「期待数値について」の説明画面（Markdown）。
// 作成者       : Hideyuki Toyoda
// 作成日       : 2026-07-23
// 最終更新日   : 2026-12-07
// =============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 「期待数値について」の説明画面。
class UpsetScoreExplainAlert extends ConsumerStatefulWidget {
  const UpsetScoreExplainAlert({super.key});

  @override
  ConsumerState<UpsetScoreExplainAlert> createState() => _UpsetScoreExplainAlertState();
}

/// 「期待数値について」の説明画面の状態。
class _UpsetScoreExplainAlertState extends ConsumerState<UpsetScoreExplainAlert> {
  // @ANCHOR-20261207-EXPLAIN-STYLE  説明書の共通ルール（宿題20261207.md）：書ける範囲で書く／黄色（**太字**）は1段落・1項目に1か所まで（結論・画面の表示名・誤解されると困ることだけ。数字だけを黄色にしない）／最後は共通の「ご注意」4行
  static const List<String> _markdownContent = <String>[
    '## 期待数値とは',
    '',
    // '過去の似たレースで、同じ人気の馬がふだんどれくらいのオッズだったかと、今回のオッズを比べた、**馬眼力独自の指標** です。',   // 旧（〜20261215）
    '過去の似たレースのデータと、今回のオッズから出す、**馬眼力独自の指標** です。',   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES
    '',
    '細かい計算や手順は馬眼力独自のものなので、公開していません。このページでは、考え方と画面の見方をご紹介します。',
    '',
    '---',
    '',
    '## 読み方',
    '',
    '- 1.0より大きいほど：いつもの同じ人気の馬より **多く買われている**',
    '- 1.0より小さいほど：いつもの同じ人気の馬より **買われていない**',
    '',
    '---',
    '',
    '## 画面とAI予想での使い方',
    '',
    '- 予想総括の2列目は、2026年12月6日から馬眼力指数に変わりました。',
    // '- AI予想では、当落の境目にいる馬どうしを比べるときに、**参考として少しだけ** 使います。',   // 旧（〜20261214）
    // '- premium・special のAI予想では、2026年12月14日から、境目の比べ合いに期待数値ではなく **馬眼力指数** を使っています。',   // @ANCHOR-20261214-EXPLAIN-UPDATE  第6.2.1版   // 旧（〜20261215）
    '- premium・special のAI予想では、期待数値ではなく **馬眼力指数** を参考にしています。',   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES
    // '- medium の候補馬では、当落の境目にいる馬どうしを比べるときに、**参考として少しだけ** 使います（14〜18頭立ての1〜6番人気どうしは馬眼力指数で比べます）。',   // 旧（〜20261215）
    '- medium の候補馬では、選び方の **参考として少しだけ** 使います。',   // @ANCHOR-20261215-EXPLAIN-HIDE-RULES  比べる範囲は出さない
    '- 似たレースが見つからないレースでは、期待数値は出せません。',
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
  // @ANCHOR-20261207-EXPLAIN-VAGUE  お客様に見せる説明を曖昧にした（似たレースの探し方・類似度・計算式を出さない）
  static const List<String> _markdownContent = <String>[
    '## 期待数値とは',
    '',
    '過去の似たレースで、**同じ人気の馬がふだんどれくらいのオッズだったか** と、**今回のオッズ** を比べた、馬眼力独自の指標です。',
    '',
    '似たレースの探し方や計算の細かい手順は、馬眼力独自のものです。',
    '',
    '---',
    '',
    '## 期待数値の読み方',
    '',
    '- 値が **1.0より大きい** ほど、いつもの同じ人気の馬より **今回のオッズが低い**（＝多く買われている）ことを表します。',
    '- 値が **1.0より小さい** ほど、いつもの同じ人気の馬より **今回のオッズが高い**（＝あまり買われていない）ことを表します。',
    '',
    '---',
    '',
    '## 画面とAI予想での使い方',
    '',
    '- 予想総括の2列目は、2026年12月6日から **馬眼力指数** に変わりました。',
    '- AI予想では、当落の境目にいる馬どうしを比べるときに、参考として少しだけ使います。',
    '',
    '---',
    '',
    '## ご注意事項',
    '',
    '- 期待数値は過去の似たレースとの比較による参考指標です。馬の能力・騎手・馬場状態・血統などは考慮していません。',
    '- 似たレースが見つからないレースでは、期待数値は出せません。',
    '- 予想が必ず的中することを保証するものではありません。',
    '- 馬券の購入はご自身の判断と責任のもとで行ってください。',
  ];
  */

  /* 詳しい版（〜20261207）：仕組みを詳しく書きすぎていたので、お客様に見せる文を曖昧にした（豊田さん 12/7）。元に戻すときは上を消さずにコメントにして、ここを戻す
  static const List<String> _markdownContent = <String>[
      '## 期待数値とは',
      '',
      '過去の類似レースにおける人気順別の中央値オッズと、現在のオッズを比較した指標です。',
      '',
      '「過去の中央値オッズ ÷ 現在の単勝オッズ」で算出します。',
      '',
      '---',
      '',
      '## 算出方法',
      '',
      '### ① 過去レースの比率パターンを蓄積',
      '',
      '過去レースの確定結果（単勝オッズ）を人気順に並べ、隣り合う人気順間のオッズ比（次 ÷ 前）を計算し、各レースの比率パターンとして保存します。',
      '',
      '> 例）1番人気1.5倍・2番人気2.3倍・3番人気3.0倍のレースの場合',
      '> 2.3÷1.5＝1.53、3.0÷2.3＝1.30 → パターン「1.53 | 1.30」として保存',
      '',
      '### ② 対象レースの比率パターンを計算',
      '',
      '事前に収集・記録されたオッズをもとに、①と同じ方法で比率パターンを算出します。',
      '',
      '### ③ 類似レースの特定',
      '',
      '②で算出した比率パターンを①のデータと照合します。比較は**出走頭数が同じレース同士**のみで行います。',
      '',
      '類似度はRMSE（各要素の差の二乗平均の平方根）をもとに算出し、**類似度70%以上**のレースを類似レースとして採用します。',
      '',
      '### ④ 人気順別の中央値オッズを算出',
      '',
      '③で特定した類似レース群について、人気順ごとに過去の確定単勝オッズを収集し、各人気順の**中央値（メジアン）**を算出します。',
      '',
      'この中央値を「過去の類似レースにおける各人気順の典型的なオッズ」として保存します。',
      '',
      '### ⑤ 期待数値の計算・表示',
      '',
      '```',
      '期待数値 ＝ 類似レースの中央値オッズ ÷ 現在の単勝オッズ',
      '```',
      '',
      // 'この値が高い順に上位馬をピックアップして表示します。',   // 旧（〜12/6）
      // @ANCHOR-20261207-UPSET-EXPLAIN-R24  予想総括の2列目を馬眼力指数に変えた（12/6）・AI予想の最後の1枠の比べ方に使う（12/12）のに合わせた
      'この値は、AI予想で枠の最後の1頭を比べるときの「黄色の数字」として使います（2026年12月12日の予想から）。',
      '',
      '---',
      '',
      '## 期待数値の読み方',
      '',
      '- 値が **1.0より大きい** ほど、過去の同じ人気順の馬と比べて **今回のオッズが低い**（＝いつもの同じ人気より多く買われている）ことを意味します。',
      '- 値が **1.0より小さい** ほど、過去の同じ人気順の馬と比べて **今回のオッズが高い**（＝いつもの同じ人気より買われていない）ことを意味します。',
      '',
      '例）過去の中央値が10倍で今回が5倍なら2.0、今回が20倍なら0.5です。',
      '',
      '---',
      '',
      // 旧（〜12/6）：予想総括で期待数値の上位を強調表示していたときの説明
      // '## 強調表示について',
      // '',
      // '全出走馬の期待数値を表示したうえで、出走頭数に応じた以下の頭数分を上位として強調表示します。',
      // '',
      // '| 出走頭数 | 強調表示頭数 |',
      // '|----------|----------|',
      // '| 8頭以下 | 上位4頭 |',
      // '| 9〜13頭 | 上位5頭 |',
      // '| 14頭以上 | 上位6頭 |',
      // '',
      // '---',
      // '',
      '## 画面とAI予想での使い方',
      '',
      '- 予想総括の2列目は、2026年12月6日から **馬眼力指数** に変わりました。期待数値の上位を強調表示することはしていません。',
      '- AI予想（2026年12月12日から）では、人気帯ごとに「枠の最後の馬」と「すぐ下の次点の馬」を比べるときに、黄色の数字を1割の重みで使います。',
      '- 黄色の数字は、**14〜18頭立ての1〜6番人気は馬眼力指数**、**それ以外の馬は期待数値** です。',
      '',
      '---',
      '',
      '## ご注意事項',
      '',
      '- 期待数値は過去の類似レースとの比較による参考指標です。馬の能力・騎手・馬場状態・血統などは考慮していません。',
      // '- 類似レースが見つからない場合は、この項目は表示されません。',   // 旧（〜12/6）
      '- 類似レースが見つからないレースでは、期待数値は出せません（AI予想の比べ方にも使いません）。',
      '- 予想が必ず的中することを保証するものではありません。',
      '- 馬券の購入はご自身の判断と責任のもとで行ってください。',
    ];
  */

  /// 「期待数値について」の説明画面を組み立てる。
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
          Text('期待数値について', style: TextStyle(color: Colors.white, fontSize: 12)),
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
