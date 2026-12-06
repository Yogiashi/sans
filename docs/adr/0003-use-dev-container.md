# ADR-0003: Dev Container を標準の開発環境にする

- 状態：採用
- 日付：2026-12-06
- 関連：#9、[環境構築](../guides/setup.md)、[Orca から SSH でつなぐ](../guides/orca-ssh.md)

## 背景
- 開発する PC は Windows（WSL2）と Mac の両方で、チームに持ち込むことも前提にしている
- AI（Claude Code）が自分でテストを回して完了を確かめるには、人と AI が同じ道具・同じバージョンで動く環境が要る
- Claude Code を許可確認なしで動かす（`--dangerously-skip-permissions`）場合は、PC 本体から切り離された場所で動かしたい

## 決定
- 開発環境は Dev Container を標準にする。clone して Dev Container で開けば、追加の手作業なしでテストと開発サーバーが動く状態を目指す
- 起動は devcontainer CLI で行う。エディタは Orca を SSH で接続して使う。VS Code は任意
- DB（PostgreSQL）はルートの `compose.yaml` で定義し、Dev Container はそれを `include` して同じネットワークで動かす
- ツールのバージョンの正本は `.python-version` と `package.json` にし、Dev Container はそこから読む
- PC の `~/.ssh` やクラウドの認証ファイルはコンテナにマウントしない
- 許可確認を省略して Claude Code を動かすのは、Dev Container の中だけにする

## 理由
- Windows と Mac の違い（パス、改行、ツールの入れ方）をコンテナの中に閉じ込められる
- 人と AI が同じ環境で同じコマンドを実行でき、AI が自分で結果を確かめられる
- 許可確認を省略した Claude Code が触れる範囲を、コンテナの中とワークスペースに限れる

## 検討した他の案

| 案 | 結果 | 理由 |
|---|---|---|
| PC 本体（WSL2・Mac）で、Claude Code の組み込みのサンドボックスと auto モードを使う | 不採用（予備の案） | OS ごとの差が残る。Orca から Dev Container につなげない場合の予備の案として残す（#13） |
| 開発用コンテナに Docker のソケットを渡し、コンテナの中から DB を起動する | 不採用 | コンテナの中から PC の Docker を root の権限で操作できてしまう |
| VS Code で Dev Container を開くことを標準にする | 不採用 | エディタは Orca を使うため。VS Code は任意の手順として残す |

## 影響
- 開発する PC に Docker と devcontainer CLI が要る。会社で使う場合は Docker Desktop のライセンスの確認が要る
- 初回のビルドに時間がかかる
- コンテナには、ツールを入れるための Node（Feature が入れる）と、プロジェクトの Node（pnpm が入れる）の2つが入る（[環境構築](../guides/setup.md)）
- コンテナの中に置いた認証情報（Claude Code・GitHub）は、許可確認を省略して動く Claude Code から読める。GitHub の認証は、このリポジトリだけに権限を絞ったトークンにする。外向きの通信の制限は #11 で検討する
