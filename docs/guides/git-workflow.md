# Git の運用

ルールそのものは [.claude/rules/git.md](../../.claude/rules/git.md) にある。このガイドには、ルールの理由と、履歴の調べ方を書く。

## ルールの理由

### マージコミットでマージする
[ADR-0002](../adr/0002-use-merge-commits.md) を参照。PR 単位で元に戻せることと、コミット単位で原因を追えることを両立するため。

### 1コミットに1つの意味のある変更だけを入れる／レビューの修正を元のコミットにまとめる
マージコミット方式では、PR の中のコミットがそのまま main に残る（[ADR-0002](../adr/0002-use-merge-commits.md)）。
「レビューの指摘を直す」のようなコミットが残ると、`git bisect` や `git blame` でたどり着いたコミットから、変更の意味と理由が分からなくなる。
そのため、修正は `git commit --fixup=<元のコミット>` で作り、マージ前に `git rebase -i --autosquash` を非対話で実行してまとめる（例：`GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash main`）。

### 理由をそれぞれの正本に書く
PR 全体の目的は PR の説明（＝マージコミット）に、個々の変更の理由はコミットの本文に書き、互いに書き写さない（[書き分けのルール](writing-rules.md)）。

### PR を小さくする
大きな PR は、レビューで見落としが増え、元に戻すときの影響も大きいため。
本体のコードが400行を超えたら CI で警告する（止めない）。何を数えるかと、その理由は [ADR-0009](../adr/0009-duplication-and-pr-size-checks.md) にある。最初の骨組みのように分けにくいものは、PR の説明に理由を書けば例外にする。
参考：[Small CLs（Google）](https://google.github.io/eng-practices/review/developer/small-cls.html)、[Best practices for code review（SmartBear）](https://smartbear.com/learn/code-review/best-practices-for-peer-code-review/)

### GitHub Flow（main と短命のブランチ）にする
main から作業ブランチを切って PR で戻すだけのシンプルな流れで、main を常にデプロイできる状態に保てるため。
git-flow のような複数の長期ブランチは、この規模では手間に見合わない。

### ブランチ名に Issue 番号を入れる
ブランチから Issue（作業の目的）をたどれるようにするため。

### ブランチの種類を feat・fix・refactor・docs・chore の5つにする
最小限から始め、必要になったら増やす方針のため。
`ci` や `test` は変更の種類ではなく変更の対象なので、ブランチの種類にはせず、コミットの範囲（scope）で表す（例：`chore(ci): ...`）。

### Conventional Commits の種類・範囲は英語、件名は日本語にする
ツール（Dependabot など）との相性と、日本語で読みやすい件名を両立するため。
Dependabot の件名は英語になる（日本語で書けないため）。例外として認める（[ADR-0008](../adr/0008-dependency-updates.md)）。

### 根拠には、公開していない資料ではなく、リポジトリ内の ADR・仕様書・Issue を示す
公開していない資料は、ほかの人や別の環境の AI が読めず、根拠をたどれないため。

## 履歴の調べ方

マージコミット方式では履歴が直線にならないので、PR 単位で見るときは `--first-parent` を付ける。

| やりたいこと | コマンド |
|---|---|
| main に入った PR の一覧を見る | `git log --first-parent --oneline main` |
| ある PR の中のコミットを見る | `git log --oneline <マージコミット>^1..<マージコミット>^2` |
| どの PR で壊れたかを探す | `git bisect start --first-parent` |
| PR の中のどのコミットで壊れたかを探す | 上で見つけたマージコミットの中で、ふつうに `git bisect` する |
| PR 全体を取り消す | `git revert -m 1 <マージコミット>` |
| ある行を変えたコミットと理由を見る | `git blame <ファイル>` → `git show <コミット>` |
