# ドキュメント

理由と役割分担：[書き分けのルール](../../docs/guides/writing-rules.md)

- 書く前に、書き分けのルールで正本を確かめる。同じ内容を2か所に書かない
- 仕様書は `docs/specs/NNN-kebab-case/spec.md` に、`docs/specs/000-template/spec.md` から `/spec` で作る
- 複数の機能にまたがる設計判断は `docs/adr/NNNN-kebab-case.md` に、`docs/adr/0000-template.md` から作る。出す前（コミットの前）に doc-reviewer に見せる（[ADR-0012](../../docs/adr/0012-feature-workflow.md)）
- 作ったもので README.md の内容（技術スタック・環境構築・ディレクトリ構成）が変わるなら、同じ PR で README.md を直す
