# uv の版は apps/api/Dockerfile と同じにする（CI の images のジョブで確かめる）。
# COPY --from=<イメージ> ではなく段階にするのは、Dependabot が FROM の版と digest を上げられるため（ADR-0008）
FROM ghcr.io/astral-sh/uv:0.13.13@sha256:b22461f453ec935bce4a4c3f81f6a0b108868936a28d19ba268187a561bb27af AS uv

# 作り直すたびに中身が変わらないよう、digest で固定する。上げるのは Dependabot（ADR-0008）
FROM mcr.microsoft.com/devcontainers/base:trixie@sha256:41ff7ce12ec45f2704f27a6e091831186ad922ec8112e6339425bfefdf5a70f9

COPY --from=uv /uv /uvx /usr/local/bin/

# Orca のリモートのターミナル（node-pty）は、Linux ではソースからビルドされるため C++ コンパイラが要る
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential \
    && rm -rf /var/lib/apt/lists/*

COPY sshd_config.d/sans.conf /etc/ssh/sshd_config.d/sans.conf

# 名前付きボリュームは、初回にマウント先のフォルダの所有者を引き継ぐ。先に vscode の所有で作っておく
RUN install -d -o vscode -g vscode \
        /home/vscode/.config \
        /home/vscode/.cache \
        /home/vscode/.local \
        /home/vscode/.local/share \
        /home/vscode/.claude \
        /home/vscode/.config/gh \
        /home/vscode/.config/git \
        /home/vscode/orca \
        /home/vscode/.cache/uv \
        /home/vscode/.cache/prek \
        /home/vscode/.cache/ms-playwright \
    && install -d -m 700 -o vscode -g vscode /home/vscode/.ssh /home/vscode/.orca /home/vscode/.orca-remote \
    && install -d -m 755 /etc/ssh/hostkeys /var/lib/sans-machine-id

# Claude Code は ~/.claude.json にアカウントやプロジェクトの設定を書く。ホームの直下はボリュームの外なので、
# ボリュームの中のファイルへのリンクにする。環境変数（CLAUDE_CONFIG_DIR）は SSH から起動したプロセスに渡らないため使わない（#20）
RUN ln -s /home/vscode/.claude/.claude.json /home/vscode/.claude.json \
    && chown -h vscode:vscode /home/vscode/.claude.json
