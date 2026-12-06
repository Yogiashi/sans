#!/usr/bin/env bash
# コンテナを起動するたびに動く。初回の起動ではホスト鍵がまだないため、
# sshd の Feature による起動が失敗する。ここでホスト鍵を作ってから sshd を起動し直す
set -euo pipefail

hostkey=/etc/ssh/hostkeys/ssh_host_ed25519_key
if ! sudo test -f "${hostkey}"; then
  sudo ssh-keygen -q -t ed25519 -N '' -f "${hostkey}"
fi

# Orca は /etc/machine-id でマシンを見分ける。machine-id はイメージに含まれ、イメージを作り直すと変わるため、
# 名前付きボリュームに保存した値へのリンクにする（#17）。Feature（systemd）が後から作るので、Dockerfile では張れない。
# ボリュームが空なら新しく作る（イメージの値は、同じイメージから作ったコンテナで同じになるため使わない）
saved_machine_id=/var/lib/sans-machine-id/machine-id
if ! sudo test -s "${saved_machine_id}"; then
  tr -d '-' < /proc/sys/kernel/random/uuid | sudo tee "${saved_machine_id}" > /dev/null
  sudo chmod 444 "${saved_machine_id}"
fi
sudo ln -sfn "${saved_machine_id}" /etc/machine-id

sudo /etc/init.d/ssh restart > /dev/null
