import AppKit
import ApplicationServices

/// The real Mac, through the interface that screen readers use. It never asks for the right to use it: without it, it only says so.
final class RealMac: Mac {
    var now: Double { ProcessInfo.processInfo.systemUptime }
    func sleep(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds) }

    func program(_ name: String) throws -> Program {
        guard AXIsProcessTrusted() else { throw Stop(why: "macOS does not let this program control apps. The user can allow it in the System Settings, for the app that started it") }
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.5)  // for every element of this program
        let running = Self.running()
        let byID = running.filter { $0.bundleIdentifier?.lowercased() == name.lowercased() }
        var fit = byID.isEmpty ? running.filter { app in [app.localizedName, app.bundleURL?.deletingPathExtension().lastPathComponent].contains { $0.map { match($0, name) == 0 } ?? false } } : byID
        if fit.contains(where: { $0.activationPolicy == .regular }) { fit.removeAll { $0.activationPolicy != .regular } }
        guard fit.count == 1 else {
            throw Stop(why: fit.isEmpty ? "\"\(short(name))\" does not run. Open it with open -a first" : "\(fit.count) apps are called \"\(short(name))\". Use the id: \(fit.compactMap(\.bundleIdentifier).joined(separator: ", "))")
        }
        return RealProgram(fit[0])
    }

    /// macOS tells where windows are to everybody, but not what is in them.
    func screen() throws -> [(app: Program, box: CGRect)] {
        guard AXIsProcessTrusted() else { throw Stop(why: "macOS does not let this program see apps. The user can allow it in the System Settings, for the app that started it") }
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.4)  // one busy app must not hold up all others
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var known: [pid_t: RealProgram] = [:]
        return all.compactMap { w in
            guard let pid = w[kCGWindowOwnerPID as String] as? pid_t, let d = w[kCGWindowBounds as String] as? NSDictionary, let box = CGRect(dictionaryRepresentation: d), box.width > 60, box.height > 60,
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05, let layer = w[kCGWindowLayer as String] as? Int, let app = known[pid]?.app ?? NSRunningApplication(processIdentifier: pid),
                  layer == 0 && app.activationPolicy != .prohibited || Self.asks(app) else { return nil }
            let program = known[pid] ?? RealProgram(app)
            known[pid] = program
            return (program, box)
        }
    }
    /// The programs of macOS that ask something. Their windows lie above all others.
    private static func asks(_ app: NSRunningApplication) -> Bool { ["com.apple.UserNotificationCenter", "com.apple.SecurityAgent", "com.apple.accessibility.universalAccessAuthWarn", "com.apple.coreservices.uiagent", "com.apple.LocalAuthentication.UIAgent"].contains(app.bundleIdentifier ?? "") }

    /// Asked process by process. The list of NSWorkspace stands still in a program without windows, so apps opened later are missing in it.
    private static func running() -> [NSRunningApplication] {
        var pids = [pid_t](repeating: 0, count: 8_192)
        let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
        return pids.prefix(max(0, count)).filter { $0 > 0 }.compactMap(NSRunningApplication.init(processIdentifier:)).filter { !$0.isTerminated }
    }
}

final class RealProgram: Program {
    let app: NSRunningApplication
    private let top: AXUIElement
    private let keys = CGEventSource(stateID: .privateState)  // so that a key the user holds does not count
    init(_ app: NSRunningApplication) {
        self.app = app
        top = AXUIElementCreateApplication(app.processIdentifier)
    }
    var id: String { app.bundleIdentifier ?? "" }
    var name: String { app.localizedName ?? id }
    var isRegular: Bool { app.activationPolicy == .regular }

