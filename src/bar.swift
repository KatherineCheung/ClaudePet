// 菜单栏：像素小机器人图标 + 点开后掉下来的一张像素卡片（bar.html），代替系统菜单。

import Cocoa
import WebKit

extension AppDelegate {

    // MARK: - 图标

    /// 17×11 格的像素小人，和桌宠同款；sleepy = 眯眼（安静模式），faded = 桌宠藏起来了
    static func color(hex: String) -> NSColor? {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    static func botIcon(sleepy: Bool, faded: Bool, color: NSColor = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.341, alpha: 1)) -> NSImage {
        let cell: CGFloat = 1.5
        let size = NSSize(width: 17 * cell, height: 11 * cell)
        let img = NSImage(size: size, flipped: true) { _ in
            let clay = color.withAlphaComponent(faded ? 0.45 : 1)
            let ink = NSColor(white: 0.08, alpha: faded ? 0.45 : 1)
            func px(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
                NSRect(x: x * cell, y: y * cell, width: w * cell, height: h * cell).fill()
            }
            clay.setFill()
            px(2, 0, 13, 9)                      // 身体
            px(0, 3, 2, 3); px(15, 3, 2, 3)      // 手
            for x in [3, 5, 11, 13] as [CGFloat] { px(x, 9, 1, 2) }   // 四条腿
            ink.setFill()
            if sleepy { px(4, 3, 2, 1); px(11, 3, 2, 1) } else { px(4, 2, 1, 2); px(12, 2, 1, 2) }
            return true
        }
        img.isTemplate = false
        return img
    }

