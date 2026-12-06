#!/usr/bin/env bash
# イメージのビルドのときに動く。コンテナの起動のたびに動かすスクリプトを置くだけ
set -euo pipefail

install -m 755 "$(dirname "$0")/init.sh" /usr/local/share/sans-machine-id-init.sh