    /// Apps made with Chromium only build the tree of their page when asked. All others say no to the first, and are not sent the second.
    private lazy var wakesWeb: Void = {
        if AXUIElementSetAttributeValue(top, "AXManualAccessibility" as CFString, kCFBooleanTrue) == .attributeUnsupported, isChromium {
            AXUIElementSetAttributeValue(top, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
        _ = top.get(kAXRoleAttribute)
    }()
    private var isChromium: Bool {
        let parts = app.bundleURL.flatMap { try? FileManager.default.contentsOfDirectory(atPath: $0.appendingPathComponent("Contents/Frameworks").path) } ?? []
        return parts.contains { p in ["Chrom", "Electron", "Brave Browser", "Microsoft Edge", "Vivaldi", "ArcCore"].contains { p.contains($0) } }
    }

    func windows() throws -> [Node] {
        _ = wakesWeb
        var all: [AXUIElement] = []
        for w in [top.element(kAXFocusedWindowAttribute), top.element(kAXMainWindowAttribute)].compactMap({ $0 }) + top.elements(kAXWindowsAttribute) where !all.contains(where: { CFEqual($0, w) }) { all.append(w) }
        return all.map(RealNode.init)
    }
    func menuBar() -> Node? { top.element(kAXMenuBarAttribute).map(RealNode.init) }
    func focused() -> Node? { top.element(kAXFocusedUIElementAttribute).map(RealNode.init) }
    func isFront() -> Bool { top.get(kAXFrontmostAttribute) as? Bool ?? false }
    func bringToFront() {
        app.activate()
        AXUIElementSetAttributeValue(top, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    }

    func key(_ key: Key) { post([.enter: 36, .escape: 53, .up: 126, .down: 125, .left: 123, .right: 124][key]!, nil) }
    func type(_ text: String) { post(0, Array(text.utf16)) }
    func softReturn() { post(36, nil, .maskShift) }

    func menus() -> [Node] { top.elements(kAXChildrenAttribute).filter { $0.get(kAXRoleAttribute) as? String == kAXMenuRole }.map(RealNode.init) }
    func at(_ place: CGPoint) -> Node? {
        var found: AXUIElement?, pid: pid_t = 0
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(place.x), Float(place.y), &found) == .success, let found, AXUIElementGetPid(found, &pid) == .success, pid == app.processIdentifier else { return nil }
        return RealNode(found)
    }
    /// Programs only listen to the one mouse there is for these. So it goes there for a moment, and back to where the user had it.
    private func borrow(_ work: (_ mouse: (CGEventType, CGPoint, CGMouseButton) -> Void) -> Void) {
        let was = CGEvent(source: nil)?.location
        func mouse(_ kind: CGEventType, _ place: CGPoint, _ button: CGMouseButton) {
            CGEvent(mouseEventSource: keys, mouseType: kind, mouseCursorPosition: place, mouseButton: button)?.post(tap: .cghidEventTap)
            Thread.sleep(forTimeInterval: 0.02)
        }
        work(mouse)
        if let was { mouse(.mouseMoved, was, .left) }
    }
    func rightClick(_ place: CGPoint) {
        borrow { mouse in mouse(.mouseMoved, place, .left); mouse(.rightMouseDown, place, .right); mouse(.rightMouseUp, place, .right) }
    }
    func scroll(_ way: Way, _ place: CGPoint) {
        let step: Int32 = 60, (y, x): (Int32, Int32) = switch way { case .up: (step, 0); case .down: (-step, 0); case .left: (0, step); case .right: (0, -step) }
        borrow { mouse in
            mouse(.mouseMoved, place, .left)
            for _ in 0..<5 {
                CGEvent(scrollWheelEvent2Source: keys, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0)?.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: 0.02)
            }
        }
    }
    func drag(_ from: CGPoint, _ to: CGPoint) {
        borrow { mouse in
            mouse(.mouseMoved, from, .left); mouse(.leftMouseDown, from, .left)
            Thread.sleep(forTimeInterval: 0.12)
            for n in 1...16 { let part = Double(n) / 16; mouse(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part), .left) }
            Thread.sleep(forTimeInterval: 0.15)
            mouse(.leftMouseUp, to, .left)
        }
    }
    private func post(_ code: CGKeyCode, _ text: [UniChar]?, _ flags: CGEventFlags = []) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: keys, virtualKey: code, keyDown: down) else { return }
            event.flags = flags
            if let text { event.keyboardSetUnicodeString(stringLength: text.count, unicodeString: text) }
            event.postToPid(app.processIdentifier)
        }
    }
}
