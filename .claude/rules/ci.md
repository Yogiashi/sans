---
paths:
  - ".github/workflows/**"
---

# CI

理由：[GitHub のルールセット](../../docs/guides/github-ruleset.md#ci-のジョブを足すとき)

- ジョブを足したら、まとめ役のジョブ `all-checks-passed` の `needs` にも加える
- 言語やアプリごとのジョブは、`needs: changes` と `if: needs.changes.outputs.<名前> == 'true'` で、変更があったときだけ動かす。判定の対象のパスは `.github/scripts/detect-changes.sh` に書く（`on:` にパスのフィルターは書かない）
