# Codex Scroll Lock

[简体中文](README.zh-CN.md) · [Download for Mac](https://github.com/lhy1111/codex-scroll-lock/releases/latest) · [Changelog](CHANGELOG.md)

Read a long Codex answer from the beginning while the rest streams in. This community plugin pauses auto-scroll, moves your question toward the top as space opens up, and lets you take over with a click or scroll.

![Illustration of the same answer streaming in two windows. With Scroll Lock the question and opening lines stay visible.](docs/scroll-lock.gif)

*Illustration with a sample conversation. Short answers may leave the question lower in the window.*

## Install

For **Apple silicon Macs** running local Codex conversations in the ChatGPT desktop app. The helper targets macOS 13 or later. Installation was tested on macOS 26 with the desktop app's bundled Codex CLI. The interface detector supports English and Chinese controls. Regular Chat is skipped.

If you have Git and a recent `codex` command with plugin support, run this line in Terminal.

```sh
codex plugin marketplace add lhy1111/codex-scroll-lock && codex plugin add codex-scroll-lock@local-scroll-tools
```

**Prefer a ZIP?** Download `CodexScrollLock-1.2.0-Mac.zip` from [Releases](https://github.com/lhy1111/codex-scroll-lock/releases/latest), extract the entire folder, review the scripts and run `install.command`. Pick one install method. Both use the same marketplace name.

### Enable it once per Mac

1. Open **Settings → Hooks** in the desktop app. Reload hooks or restart the app if needed.
2. Find **Codex Scroll Lock / Codex 阅读锁** under plugins. Review the [UserPromptSubmit hook](Plugins/codex-scroll-lock/hooks/hooks.json) ending in `--hold-codex`. Trust just that hook if you approve. An update can require another review.
3. The helper needs macOS Accessibility and permission to post scroll events. If prompted, check the requesting app under **System Settings → Privacy & Security → Accessibility**. Only grant access to software you trust. The helper is ad hoc signed and has not been notarized by Apple.

### Try it

In a local Codex conversation, ask for a long answer and keep the window in front. Leave the mouse and trackpad alone for the first few seconds. After a small upward scroll, the question can move toward the header in steps. Once it arrives, the opening lines should stay visible. Scroll, click, or switch apps to take control. Use the down arrow in the conversation to follow the newest output.

## How it works

The asynchronous hook discards its input before starting the [Swift helper](Source/main.swift). The helper checks the frontmost window and the Codex-specific transcript layout, then measures the question bubble and the available space. The [positioning rules](Source/Policy.swift) limit movement to the question's distance from the header and keep a measured 36-point gap from the bottom when advancing. The helper exits after positioning or after about 9½ minutes at most.

It uses accessibility roles, layout, button labels and system click and scroll counts. It does not read message text, record keystrokes, send data over the network, or patch the desktop application. When Codex provides a plugin data directory, the helper overwrites a single line in `$PLUGIN_DATA/last-status.txt`.

**Limitations.** The desktop app can change its layout between versions. If the helper cannot confirm the Codex layout, it skips the window. It cannot add blank space below short answers. The mobile app, web client, terminal UI, Windows, Intel Macs and remote sessions are outside the tested scope.

## Update or remove

For the GitHub install, refresh the marketplace, reinstall the plugin and check hook trust again.

```sh
codex plugin marketplace upgrade local-scroll-tools && codex plugin add codex-scroll-lock@local-scroll-tools
```

To disable it temporarily, turn off the hook in Settings. To uninstall the GitHub version, run the following line. Remove the marketplace only if you no longer use it.

```sh
codex plugin remove codex-scroll-lock@local-scroll-tools && codex plugin marketplace remove local-scroll-tools
```

For a ZIP install, run the included `uninstall.command`. It unregisters the plugin and its dedicated marketplace and tries to move its installation folder to the Trash.

## Build and test

With Xcode Command Line Tools installed, run `./build.command` to rebuild the arm64 helper. Run `./Tests/test.command` to check layout recognition, simulated streaming and an isolated install/uninstall cycle with the bundled Codex CLI. The tests do not automatically trust hooks or simulate a real desktop conversation.

[MIT License](LICENSE) · Independent project, unaffiliated with OpenAI.