    func setupBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let b = statusItem.button {
            b.image = Self.botIcon(sleepy: false, faded: false)
            b.imagePosition = .imageLeft
            b.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            b.target = self
            b.action = #selector(barClicked)
            b.sendAction(on: [.leftMouseUp, .rightMouseUp])
            b.toolTip = "ClaudePet"
        }
        makeBar()
    }

    /// 桌宠发来的状态文字（"3 🎧18m 🔕"）
    func updateStatusButton(_ text: String? = nil) {
        if let text { statusText = text }
        guard let b = statusItem?.button else { return }
        let sleepy = statusText.contains("🔕")
        b.image = Self.botIcon(sleepy: sleepy, faded: isPeeking || !(window?.isVisible ?? true), color: petColor)
        let t = statusText.replacingOccurrences(of: "🔕", with: "").trimmingCharacters(in: .whitespaces)
        b.title = t.isEmpty ? "" : " " + t
    }

    // MARK: - 卡片窗口

    func makeBar() {
        let size = NSSize(width: 290, height: 420)
        let w = PetWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.level = .popUpMenu
        w.isReleasedWhenClosed = false
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]

        let config = WKWebViewConfiguration()
        config.userContentController.addUserScript(Self.langScript)
        config.userContentController.add(self, name: "bar")
        let v = PetWebView(frame: NSRect(origin: .zero, size: size), configuration: config)
        v.setValue(false, forKey: "drawsBackground")
        v.underPageBackgroundColor = .clear
        v.autoresizingMask = [.width, .height]
        w.contentView = v

        let html = Bundle.main.url(forResource: "bar", withExtension: "html")
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("bar.html")
        v.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())

        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: w, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.closeBar() }
        }
        barWindow = w
        barWeb = v
    }

    @objc func barClicked() {
        if barWindow?.isVisible == true { closeBar(); return }
        // 刚因为点了图标失焦而收起时，不要马上又弹出来
        if Date().timeIntervalSince(barClosedAt) < 0.3 { return }
        openBar()
    }

    func openBar() {
        guard let w = barWindow else { return }
        placeBar(height: w.frame.height)
        refreshBar()
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        if barClickMonitor == nil {
            barClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.closeBar() }
            }
        }
    }

    func closeBar() {
        if let m = barClickMonitor { NSEvent.removeMonitor(m); barClickMonitor = nil }
        guard let w = barWindow, w.isVisible else { return }
        w.orderOut(nil)
        barClosedAt = Date()
    }

    /// 卡片顶端贴着菜单栏图标下方，横向尽量让尖角对准图标
    func placeBar(height: CGFloat) {
        guard let w = barWindow, let b = statusItem.button, let bw = b.window else { return }
        let icon = bw.convertToScreen(b.convert(b.bounds, to: nil))
        let vf = (bw.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        var x = icon.minX - 12
        x = min(max(x, vf.minX + 4), vf.maxX - w.frame.width - 4)
        w.setFrame(NSRect(x: x, y: icon.minY - 2 - height, width: w.frame.width, height: height), display: true)
    }

    /// 从宠物页面拿一份当前状态，交给卡片渲染
    func refreshBar() {
        guard let b = statusItem.button, let bw = b.window, let w = barWindow else { return }
        let icon = bw.convertToScreen(b.convert(b.bounds, to: nil))
        let tailX = Int(icon.minX + 13 - w.frame.minX)
        let visible = window.isVisible && !isPeeking
        web.evaluateJavaScript("window.petSnapshot ? window.petSnapshot() : '{}'") { [weak self] res, _ in
            let json = (res as? String) ?? "{}"
            Task { @MainActor in
                self?.barWeb?.evaluateJavaScript("window.barLoad && window.barLoad(\(json), \(visible), \(tailX))")
            }
        }
    }

    func handleBar(_ body: [String: Any]) {
        guard let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            if barWindow?.isVisible == true { refreshBar() }
        case "size":
            if let h = (body["h"] as? NSNumber)?.doubleValue, let w = barWindow, abs(w.frame.height - h) > 1 {
                placeBar(height: CGFloat(h))
            }
        case "close":
            closeBar()
        case "act":
            guard let id = body["id"] as? String else { return }
            closeBar()
            switch id {
            case "toggle": toggleVisible()
            case "panel": openPanel()
            case "summary": summarizeFromMenu()
            case "settings":
                openPanel()
                web.evaluateJavaScript("typeof showView === 'function' && showView('settings')")
            case "morph": switchSkin()
            case "folder": openDataFolder()
            case "quit": quit()
            case "focus25", "stopFocus":
                leavePeek()
                web.evaluateJavaScript("window.petMenu && window.petMenu('\(id)')")
            case "mute", "unmute", "mood:good", "mood:ok", "mood:tired":
                window.orderFrontRegardless()
                updateStatusButton()
                web.evaluateJavaScript("window.petMenu && window.petMenu('\(id)')")
            default: break
            }
        default:
            break
        }
    }
}

// MARK: - 藏起来 = 躲到屏幕边上，只露出两只小手（像书签）

extension AppDelegate {
    static let peekSize = NSSize(width: 40, height: 60)

    var isPeeking: Bool { peekSide != nil }

    func enterPeek() {
        guard !isPeeking else { return }
        stopMotion(notify: true)
        let f = window.frame
        let screen = NSScreen.screens.first { $0.frame.intersects(f) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        let side = f.midX < vf.midX ? "left" : "right"
        peekFrom = f
        peekSide = side
        let s = Self.peekSize
        let centerY = f.minY + 63                       // 宠物中心离窗口底边 63pt
        let y = min(max(centerY - s.height / 2, vf.minY + 10), vf.maxY - s.height - 10)
        let x = side == "left" ? vf.minX : vf.maxX - s.width
        web.evaluateJavaScript("window.petPeek && window.petPeek('\(side)')")
        window.setFrame(NSRect(x: x, y: y, width: s.width, height: s.height), display: true)
        window.orderFrontRegardless()
        updateStatusButton()
    }

    func leavePeek() {
        guard isPeeking else { return }
        peekSide = nil
        let target = NSRect(x: peekFrom.maxX - 150, y: peekFrom.minY, width: 150, height: 140)
        window.setFrame(clamped(target), display: true)
        window.orderFrontRegardless()
        web.evaluateJavaScript("window.petUnpeek && window.petUnpeek()")
        updateStatusButton()
    }
}
