#!/bin/zsh
set -eu
cd "${0:A:h}"
/usr/bin/swiftc -target arm64-apple-macosx13.0 -O -module-cache-path "${TMPDIR:-/tmp}/scroll-swift-cache" Source/Policy.swift Source/main.swift -o Plugins/codex-scroll-lock/bin/scroll-lock
/usr/bin/codesign --verify Plugins/codex-scroll-lock/bin/scroll-lock
echo '已构建 Codex 阅读锁。'
