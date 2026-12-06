FROM mcr.microsoft.com/devcontainers/base:trixie

COPY --from=ghcr.io/astral-sh/uv:0.13.13 /uv /uvx /usr/local/bin/

# 名前付きボリュームは、初回にマウント先のフォルダの所有者を引き継ぐ。先に vscode の所有で作っておく
RUN install -d -o vscode -g vscode \
        /home/vscode/.config \
        /home/vscode/.cache \
        /home/vscode/.local \
        /home/vscode/.local/share \
        /home/vscode/.claude \
        /home/vscode/.config/gh \
        /home/vscode/.config/git \
        /home/vscode/.cache/uv
