import AppKit
import ApplicationServices

// The hook discards stdin before launching this executable. Never use AXValue,
// AXTitle or selected text. Inspect only geometry, roles, classes and the label
// of a composer control. There is no network access, keyboard listener or event history.
let probe = CommandLine.arguments.dropFirst().elementsEqual(["--probe"])
let submitted = CommandLine.arguments.dropFirst().elementsEqual(["--hold-codex"])
guard probe || submitted else { print("Usage: scroll-lock --probe | --hold-codex"); exit(64) }
func report(_ s: String) {
    #if TRACE
    print(s)
    #else
    if probe { print(s) }
    #endif
}
func finish(_ s: String) -> Never { status(s); exit(0) }

func get(_ el: AXUIElement, _ key: String) -> CFTypeRef? {
    var obj: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, key as CFString, &obj) == .success else { return nil }
    return obj
}
func element(_ el: AXUIElement, _ key: String) -> AXUIElement? {
    guard let v = get(el, key), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
    return (v as! AXUIElement)
}
func frame(_ el: AXUIElement) -> CGRect? {
    var p = CGPoint.zero, s = CGSize.zero
    guard let a = get(el, "AXPosition"), let b = get(el, "AXSize"),
          CFGetTypeID(a) == AXValueGetTypeID(), CFGetTypeID(b) == AXValueGetTypeID(),
          AXValueGetValue(a as! AXValue, .cgPoint, &p),
          AXValueGetValue(b as! AXValue, .cgSize, &s), s.width > 0, s.height > 0 else { return nil }
    return CGRect(origin: p, size: s)
}
func children(_ el: AXUIElement) -> [AXUIElement] {
    get(el, "AXChildren") as? [AXUIElement] ?? []
}
func css(_ el: AXUIElement) -> [String] {
    get(el, "AXDOMClassList") as? [String] ?? []
}
func role(_ el: AXUIElement) -> String { get(el, "AXRole") as? String ?? "" }
func isThread(_ el: AXUIElement) -> Bool {
    let names = css(el)
    return names.contains("thread-scroll-container") && names.contains("peer/transcript")
}
func enclosingThread(_ start: AXUIElement?, safeHit: Bool) -> AXUIElement? {
    var cur = start
    for _ in 0..<28 {
        guard let el = cur else { return nil }
        if isThread(el) { return el }
        if safeHit {
            let classes = css(el)
            if ["AXTextArea", "AXTextField", "AXScrollArea", "AXWebArea", "AXDialog"].contains(role(el)) ||
               classes.contains(where: { $0.hasPrefix("footer-") || $0.hasPrefix("overflow-y-") ||
                    $0.contains("overscroll-") || $0 == "overflow-auto" }) { return nil }
        }
        cur = element(el, "AXParent")
    }
    return nil
}

// A new thread can briefly leave focus on the window instead of the composer.
// In that case require exactly one visible transcript. Never walk into the
// transcript itself, links, editable fields or nested web pages.
func uniqueThread(in window: AXUIElement) -> AXUIElement? {
    var budget = 650
    var roots: [AXUIElement] = []
    func visit(_ el: AXUIElement, _ depth: Int) {
        guard depth < 36, budget > 0, roots.count < 2 else { return }
        budget -= 1
        if isThread(el) {
            if let bounds = frame(el), bounds.width > 170 && bounds.height > 130 { roots.append(el) }
            return
        }
        let kind = role(el)
        if ["AXButton", "AXStaticText", "AXLink", "AXTextArea", "AXTextField", "AXList", "AXOutline", "AXTable"].contains(kind) { return }
        if kind == "AXWebArea" && depth > 12 { return }
        for child in children(el) { visit(child, depth + 1) }
    }
    visit(window, 0)
    return budget > 0 && roots.count == 1 ? roots.first : nil
}
let stopLabels: Set<String> = ["停止", "停止生成", "停止回复", "停止回覆", "停止响应", "停止回應",
                               "停止回答", "Stop", "Stop generating", "Stop response", "Stop streaming"]
