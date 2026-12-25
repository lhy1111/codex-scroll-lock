# Codex 阅读锁

[English](README.md) · [下载 Mac 版](https://github.com/lhy1111/codex-scroll-lock/releases/latest) · [更新记录](CHANGELOG.md)

在 Codex 生成长回答时，从第一行开始读。插件先暂停跟随，再随着可用空间增加，将本轮问题移到标题栏下方。随时点击或滚动即可接管，普通 Chat 保持原样。

![左侧自动跟随新内容，右侧保留问题和回答开头的示意动图](docs/scroll-lock.gif)

*动图使用虚构的示例对话。短回答下方可能没有足够空间将问题移到顶部。*

## 安装

适用于 **Apple 芯片 Mac** 上的 ChatGPT 桌面应用内的本地 Codex 会话，适配中文和英文控件。辅助程序的最低编译目标为 macOS 13，已在 macOS 26 上验证安装与卸载。

如果已安装 Git 和支持插件管理的 Codex CLI，在终端执行下面一行即可。

```sh
codex plugin marketplace add lhy1111/codex-scroll-lock && codex plugin add codex-scroll-lock@local-scroll-tools
```

**也可以下载安装包。** 从 [Releases](https://github.com/lhy1111/codex-scroll-lock/releases/latest) 下载 `CodexScrollLock-1.2.0-Mac.zip`，完整解压，检查脚本后运行 `install.command`。两种方式使用相同的插件源名称，任选一种即可。

## 首次启用

1. 在桌面应用中打开 **设置 → 钩子 → 来自插件**。如果列表还没更新，点击「重新加载钩子」或重启应用。
2. 找到 **Codex 阅读锁**，检查 [UserPromptSubmit 钩子](Plugins/codex-scroll-lock/hooks/hooks.json) 的命令以 `--hold-codex` 结尾，确认后只对这一项点「信任」。更新后可能需要重新审核。
3. 插件需要 macOS 辅助功能和发送滚动事件的权限。如有提示，请在 **系统设置 → 隐私与安全性 → 辅助功能** 核对请求方，只授权你信任的软件。辅助程序采用临时签名，未经 Apple 公证。

## 使用

在前台的本地 Codex 会话中发送一个会引出长回答的问题。先别点击或滚动。页面会先轻微上滚，再分几次将问题移到标题栏下方。到位后，后续内容在下方生成。手动滚动、点击或切换应用会交还控制权。想继续跟随最新内容时，点击会话中的向下箭头。

## 原理与隐私

异步钩子丢弃原始输入后才会启动 [Swift 辅助程序](Source/main.swift)。程序检查前台窗口和 Codex 专用布局，测量问题气泡的位置。[定位规则](Source/Policy.swift) 限制自动移动的总距离，并在每次向下滚动时按测量值留出至少 36 点的底部间距。完成定位后退出，最长观察约 9 分半钟。

程序使用控件类型、布局、按钮标签和系统点击、滚轮计数。它不读取消息正文，不记录按键，不联网，也不修改桌面应用文件。若 Codex 提供插件数据目录，程序会覆盖写入 `$PLUGIN_DATA/last-status.txt`，只保留最近一次状态。

桌面应用升级可能改变布局。无法确认当前界面属于 Codex 时，程序会跳过操作。未验证网页、移动端、终端界面、Windows、Intel Mac 或远程会话。

## 更新与卸载

通过 GitHub 安装的用户可以执行下面一行更新，随后核对钩子信任状态。

```sh
codex plugin marketplace upgrade local-scroll-tools && codex plugin add codex-scroll-lock@local-scroll-tools
```

临时停用可在设置中关闭钩子。卸载 GitHub 版本并移除专用插件源可执行以下命令。若还在使用该源，请保留它。

```sh
codex plugin remove codex-scroll-lock@local-scroll-tools && codex plugin marketplace remove local-scroll-tools
```

通过 ZIP 安装的用户请运行随附的 `uninstall.command`。脚本会注销插件和专用插件源，并尝试将安装副本移入废纸篓。

## 编译与测试

安装 Xcode 命令行工具后，可用 `./build.command` 重新编译 arm64 辅助程序。运行 `./Tests/test.command`，可验证布局识别、模拟长回复和隔离环境中的安装与卸载。测试不会自动信任钩子，也不代替真实桌面会话测试。

[MIT 许可证](LICENSE) · 独立社区项目，与 OpenAI 无隶属关系。
