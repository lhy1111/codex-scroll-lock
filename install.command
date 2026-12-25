#!/bin/zsh
set -eu
umask 077
if [[ "$(/usr/bin/uname -m)" != arm64 ]] && ! /usr/bin/arch -arm64 /usr/bin/true 2>/dev/null; then
    echo '这个分享包仅支持 Apple 芯片的 Mac。'
    exit 1
fi
mac_version=$(/usr/bin/sw_vers -productVersion)
if (( ${mac_version%%.*} < 13 )); then
    echo '分享包中的程序需要 macOS 13 或更新版本。'
    exit 1
fi
cd "${0:A:h}"
cli='/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex'
if [[ ! -x "$cli" && -x "$HOME$cli" ]]; then cli="$HOME$cli"; fi
if [[ ! -x "$cli" ]]; then cli=$(command -v codex || true); fi
if [[ ! -x "$cli" ]]; then
    echo '没有找到 Codex 命令行工具。请确认本机安装了支持 Codex 的 ChatGPT 桌面应用。'
    exit 1
fi
dest="$HOME/Library/Application Support/CodexScrollLock"
plugin=Plugins/codex-scroll-lock
name=codex-scroll-lock@local-scroll-tools
if [[ ! -x "$plugin/bin/scroll-lock" ]]; then ./build.command; fi
/usr/bin/codesign --verify "$plugin/bin/scroll-lock"
if [[ -L "$dest" || -L "$dest/Plugins" || -L "$dest/$plugin" ]]; then
    echo '安装目录含有符号链接，已停止。'; exit 1
fi
if [[ -e "$dest" ]]; then
    if [[ ! -f "$dest/.scroll-lock-local" || "$(<"$dest/.scroll-lock-local")" != "$name" ]] ||
       ! /usr/bin/cmp -s .agents/plugins/marketplace.json "$dest/.agents/plugins/marketplace.json"; then
        echo '此位置不属于本插件或插件源已被改动，已停止。'; exit 1
    fi
    if ! /usr/bin/diff -qr "$plugin" "$dest/$plugin" >/dev/null; then
        old=$(/usr/bin/plutil -extract version raw -o - "$dest/$plugin/.codex-plugin/plugin.json")
        if [[ "$old" != 1.0.0 && "$old" != 1.1.0 ]]; then echo "已有不同安装内容，请先使用卸载脚本。"; exit 1; fi
        backup=$(/usr/bin/mktemp -d "$dest/.backup-${old}.XXXXXXXX")
        /usr/bin/ditto "$plugin" "$backup/new"
        /bin/mv "$dest/$plugin" "$backup/old"
        if ! /bin/mv "$backup/new" "$dest/$plugin" || ! "$cli" plugin add "$name"; then
            if [[ -e "$dest/$plugin" ]]; then /bin/mv "$dest/$plugin" "$backup/failed"; fi
            /bin/mv "$backup/old" "$dest/$plugin"
            "$cli" plugin add "$name"
            echo '升级失败，已还原旧版插件。'; exit 1
        fi
        echo "旧版文件保存在 $backup/old"
    else
        "$cli" plugin marketplace add "$dest"
        "$cli" plugin add "$name"
    fi
else
    /bin/mkdir -p "$dest"
    echo "$name" > "$dest/.scroll-lock-local"
    /usr/bin/ditto .agents "$dest/.agents"
    /usr/bin/ditto Plugins "$dest/Plugins"
    "$cli" plugin marketplace add "$dest"
    "$cli" plugin add "$name"
fi
"$cli" plugin list --marketplace local-scroll-tools
echo '请在设置 → 钩子中检查 Codex 阅读锁的 UserPromptSubmit，只信任这一项。未显示时请重新加载钩子或重启桌面应用。'
