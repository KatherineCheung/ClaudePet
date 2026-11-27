// ClaudePet — 桌面宠物：一个透明、置顶、可拖动的小窗口，用 WKWebView 渲染宠物和任务面板。
// 任务数据保存在 ~/Library/Application Support/ClaudePet/tasks.json，外部修改会被自动读回。

import Cocoa
import WebKit
import IOKit.ps
import EventKit

final class PetWindow: NSWindow {
    override var canBecomeKey: Bool { true }   // 无边框窗口默认不能输入文字
    override var canBecomeMain: Bool { false }
}

final class PetWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }  // 后台时第一次点击也生效
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var window: PetWindow!
    var web: PetWebView!
    var statusItem: NSStatusItem!
    var statusText = ""
    var barWindow: PetWindow?
    var barWeb: PetWebView?
    var barClickMonitor: Any?
    var barClosedAt = Date.distantPast
    var peekSide: String?
    var claudeWatcher: ClaudeWatcher?
    var petColor = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.341, alpha: 1)
    var lang = (Locale.preferredLanguages.first ?? "en").hasPrefix("zh") ? "zh" : "en"
    var peekFrom = NSRect.zero
    var dragMonitor: Any?
    var dragStartMouse = NSPoint.zero
    var dragStartOrigin = NSPoint.zero
    var lastSeenMTime: Date?
    var pageReady = false
    var watchTimer: Timer?
    var idleTimer: Timer?

    let dataDir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("ClaudePet", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()
    var dataFile: URL { dataDir.appendingPathComponent("tasks.json") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)   // 不在 Dock 显示，只有菜单栏图标
        setupMainMenu()
        setupWindow()
        setupBar()
        watchTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkExternalChange() }
        }
        idleTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pushIdle() }
        }
        installHookScript()
        setupCalendar()
        watchKeyWindow()
    }

    // MARK: - 日历（EventKit）：只读，接下来 14 小时的会议

    let eventStore = EKEventStore()
    var calTimer: Timer?

    func setupCalendar() {
        let done: @Sendable (Bool, Error?) -> Void = { [weak self] _, _ in
            Task { @MainActor in self?.pushCalendar() }
        }
        if #available(macOS 14.0, *) {
            eventStore.requestFullAccessToEvents(completion: done)
        } else {
            eventStore.requestAccess(to: .event, completion: done)
        }
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: eventStore, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pushCalendar() }
        }
        calTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pushCalendar() }
        }
    }

    func calendarStatus() -> String {
        let st = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14.0, *), st == .fullAccess { return "ok" }
        if st == .authorized { return "ok" }
        if st == .notDetermined { return "pending" }
        return "denied"
    }

    func pushCalendar() {
        guard pageReady else { return }
        let status = calendarStatus()
        var list: [[String: Any]] = []
        if status == "ok" {
            let now = Date()
            let pred = eventStore.predicateForEvents(withStart: now.addingTimeInterval(-3 * 3600),
                                                     end: now.addingTimeInterval(14 * 3600), calendars: nil)
            for ev in eventStore.events(matching: pred) {
                if ev.isAllDay || ev.status == .canceled || ev.endDate <= now { continue }
                if ev.attendees?.first(where: { $0.isCurrentUser })?.participantStatus == .declined { continue }
                list.append([
                    "id": ev.calendarItemIdentifier,
                    "title": ev.title ?? "",
                    "start": ev.startDate.timeIntervalSince1970 * 1000,
                    "end": ev.endDate.timeIntervalSince1970 * 1000,
                    "loc": ev.location ?? "",
                    "link": meetingLink(ev) ?? "",
                ])
            }
            list.sort { ($0["start"] as? Double ?? 0) < ($1["start"] as? Double ?? 0) }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: list),
              let json = String(data: data, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.petCal && window.petCal(\(json), '\(status)')")
    }

    // 只认常见视频会议域名的链接，避免打开邀请里的其他链接
    func meetingLink(_ ev: EKEvent) -> String? {
        let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "meeting.tencent.com",
                     "voovmeeting.com", "feishu.cn", "larksuite.com", "webex.com", "dingtalk.com"]
        let ok: (URL) -> Bool = { u in
            guard let h = u.host?.lowercased(), ["http", "https"].contains(u.scheme?.lowercased() ?? "") else { return false }
            return hosts.contains { h == $0 || h.hasSuffix("." + $0) }
        }
        if let u = ev.url, ok(u) { return u.absoluteString }
        let text = [ev.location, ev.notes].compactMap { $0 }.joined(separator: "\n")
        guard let det = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        for m in det.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            if let u = m.url, ok(u) { return u.absoluteString }
        }
        return nil
    }

    // MARK: - Claude Code 状态：hook 脚本写文件，这里每 2 秒读一次

    var ccDir: URL { dataDir.appendingPathComponent("cc", isDirectory: true) }
    var hookScript: URL { dataDir.appendingPathComponent("cc-hook.py") }
    var lastCC = ""

    static let hookSource = """
    #!/usr/bin/env python3
    # ClaudePet：Claude Code hook。把每个会话的状态写到 ~/Library/Application Support/ClaudePet/cc/<session>.json
    # 只写本地文件，不联网；任何错误都静默退出，不影响 Claude Code。
    import sys, json, os, time
    try:
        ev = json.load(sys.stdin)
        d = os.path.expanduser('~/Library/Application Support/ClaudePet/cc')
        os.makedirs(d, exist_ok=True)
        sid = ''.join(c for c in str(ev.get('session_id', 'unknown')) if c.isalnum() or c in '-_')[:80] or 'unknown'
        path = os.path.join(d, sid + '.json')
        name = ev.get('hook_event_name', '')
        if name == 'SessionEnd':
            if os.path.exists(path):
                os.remove(path)
            sys.exit(0)
        msg = str(ev.get('message', ''))
        state = {'UserPromptSubmit': 'working', 'PostToolUse': 'working', 'Stop': 'done'}.get(name)
        if name == 'Notification':
            idle = ev.get('notification_type') == 'idle_prompt' or 'waiting for your input' in msg.lower()
            state = 'done' if idle else 'waiting'
        if not state:
            sys.exit(0)
        rec = {'state': state, 'cwd': str(ev.get('cwd', '')), 'message': msg[:200], 'ts': time.time()}
        tmp = path + '.tmp'
        with open(tmp, 'w') as f:
            json.dump(rec, f)
        os.replace(tmp, path)
    except Exception:
        pass
    sys.exit(0)

    """

    func installHookScript() {
        try? FileManager.default.createDirectory(at: ccDir, withIntermediateDirectories: true)
        try? Self.hookSource.write(to: hookScript, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: hookScript.path)
    }

    func pushCC() {
        guard pageReady else { return }
        let fm = FileManager.default
        let now = Date().timeIntervalSince1970
        var out: [[String: Any]] = []
        for f in (try? fm.contentsOfDirectory(at: ccDir, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "json" {
            guard let d = try? Data(contentsOf: f),
                  var o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { continue }
            let ts = (o["ts"] as? Double) ?? 0
            if now - ts > 6 * 3600 { try? fm.removeItem(at: f); continue }
            o["sid"] = f.deletingPathExtension().lastPathComponent
            out.append(o)
        }
        guard let data = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8), json != lastCC else { return }
        lastCC = json
        web.evaluateJavaScript("window.petCC && window.petCC(\(json))")
    }

    // 距离上次键盘 / 鼠标操作的秒数，用来算久坐、判断你是否离开
    func pushIdle() {
        guard pageReady, let anyInput = CGEventType(rawValue: ~0) else { return }
        let sec = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        web.evaluateJavaScript("window.petIdle && window.petIdle(\(Int(sec)))")
        let cpu = cpuUsage().map { String(format: "%.1f", $0) } ?? "null"
        var bat = "null", chg = "null"
        if let b = battery() { bat = "\(b.percent)"; chg = b.pluggedIn ? "true" : "false" }
        web.evaluateJavaScript("window.petSys && window.petSys({cpu:\(cpu),battery:\(bat),charging:\(chg)})")
    }

    // MARK: - 系统状态：CPU 占用、电量

    var prevTicks: (UInt32, UInt32, UInt32, UInt32)?

    func cpuUsage() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks   // user, system, idle, nice
        let cur = (t.0, t.1, t.2, t.3)
        defer { prevTicks = cur }
        guard let p = prevTicks else { return nil }
        let busy = Double(cur.0 &- p.0) + Double(cur.1 &- p.1) + Double(cur.3 &- p.3)
        let total = busy + Double(cur.2 &- p.2)
        return total > 0 ? busy / total * 100 : nil
    }

    func battery() -> (percent: Int, pluggedIn: Bool)? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType,
                  let cap = d[kIOPSCurrentCapacityKey] as? Int,
                  let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            return (cap * 100 / max, (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue)
        }
        return nil   // 台式机没有电池
    }

    // MARK: - 右键菜单：在网页里画成像素工具环（pet.html 的 openRing），这里只负责失焦时收起

    func watchKeyWindow() {
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.web.evaluateJavaScript("window.petBlur && window.petBlur()") }
        }
    }

    // MARK: - 打卡总结：在终端里打开一个 Claude Code 会话

    var promptFile: URL { dataDir.appendingPathComponent("summary-prompt.md") }

    /// 系统语言注入页面，「跟随系统」时用
    static var langScript: WKUserScript {
        let sys = (Locale.preferredLanguages.first ?? "en").replacingOccurrences(of: "\"", with: "")
        return WKUserScript(source: "window.SYS_LANG = \"\(sys)\";", injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    static let defaultPromptZH = """
    请帮我总结今天的工作。

    1. 先收集今天做了什么：
       - ClaudePet 任务清单：~/Library/Application Support/ClaudePet/tasks.json（看今天完成的任务和有进度变化的任务）
       - 当前目录下各个 git 仓库里我今天的提交（git log --since=midnight，作者用 git config user.email）
    2. 按项目整理成几条简短的工作记录（项目、做了什么、进展），用表格给我看。
    3. 如果我接了日报 / 打卡工具（MCP），等我确认或修改后再写进去；没有的话，整理成一段能直接复制的日报。

    """

    static let defaultPromptEN = """
    Please summarize my work today.

    1. Gather what I did today:
       - ClaudePet task list: ~/Library/Application Support/ClaudePet/tasks.json (tasks finished today or with progress changes)
       - My commits today in the git repos under the current folder (git log --since=midnight, author = git config user.email)
    2. Group them by project into a few short entries (project, what I did, progress) and show me a table.
    3. If I have a work-log / timesheet tool connected (MCP), write the entries there after I confirm or edit them; otherwise give me a short daily update I can copy and paste.

    """

    func ensurePromptFile() {
        if !FileManager.default.fileExists(atPath: promptFile.path) {
            try? (lang == "en" ? Self.defaultPromptEN : Self.defaultPromptZH).write(to: promptFile, atomically: true, encoding: .utf8)
        }
    }

    func startSummary(dir: String = "") {
        // 在哪个文件夹里跑总结（设置里可改），默认用户主目录
        var folder = dir.trimmingCharacters(in: .whitespaces)
        if folder.hasPrefix("~") { folder = "$HOME" + folder.dropFirst() }
        if folder.isEmpty { folder = "$HOME" }
        folder = folder.replacingOccurrences(of: "\"", with: "")
        ensurePromptFile()
        let script = dataDir.appendingPathComponent("summarize-today.command")
        let body = """
        #!/bin/zsh -l
        # 由 ClaudePet 生成：打开一个 Claude Code 会话来总结今天的工作
        cd "\(folder)" 2>/dev/null || cd "$HOME"
        clear
        echo "\(lang == "en" ? "✳︎ ClaudePet: asking Claude to summarize your day…" : "✳︎ ClaudePet：正在请 Claude 总结今天的工作…")"
        echo
        CLAUDE_BIN="$(command -v claude || echo "$HOME/.local/bin/claude")"
        exec "$CLAUDE_BIN" "$(cat "\(promptFile.path)")"

        """
        do {
            try body.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
            NSWorkspace.shared.open(script)
        } catch {
            NSLog("ClaudePet summary failed: \(error)")
        }
    }

    // MARK: - Window

    func setupWindow() {
        let size = NSSize(width: 150, height: 140)
        let vf = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let defaults = UserDefaults.standard
        // 记住的是窗口右下角，面板展开时从右下角向左上方长大
        var anchor = NSPoint(x: vf.maxX - 24, y: vf.minY + 24)
        if defaults.object(forKey: "anchorX") != nil {
            anchor = NSPoint(x: defaults.double(forKey: "anchorX"), y: defaults.double(forKey: "anchorY"))
        }
        window = PetWindow(
            contentRect: NSRect(x: anchor.x - size.width, y: anchor.y, width: size.width, height: size.height),
            styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let config = WKWebViewConfiguration()
        config.userContentController.addUserScript(Self.langScript)
        config.userContentController.add(self, name: "pet")
        web = PetWebView(frame: NSRect(origin: .zero, size: size), configuration: config)
        web.setValue(false, forKey: "drawsBackground")
        web.underPageBackgroundColor = .clear
        web.navigationDelegate = self
        web.autoresizingMask = [.width, .height]
        window.contentView = web

        let html = Bundle.main.url(forResource: "pet", withExtension: "html")
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("pet.html")
        web.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())

        window.setFrame(clamped(window.frame), display: false)
        window.orderFrontRegardless()
    }

    func resize(to size: NSSize) {
        let f = window.frame
        let target = NSRect(x: f.maxX - size.width, y: f.minY, width: size.width, height: size.height)
        window.setFrame(clamped(target), display: true)
    }

    func clamped(_ rect: NSRect) -> NSRect {
        let screen = NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        var r = rect
        r.origin.x = min(max(r.origin.x, vf.minX), vf.maxX - r.width)
        r.origin.y = min(max(r.origin.y, vf.minY), vf.maxY - r.height)
        return r
    }

    func saveAnchor() {
        UserDefaults.standard.set(Double(window.frame.maxX), forKey: "anchorX")
        UserDefaults.standard.set(Double(window.frame.minY), forKey: "anchorY")
    }

    // MARK: - Dragging (JS 在宠物上按下时通知，原生侧跟随鼠标移动窗口)

    func beginDrag() {
        guard NSEvent.pressedMouseButtons & 1 != 0, dragMonitor == nil else { return }
        stopMotion(notify: true)
        dragStartMouse = NSEvent.mouseLocation
        dragStartOrigin = window.frame.origin
        dragSamples = [(ProcessInfo.processInfo.systemUptime, dragStartMouse)]
        dragMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] event in
            MainActor.assumeIsolated { self?.handleDrag(event) }
            return event
        }
    }

    func handleDrag(_ event: NSEvent) {
        let now = ProcessInfo.processInfo.systemUptime
        if event.type == .leftMouseDragged {
            let m = NSEvent.mouseLocation
            window.setFrameOrigin(NSPoint(x: dragStartOrigin.x + m.x - dragStartMouse.x,
                                          y: dragStartOrigin.y + m.y - dragStartMouse.y))
            dragSamples.append((now, m))
            if dragSamples.count > 8 { dragSamples.removeFirst() }
        } else {
            if let mon = dragMonitor { NSEvent.removeMonitor(mon) }
            dragMonitor = nil
            // 松手时的速度：取最近 0.1 秒内的移动
            let recent = dragSamples.filter { now - $0.t < 0.1 }
            if recent.count >= 2, let a = recent.first, let b = recent.last, b.t > a.t {
                let v = CGVector(dx: (b.p.x - a.p.x) / (b.t - a.t), dy: (b.p.y - a.p.y) / (b.t - a.t))
                if hypot(v.dx, v.dy) > 900 { startFling(v); return }
            }
            window.setFrame(clamped(window.frame), display: true)
            saveAnchor()
        }
    }

    // MARK: - 甩飞 + 重力（只有用力甩才会飞；轻轻放下就停在原地）

    var dragSamples: [(t: TimeInterval, p: NSPoint)] = []
    var physTimer: Timer?
    var vel = CGVector.zero
    var maxImpact: CGFloat = 0
    var physScreen = NSRect.zero

    func js(_ code: String) { web.evaluateJavaScript(code) }

    func startFling(_ v: CGVector) {
        vel = CGVector(dx: max(-3200, min(3200, v.dx)), dy: max(-3200, min(3200, v.dy)))
        maxImpact = 0
        let center = NSPoint(x: window.frame.midX, y: window.frame.midY)
        physScreen = (NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        js("window.petPhys && window.petPhys('fly')")
        var last = ProcessInfo.processInfo.systemUptime
        physTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                let now = ProcessInfo.processInfo.systemUptime
                let dt = min(0.05, now - last); last = now
                self?.physStep(CGFloat(dt))
            }
        }
    }

    func physStep(_ dt: CGFloat) {
        let vf = physScreen
        vel.dy -= 2600 * dt
        var o = window.frame.origin
        let size = window.frame.size
        o.x += vel.dx * dt
        o.y += vel.dy * dt
        if o.x < vf.minX { o.x = vf.minX; vel.dx = -vel.dx * 0.6 }
        if o.x + size.width > vf.maxX { o.x = vf.maxX - size.width; vel.dx = -vel.dx * 0.6 }
        if o.y + size.height > vf.maxY { o.y = vf.maxY - size.height; vel.dy = -vel.dy * 0.5 }
        if o.y <= vf.minY {
            o.y = vf.minY
            let impact = -vel.dy
            maxImpact = max(maxImpact, impact)
            if impact > 380 {
                vel.dy = impact * 0.42
                vel.dx *= 0.75
            } else {
                window.setFrameOrigin(o)
                stopMotion(notify: false)
                saveAnchor()
                js("window.petPhys && window.petPhys('land', \(Int(maxImpact)))")
                return
            }
        }
        window.setFrameOrigin(o)
    }

    // MARK: - 散步：窗口一格一格（3px）地横着走

    var walkTimer: Timer?

    func startWalk(dx: CGFloat) {
        guard physTimer == nil, dragMonitor == nil, walkTimer == nil else { return }
        let f = window.frame
        let vf = (NSScreen.screens.first { $0.frame.contains(NSPoint(x: f.midX, y: f.midY)) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        var target = min(max(f.origin.x + dx, vf.minX), vf.maxX - f.width)
        if abs(target - f.origin.x) < 30 {   // 靠边走不动了就掉头
            target = min(max(f.origin.x - dx, vf.minX), vf.maxX - f.width)
        }
        let dir: CGFloat = target >= f.origin.x ? 1 : -1
        js("window.petWalkDir && window.petWalkDir(\(Int(dir)))")
        walkTimer = Timer.scheduledTimer(withTimeInterval: 0.09, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                var o = self.window.frame.origin
                let step = min(3, abs(target - o.x))
                o.x += step * dir
                self.window.setFrameOrigin(o)
                if step < 3 { self.stopMotion(notify: true) }
            }
        }
    }

    func stopMotion(notify: Bool) {
        let wasWalking = walkTimer != nil
        walkTimer?.invalidate(); walkTimer = nil
        physTimer?.invalidate(); physTimer = nil
        if wasWalking {
            saveAnchor()
            if notify { js("window.petWalkDone && window.petWalkDone()") }
        }
    }

    // MARK: - Data

    func mtime() -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: dataFile.path))?[.modificationDate] as? Date
    }

    func save(_ json: String) {
        do { try json.write(to: dataFile, atomically: true, encoding: .utf8) }
        catch { NSLog("ClaudePet save failed: \(error)") }
        lastSeenMTime = mtime()
    }

    func checkExternalChange() {
        guard pageReady else { return }
        if mtime() != lastSeenMTime { pushData() }
        pushCC()
    }

    func pushData() {
        lastSeenMTime = mtime()
        var payload = "null"
        if let data = try? Data(contentsOf: dataFile),
           (try? JSONSerialization.jsonObject(with: data)) is [String: Any],
           let s = String(data: data, encoding: .utf8) {
            payload = s
        }
        web.evaluateJavaScript("window.petLoad(\(payload))")
    }

    // MARK: - WebKit

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pageReady = true
        pushData()
        lastCC = ""
        pushCC()
        pushCalendar()
    }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        if message.name == "bar" { handleBar(body); return }
        switch type {
        case "save":
            if let s = body["data"] as? String { save(s) }
        case "resize":
            if isPeeking { return }
            let w = (body["w"] as? NSNumber)?.doubleValue ?? 150
            let h = (body["h"] as? NSNumber)?.doubleValue ?? 140
            resize(to: NSSize(width: w, height: h))
        case "hide":
            enterPeek()
        case "unpeek":
            leavePeek()
        case "claudeWatch":
            setClaudeWatch(on: body["on"] as? Bool ?? false)
        case "axSettings":
            _ = ClaudeWatcher.trusted(prompt: true)
            if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(u) }
        case "openURL":
            if let s = body["url"] as? String, let u = URL(string: s), ["http", "https"].contains(u.scheme?.lowercased() ?? "") {
                NSWorkspace.shared.open(u)
            }
        case "dragStart":
            if !isPeeking { beginDrag() }
        case "walk":
            if isPeeking { return }
            startWalk(dx: CGFloat((body["dx"] as? NSNumber)?.doubleValue ?? 0))
        case "stopWalk":
            stopMotion(notify: true)
        case "focus":
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        case "sound":
            let name = body["name"] as? String ?? "Glass"
            NSSound(named: NSSound.Name(name))?.play()
        case "summary":
            if let l = body["lang"] as? String { lang = l }
            startSummary(dir: body["dir"] as? String ?? "")
        case "lang":
            if let l = body["lang"] as? String { lang = l }
        case "openPrompt":
            ensurePromptFile()
            NSWorkspace.shared.open(promptFile)
        case "status":
            if let hex = body["color"] as? String, let c = Self.color(hex: hex) { petColor = c }
            updateStatusButton(body["text"] as? String ?? "")
        default:
            break
        }
    }

    // MARK: - Menus

    @objc func toggleVisible() {
        if isPeeking || !window.isVisible { window.orderFrontRegardless(); leavePeek() } else { enterPeek() }
        updateStatusButton()
    }
    @objc func openPanel() {
        leavePeek()
        window.orderFrontRegardless()
        web.evaluateJavaScript("window.openPanel && window.openPanel()")
    }
    @objc func summarizeFromMenu() { web.evaluateJavaScript("window.startSummary && window.startSummary()") }
    @objc func switchSkin() {
        leavePeek()
        window.orderFrontRegardless()
        web.evaluateJavaScript("window.morph && window.morph()")
    }
    @objc func openDataFolder() { NSWorkspace.shared.open(dataDir) }
    @objc func quit() { NSApp.terminate(nil) }

    // 隐藏的 Edit 菜单，让输入框里的 ⌘C / ⌘V / ⌘A / ⌘Z 生效
    func setupMainMenu() {
        let main = NSMenu()
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        NSApp.mainMenu = main
    }
}

// 只允许一个实例
if let id = Bundle.main.bundleIdentifier,
   NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 {
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}

// MARK: - 实验：感知 Claude App（聊天 / Cowork）

extension AppDelegate {
    func setClaudeWatch(on: Bool) {
        guard on else { claudeWatcher?.stop(); claudeWatcher = nil; return }
        if claudeWatcher == nil {
            let w = ClaudeWatcher(dir: dataDir)
            w.onChange = { [weak self] state, status, front in
                self?.web.evaluateJavaScript("window.petClaudeApp && window.petClaudeApp('\(state)', '\(status)', \(front))")
            }
            claudeWatcher = w
        }
        _ = ClaudeWatcher.trusted(prompt: true)
        claudeWatcher?.start()
    }
}
