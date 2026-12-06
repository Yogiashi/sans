#!/usr/bin/env bash
# コンテナを起動するたびに動く。初回の起動ではホスト鍵がまだないため、
# sshd の Feature による起動が失敗する。ここでホスト鍵を作ってから sshd を起動し直す
set -euo pipefail

hostkey=/etc/ssh/hostkeys/ssh_host_ed25519_key
if ! sudo test -f "${hostkey}"; then
  sudo ssh-keygen -q -t ed25519 -N '' -f "${hostkey}"
fi

sudo /etc/init.d/ssh restart > /dev/null
