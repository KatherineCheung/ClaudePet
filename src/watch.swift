// 实验功能：通过 macOS 辅助功能「看」Claude App（聊天 / Cowork）的窗口，判断它是不是正在回复。
// 只读按钮的名字（比如「停止」按钮出现 = 正在回复），不读对话内容。
// 判断规则放在 ~/Library/Application Support/ClaudePet/claude-watch.json，改规则不用重新编译。

import Cocoa
import ApplicationServices

final class ClaudeWatcher {
    static let bundleID = "com.anthropic.claudefordesktop"

    /// state: "" 空闲 / "working" 正在回复 / "waiting" 等你确认；status: ok / noperm / noapp
    var onChange: ((_ state: String, _ status: String, _ front: Bool) -> Void)?

    private let dir: URL
    private var rulesFile: URL { dir.appendingPathComponent("claude-watch.json") }
    private var logFile: URL { dir.appendingPathComponent("claude-watch.log") }
    private let queue = DispatchQueue(label: "claudepet.watch", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var rules = Rules()
    private var rulesStamp: Date?
    private var lastLabels = Set<String>()
    private var lastReport = ""
    private var lastDiag = ""

    struct Rules {
        var working: [NSRegularExpression] = []
        var waiting: [NSRegularExpression] = []
        var log = false
        var maxNodes = 6000
    }

    static let defaultRules = """
    {
      "_说明": "ClaudePet 判断 Claude App 状态的规则。working / waiting 是按钮名字的正则（不区分大小写）。log 设为 true 会把按钮名字的变化记到 claude-watch.log。",
      "working": ["^stop( response| generating)?$", "^停止(回复|生成)?$"],
      "waiting": [],
      "log": false,
      "maxNodes": 6000
    }

    """

    init(dir: URL) { self.dir = dir }

    static func trusted(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    func start() {
        guard timer == nil else { return }
        if !FileManager.default.fileExists(atPath: rulesFile.path) {
            try? Self.defaultRules.write(to: rulesFile, atomically: true, encoding: .utf8)
        }
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.5, repeating: 1.5, leeway: .milliseconds(300))
        t.setEventHandler { [weak self] in self?.poll() }
        t.resume()
        timer = t
    }

    func stop() {
        timer?.cancel(); timer = nil
        queue.async { self.lastLabels = []; self.lastReport = "" }
    }

    // MARK: - 每 1.5 秒看一眼

    private func poll() {
        loadRules()
        guard AXIsProcessTrusted() else { diag("status=noperm"); return report("", "noperm", false) }
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).first else {
            lastLabels = []
            diag("status=noapp")
            return report("", "noapp", false)
        }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.bundleID
        let el = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(el, 0.5)
        // Electron / Chromium 默认不生成辅助功能树，要先打开
        AXUIElementSetAttributeValue(el, "AXManualAccessibility" as CFString, kCFBooleanTrue)

        let t0 = Date()
        var labels = Set<String>(), count = 0
        for w in children(el, kAXWindowsAttribute) { collect(w, depth: 0, into: &labels, count: &count) }
        let ms = Int(Date().timeIntervalSince(t0) * 1000)
        diag("status=ok \(labels.isEmpty ? "no-buttons" : "buttons")", extra: " nodes=\(count) buttons=\(labels.count) \(ms)ms")

        if rules.log && labels != lastLabels {
            let added = labels.subtracting(lastLabels).sorted(), removed = lastLabels.subtracting(labels).sorted()
            var line = "\(Self.stamp()) nodes=\(count) \(ms)ms front=\(front)"
            if !added.isEmpty { line += "\n  + " + added.joined(separator: "\n  + ") }
            if !removed.isEmpty { line += "\n  - " + removed.joined(separator: "\n  - ") }
            appendLog(line + "\n")
        }
        lastLabels = labels

        let names = labels.map { String($0.split(separator: ":", maxSplits: 1).last ?? "") }
        let hit = { (rx: [NSRegularExpression]) in names.contains { n in rx.contains { $0.firstMatch(in: n, range: NSRange(n.startIndex..., in: n)) != nil } } }
        let state = hit(rules.waiting) ? "waiting" : hit(rules.working) ? "working" : ""
        report(state, "ok", front)
    }

    /// 状态有变化时记一行，方便排查（只在 log 打开时）
    private func diag(_ key: String, extra: String = "") {
        guard rules.log, key != lastDiag else { return }
        lastDiag = key
        appendLog("\(Self.stamp()) \(key)\(extra)\n")
    }

    private func report(_ state: String, _ status: String, _ front: Bool) {
        let key = "\(state)|\(status)|\(front)"
        guard key != lastReport else { return }
        lastReport = key
        DispatchQueue.main.async { [weak self] in self?.onChange?(state, status, front) }
    }

    /// 只收集按钮类控件的名字；跳过正文、图片、输入框，不读对话内容
    private static let buttonRoles: Set<String> = ["AXButton", "AXMenuButton", "AXPopUpButton", "AXCheckBox", "AXRadioButton"]
    private static let skipRoles: Set<String> = ["AXStaticText", "AXImage", "AXTextArea", "AXTextField", "AXHeading", "AXList", "AXListItem"]

    private func collect(_ el: AXUIElement, depth: Int, into labels: inout Set<String>, count: inout Int) {
        guard depth < 60, count < rules.maxNodes else { return }
        count += 1
        let role = string(el, kAXRoleAttribute) ?? ""
        if Self.skipRoles.contains(role) { return }
        if Self.buttonRoles.contains(role) {
            for attr in [kAXDescriptionAttribute, kAXTitleAttribute, kAXHelpAttribute] {
                if let s = string(el, attr)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty, s.count <= 40 {
                    labels.insert("\(role.dropFirst(2)):\(s)")
                    break
                }
            }
            return
        }
        for c in children(el, kAXChildrenAttribute) { collect(c, depth: depth + 1, into: &labels, count: &count) }
    }

    private func children(_ el: AXUIElement, _ attr: String) -> [AXUIElement] {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success, let arr = v as? [AXUIElement] else { return [] }
        return arr
    }

    private func string(_ el: AXUIElement, _ attr: String) -> String? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
        return v as? String
    }

    // MARK: - 规则 & 日志

    private func loadRules() {
        let stamp = (try? FileManager.default.attributesOfItem(atPath: rulesFile.path))?[.modificationDate] as? Date
        guard stamp != rulesStamp else { return }
        rulesStamp = stamp
        guard let data = try? Data(contentsOf: rulesFile),
              let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        let rx = { (k: String) in ((j[k] as? [String]) ?? []).compactMap { try? NSRegularExpression(pattern: $0, options: [.caseInsensitive]) } }
        rules = Rules(working: rx("working"), waiting: rx("waiting"), log: j["log"] as? Bool ?? false, maxNodes: j["maxNodes"] as? Int ?? 6000)
        lastReport = ""
    }

    private func appendLog(_ s: String) {
        guard let d = s.data(using: .utf8) else { return }
        if let h = try? FileHandle(forWritingTo: logFile) {
            h.seekToEndOfFile(); h.write(d); try? h.close()
            if let size = (try? FileManager.default.attributesOfItem(atPath: logFile.path))?[.size] as? Int, size > 2_000_000 {
                try? FileManager.default.removeItem(at: logFile)
            }
        } else {
            try? d.write(to: logFile)
        }
    }

    private static func stamp() -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; return f.string(from: Date())
    }
}
