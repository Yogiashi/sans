---
paths:
  - ".github/workflows/**"
---

# CI

理由：[GitHub のルールセット](../../docs/guides/github-ruleset.md#ci-のジョブを足すとき)

- ジョブを足したら、まとめ役のジョブ `all-checks-passed` の `needs` にも加える
