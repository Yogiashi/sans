# Git

理由と調べ方：[Git の運用](../../docs/guides/git-workflow.md)

- main に直接コミットしない。PR をマージしない（開発者が行う）
- ブランチ名は `種類/Issue番号-短い説明` にする。種類は feat・fix・refactor・docs・chore のどれか
- コミットは Conventional Commits（`種類(範囲): 件名`）で書く。種類・範囲は英語、件名は日本語（全角30文字前後まで）
- 1コミットには1つの意味のある変更だけを入れる
- 理由が自明でなければ、本文に「なぜ」と採用しなかった案を書く。フッターに `Refs: #Issue番号` を書く
- 「なぜ」は仕様書・Issue・ADR・人との会話を根拠にする。根拠がなければ推測で書かず、人に確認する
- コミット・PR・Issue に根拠を示すときは、公開していない依頼書（`.private/`）ではなく、リポジトリ内の ADR・仕様書・Issue を示す。人との会話で決まったことは、先に ADR か Issue に残してから参照する
- 見直しを頼まれたとき、または機能の進め方の見直しの段階（[ADR-0012](../../docs/adr/0012-feature-workflow.md)）では、見直し役をサブエージェントとして名前で呼ぶ。渡すものは各定義の description のとおり
- 呼ぶ前に、見直し役の定義や対象のファイルを読んで、自分で見直しを始めない（理由：[ADR-0012](../../docs/adr/0012-feature-workflow.md)）。見直し役の結果はそのまま伝え、自分の考えを足すときは、見直し役の結果と分けて書く
- 見直し役を呼ぶとき、そのときの木のハッシュ（`git rev-parse HEAD^{tree}`）を会話に書いておく。見直しのあとに何かを変えたかを、`/pr-description` が見分けるため（autosquash でまとめても、中身が同じなら木のハッシュは変わらない）
- Issue の本文は、作る前に doc-reviewer に見せる。返ってきた Issue・PR の番号と外部の URL は、`gh` などで確かめる（[ADR-0012](../../docs/adr/0012-feature-workflow.md)）
- レビューの指摘への修正は `git commit --fixup` で作り、`git rebase --autosquash`（非対話）で元のコミットにまとめる
- PR は1つのまとまった変更にする。説明は `.github/pull_request_template.md` に沿って、`/pr-description` で作る。PR のタイトルも Conventional Commits にする
- 本体のコードが400行を超える PR（CI の pr-size のジョブが警告する）は、PR の説明に分けなかった理由を書く