func isStop(_ el: AXUIElement) -> Bool {
    role(el) == "AXButton" && stopLabels.contains(get(el, "AXDescription") as? String ?? "")
}
func stopControl(_ el: AXUIElement, budget: inout Int, depth: Int = 0) -> AXUIElement? {
    guard depth < 15, budget > 0 else { return nil }
    budget -= 1
    if isStop(el) { return el }
    guard ["AXGroup", "AXToolbar", "AXSection", "AXGenericContainer"].contains(role(el)) else { return nil }
    for c in children(el).reversed() {
        if let stop = stopControl(c, budget: &budget, depth: depth + 1) { return stop }
    }
    return nil
}
struct Pane {
    let root, body, footer, codex: AXUIElement
    init?(_ root: AXUIElement) {
        let parts = children(root)
        guard let body = parts.first(where: { css($0).contains { $0.hasPrefix("transcriptContent-") } }),
              let footer = parts.first(where: { css($0).contains { $0.hasPrefix("footer-") } })
            else { return nil }
        let views = children(body).filter { isCodexTranscript(css($0)) }
        guard views.count == 1, let codex = views.first else { return nil }
        self.codex = codex
        self.root = root
        self.body = body
        self.footer = footer
    }
    func stillCodex() -> Bool {
        guard isCodexTranscript(css(codex)),
              let currentBody = element(codex, "AXParent"), CFEqual(currentBody, body),
              let currentRoot = element(body, "AXParent"), CFEqual(currentRoot, root) else { return false }
        return isThread(root)
    }

    // Chromium on macOS can clip all offscreen frames to the top edge.
    // In that case the transcript itself reports a zero scroll offset.
    // Walk down the leading content branch only, never the full transcript.
    func clippedAtTop(_ top: CGFloat) -> Bool {
        var node = body
        for _ in 0..<9 {
            guard let first = children(node).first, let rect = frame(first),
                  rect.minY <= top + 1 else { return false }
            let names = css(first)
            if rect.height <= 1.5 || names.contains("bg-user-message") ||
                names.contains("markdown-prose-text") { return true }
            node = first
        }
        return false
    }
    func measure() -> Layout? {
        guard let a = frame(root), let b = frame(body), let c = frame(footer) else { return nil }
        return Layout(viewport: a, transcript: b, composer: c, firstEntryClipped: clippedAtTop(a.minY))
    }
    // Read only the tail of the layout. In this renderer attachment tiles
    // precede the user bubble, so the text bubble is the intended anchor.
    func latestQuestion() -> AXUIElement? {
        var budget = 125
        var boundary = false
        let right = frame(body)?.maxX ?? 0
        func search(_ node: AXUIElement, depth: Int) -> AXUIElement? {
            var count: CFIndex = 0
            var tail: CFArray?
            guard depth <= 6, budget > 0,
                  AXUIElementGetAttributeValueCount(node, "AXChildren" as CFString, &count) == .success,
                  count > 0,
                  AXUIElementCopyAttributeValues(node, "AXChildren" as CFString, max(0, count - 96),
                                                 min(96, count), &tail) == .success,
                  let items = tail as? [AXUIElement] else { return nil }
            for item in items.reversed() {
                guard budget > 0, !boundary else { return nil }
                budget -= 1
                let kind = role(item)
                if kind == "AXHeading", let r = frame(item), r.minX > right - 45 {
                    // A right-aligned user heading without a text bubble means
                    // attachment-only input. Don't align an earlier question.
                    boundary = true
                    return nil
                }
                guard kind == "AXGroup" else { continue }
                let names = css(item)
                if names.contains("bg-user-message") && names.contains("text-user-message") { return item }
                if names.contains("markdown-prose-text") || names.contains("group/activity-header") { continue }
                if (items.count < 5 || names.contains("shrink-0") || names.contains("flex-col")),
                   let match = search(item, depth: depth + 1) { return match }
            }
            return nil
        }
        return search(codex, depth: 0)
    }
    func hit(_ point: CGPoint, pid: pid_t) -> Bool {
        var obj: AXUIElement?, owner: pid_t = 0
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &obj) == .success,
              let target = obj, AXUIElementGetPid(target, &owner) == .success, owner == pid,
              let ancestor = enclosingThread(target, safeHit: true) else { return false }
        return CFEqual(ancestor, root)
    }
}

