#!/bin/zsh
set -eu
cli='/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex'
if [[ ! -x "$cli" && -x "$HOME$cli" ]]; then cli="$HOME$cli"; fi
if [[ ! -x "$cli" ]]; then cli=$(command -v codex || true); fi
if [[ ! -x "$cli" ]]; then
    echo '没有找到 Codex 命令行工具。请确认本机安装了支持 Codex 的 ChatGPT 桌面应用。'
    exit 1
fi
dest="$HOME/Library/Application Support/CodexScrollLock"
if [[ -L "$dest" || ! -f "$dest/.scroll-lock-local" || "$(<"$dest/.scroll-lock-local")" != "codex-scroll-lock@local-scroll-tools" ]]; then
    echo '没有找到本脚本创建的阅读锁安装目录。'; exit 1
fi
"$cli" plugin remove codex-scroll-lock@local-scroll-tools
"$cli" plugin marketplace remove local-scroll-tools
trash="$HOME/.Trash/CodexScrollLock-$(/bin/date +%Y%m%d-%H%M%S)"
if [[ -d "$HOME/.Trash" && ! -e "$trash" ]] && /bin/mv "$dest" "$trash"; then
    echo '安装副本已移入废纸篓。'
else
    echo "插件已注销，未启用的安装副本保留在 $dest"
fi
echo '已卸载 Codex 阅读锁，项目源码保留。请重启桌面应用。'
