#!/bin/zsh
set -eu
cd "${0:A:h:h}"
export HOME=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/scroll-test.XXXXXXXX")
export CODEX_HOME="$HOME/.codex"
/bin/mkdir -p "$CODEX_HOME" "$HOME/.Trash"
echo "临时测试目录 $HOME"
/usr/bin/swiftc -module-cache-path "${TMPDIR:-/tmp}/scroll-swift-cache" Source/Policy.swift Tests/StateTests.swift -o "$HOME/tests"
"$HOME/tests"
./install.command
cli='/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex'
/usr/bin/python3 Tests/hooks.py "$cli"
cached="$CODEX_HOME/plugins/cache/local-scroll-tools/codex-scroll-lock/1.2.0"
test -x "$cached/bin/scroll-lock"
/usr/bin/cmp Plugins/codex-scroll-lock/bin/scroll-lock "$cached/bin/scroll-lock"
/usr/bin/codesign --verify "$cached/bin/scroll-lock"
./uninstall.command
test ! -e "$cached"
test ! -e "$HOME/Library/Application Support/CodexScrollLock"
if /usr/bin/grep -q 'local-scroll-tools' "$CODEX_HOME/config.toml"; then exit 1; fi
echo '隔离环境的安装、钩子注册、缓存校验和卸载测试全部通过。'
