#!/usr/bin/env bash
# コンテナを起動するたびに、root で動く（この Feature の entrypoint）。
# Orca は /etc/machine-id でマシンを見分ける。machine-id はイメージに含まれ、イメージを作り直すと変わるため、
# 名前付きボリュームに保存した値へのリンクにする（#17）。
# Orca は作り直した直後に自動でつなぎ直すので、SSH サーバーより先に張る。devcontainer.json の
# overrideFeatureInstallOrder でこの Feature を sshd の Feature より先にし、entrypoint もその順で動かす。
# ボリュームが空なら新しく作る（イメージの値は、同じイメージから作ったコンテナで同じになるため使わない）
set -euo pipefail

saved_machine_id=/var/lib/sans-machine-id/machine-id
if [ ! -s "${saved_machine_id}" ]; then
  tr -d '-' < /proc/sys/kernel/random/uuid > "${saved_machine_id}"
  chmod 444 "${saved_machine_id}"
fi
ln -sfn "${saved_machine_id}" /etc/machine-id