// Keep one fixed status only in the plugin's own data directory. No transcript,
// timestamps, window information, position history or input events are stored.
func status(_ value: String) {
    report(value)
    guard submitted, let dir = ProcessInfo.processInfo.environment["PLUGIN_DATA"],
          dir.hasPrefix("/"), dir != "/" else { return }
    let base = URL(fileURLWithPath: dir, isDirectory: true)
    try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true,
                                              attributes: [.posixPermissions: 0o700])
    try? value.write(to: base.appendingPathComponent("last-status.txt"), atomically: true, encoding: .utf8)
}

guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex").first else {
    finish("未找到 ChatGPT 桌面应用。")
}
let pid = app.processIdentifier
let process = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(process, 0.22)
let trusted = AXIsProcessTrusted() && CGPreflightPostEventAccess()
report("辅助功能及滚动事件权限 \(trusted) · 应用在前台 \(app.isActive)")
guard trusted else { status("辅助功能或滚动事件权限不足"); exit(0) }
guard probe || app.isActive else { status("桌面应用不在前台"); exit(0) }
guard let window = element(process, "AXFocusedWindow") ?? (probe ? children(process).first(where: { role($0) == "AXWindow" }) : nil) else {
    finish("没有可用窗口。")
}
func inFront() -> Bool {
    guard !app.isTerminated, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
          let active = element(process, "AXFocusedWindow") else { return false }
    return CFEqual(window, active)
}
func focusedThread() -> AXUIElement? {
    enclosingThread(element(process, "AXFocusedUIElement"), safeHit: false)
}
// Counters only. No input taps or keyboard monitoring. A click or wheel
// movement means that the reader has taken control of this turn.
func wheelCount() -> UInt32 {
    CGEventSource.counterForEventType(.combinedSessionState, eventType: .scrollWheel)
}
func clickCount() -> UInt32 {
    CGEventSource.counterForEventType(.combinedSessionState, eventType: .leftMouseDown)
}
func perform() {
    let start = ProcessInfo.processInfo.systemUptime
    let initialClicks = clickCount()
    var wheels = wheelCount()
    func manuallyMoved() -> Bool { wheelCount() != wheels || clickCount() != initialClicks }
    func elapsed() -> TimeInterval { ProcessInfo.processInfo.systemUptime - start }
    var target: Pane?
    repeat {
        if !probe && (!inFront() || manuallyMoved()) { finish("窗口切换或用户接管") }
        if let root = focusedThread() ?? uniqueThread(in: window) { target = Pane(root) }
        if target != nil || probe { break }
        Thread.sleep(forTimeInterval: 0.14)
    } while elapsed() < 2
    guard let pane = target else { finish("不是可识别的 Codex 会话，跳过。") }
    let root = pane.root
    if !probe { status("已识别 Codex，等待生成") }
    var button: AXUIElement?
    repeat {
        if !probe && (!inFront() || manuallyMoved()) { finish("窗口切换或用户接管") }
        var budget = 90
        button = stopControl(pane.footer, budget: &budget)
        if probe || button != nil { break }
        Thread.sleep(forTimeInterval: 0.18)
    } while elapsed() < 5
    if !probe { Thread.sleep(forTimeInterval: max(0, 0.32 - elapsed())) }
    let question = pane.latestQuestion()
    if probe {
        guard let layout = pane.measure() else { finish("未取得会话尺寸。") }
        report("Codex 正文识别成功 · 生成中 \(button != nil) · 距底部 \(layout.remaining)")
        if let q = question, let r = frame(q) {
            report("问题距目标 \(r.minY - layout.targetY) pt · 文字气泡高度 \(r.height) pt")
        } else { report("未识别到文字气泡，使用单次暂停。") }
        report("前台命中正文 \(inFront() && layout.points.contains { pane.hit($0, pid: pid) })")
        return
    }
    guard var stop = button else { status("未确认正在生成，已跳过"); return }
    var policy = QuestionPlacement()
    var ending: TimeInterval?
    var failures = 0
    var lastStatus = ""
    var anchored = false
    func update(_ message: String) {
        if message != lastStatus { status(message); lastStatus = message }
    }
    let duration: TimeInterval = 570
    while elapsed() < duration {
        guard inFront(), !manuallyMoved() else {
            update(policy.parked ? "已暂停，已交还手动控制" : "窗口切换或用户接管")
            return
        }
        guard pane.stillCodex(), let layout = pane.measure(), layout.usable else {
            failures += 1
            if failures > 4 { update("会话布局已变化，已停止"); return }
            Thread.sleep(forTimeInterval: 0.10)
            continue
        }
        if !isStop(stop) {
            var budget = 90
            if let replacement = stopControl(pane.footer, budget: &budget) {
                stop = replacement
            } else if ending == nil {
                ending = elapsed()
                Thread.sleep(forTimeInterval: 0.20)
                continue
            }
        }
        let generating = isStop(stop)
        if !generating && elapsed() - (ending ?? 0) > 1 { update(policy.parked ? "已暂停跟随" : "本轮生成已结束"); return }
        var trial = policy
        var box: CGRect?
        if let q = question, css(q).contains("bg-user-message") { box = frame(q) }
        if let q = question, box == nil && policy.parked {
            // Don't bind to another turn after the original question disappears.
            if let replacement = pane.latestQuestion(), CFEqual(q, replacement) { box = frame(replacement) }
            if box == nil { update("已暂停，问题控件已变化"); return }
        }
        let action = trial.next(layout: layout, question: box,
                                userIntervened: manuallyMoved(), generating: generating)
        switch action {
        case .finish:
            if trial.parked && box.map({ abs($0.minY - layout.targetY) <= 8 }) == true {
                update("已暂停并对齐问题")
                // Give the transition to the final answer time to settle.
                if !anchored { anchored = true; policy = trial; Thread.sleep(forTimeInterval: 0.35); continue }
            } else if trial.parked { update("已暂停跟随") }
            else { update("未确认暂停或本轮没有可滚动内容") }
            return
        case .watch:
            policy = trial
            if policy.parked { update("已暂停，等待可用空间") }
            if !generating { return }
            Thread.sleep(forTimeInterval: elapsed() < 30 ? 0.14 : 0.33)
        case .scroll(let pixels):
            if let focus = focusedThread(), !CFEqual(focus, root) { finish("焦点已离开当前会话") }
            // Suspending follow does not depend on a successful scan through
            // the answer. Revalidate the exact question before any advance.
            if pixels < 0 {
                guard let q = question, let latest = pane.latestQuestion(), CFEqual(q, latest),
                      let r = frame(q), r.minY - layout.targetY >= CGFloat(-pixels) - 1 else {
                    update("已暂停，未能再次确认本轮问题"); return
                }
            }
            guard let point = layout.points.first(where: { pane.hit($0, pid: pid) }),
                  let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                                      wheel1: pixels, wheel2: 0, wheel3: 0),
                  let fresh = pane.measure(), fresh.viewport == layout.viewport,
                  fresh.composer == layout.composer, fresh.usable,
                  pixels > 0 || fresh.remaining + CGFloat(pixels) >= 36 else {
                failures += 1
                if failures > 5 { update("滚动区定位不稳定，已停止"); return }
                Thread.sleep(forTimeInterval: 0.12)
                continue
            }
            event.flags = []
            event.location = point
            event.setIntegerValueField(.eventTargetUnixProcessID, value: Int64(pid))
            guard pane.stillCodex(), pane.hit(point, pid: pid), inFront(), !manuallyMoved() else { finish("界面变化或用户接管") }
            event.post(tap: .cgSessionEventTap)
            policy = trial
            if pixels > 0 { update("已发送暂停动作，等待确认") }
            failures = 0
            report("滚动 \(pixels) pt")
            Thread.sleep(forTimeInterval: 0.17)
            let now = wheelCount()
            if now &- wheels > 1 { update("已交还手动控制"); return }
            wheels = now
        }
    }
}
perform()
