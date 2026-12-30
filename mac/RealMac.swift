import AppKit
import ApplicationServices

/// The real Mac, through the interface that screen readers use. It never asks for the right to use it: without it, it only says so.
final class RealMac: Mac {
    var now: Double { ProcessInfo.processInfo.systemUptime }
    func sleep(_ seconds: Double) { Thread.sleep(forTimeInterval: seconds) }

    func program(_ name: String, opens: Bool) throws -> Program {
        guard AXIsProcessTrusted() else { throw Stop(why: "macOS does not let this program control apps. The user can allow it in the System Settings, for the app that started it") }
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.5)  // for every element of this program
        let running = Self.running()
        let byID = running.filter { $0.bundleIdentifier?.lowercased() == name.lowercased() }
        var fit = byID.isEmpty ? running.filter { app in [app.localizedName, app.bundleURL?.deletingPathExtension().lastPathComponent].contains { $0.map { match($0, name) == 0 } ?? false } } : byID
        if fit.contains(where: { $0.activationPolicy == .regular }) { fit.removeAll { $0.activationPolicy != .regular } }
        var isNew = false
        if fit.isEmpty, opens, let app = Installed.open(name) { fit = [app]; isNew = true }
        guard fit.count == 1 else {
            throw Stop(why: fit.isEmpty ? "\"\(short(name))\" does not run" + (opens ? ", and no app of that name was found" : ". With steps it is opened by itself") : "\(fit.count) apps are called \"\(short(name))\". Use the id: \(fit.compactMap(\.bundleIdentifier).joined(separator: ", "))")
        }
        return RealProgram(fit[0], isNew: isNew)
    }

    /// macOS tells where windows are to everybody, but not what is in them.
    func screen() throws -> [(app: Program, box: CGRect)] {
        guard AXIsProcessTrusted() else { throw Stop(why: "macOS does not let this program see apps. The user can allow it in the System Settings, for the app that started it") }
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.4)  // one busy app must not hold up all others
        away.async { self.names = Self.hidden() }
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
    /// Asked while the windows here are read, so that it costs no time.
    var left: CGPoint?  // where the mouse was, while it holds a hidden menu bar open
    private let away = DispatchQueue(label: "elsewhere"); private var names: [String] = []
    func elsewhere() -> [String] { away.sync { names } }
    private static func hidden() -> [String] {
        let all = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        let pids = Set(all.compactMap { w -> pid_t? in
            guard w[kCGWindowIsOnscreen as String] == nil, w[kCGWindowLayer as String] as? Int == 0, let d = w[kCGWindowBounds as String] as? NSDictionary, let box = CGRect(dictionaryRepresentation: d), box.width > 200, box.height > 150 else { return nil }
            return w[kCGWindowOwnerPID as String] as? pid_t
        })
        // Many apps keep windows that nobody ever sees, so the app is asked whether it has one.
        return pids.compactMap(NSRunningApplication.init(processIdentifier:)).filter { app in app.activationPolicy == .regular && !app.isHidden && !AXUIElementCreateApplication(app.processIdentifier).elements(kAXWindowsAttribute).isEmpty }.compactMap(\.localizedName).sorted()
    }
    /// Counted from the top, as everything else here.
    func room(at place: CGPoint) -> CGRect? {
        guard let first = NSScreen.screens.first else { return nil }
        let all = NSScreen.screens.map { s in (whole: Self.flip(s.frame, first), free: Self.flip(s.visibleFrame, first)) }
        return (all.first { $0.whole.contains(place) } ?? all.first)?.free
    }
    private static func flip(_ r: CGRect, _ first: NSScreen) -> CGRect { CGRect(x: r.minX, y: first.frame.height - r.maxY, width: r.width, height: r.height) }
    func isFile(_ path: String) -> Bool { FileManager.default.fileExists(atPath: path) }
    func clipboard() -> Any {
        (NSPasteboard.general.pasteboardItems ?? []).map { item in Dictionary(uniqueKeysWithValues: item.types.compactMap { t in item.data(forType: t).map { (t, $0) } }) }
    }
    func copies() -> Int { NSPasteboard.general.changeCount }
    func restore(_ old: Any) {
        guard let old = old as? [[NSPasteboard.PasteboardType: Data]] else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(old.map { d in let item = NSPasteboardItem(); d.forEach { item.setData($1, forType: $0) }; return item })
    }
    func copy(file: String) { NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([URL(fileURLWithPath: file) as NSURL]) }
    /// The programs of macOS that ask something. Their windows lie above all others.
    private static func asks(_ app: NSRunningApplication) -> Bool { ["com.apple.UserNotificationCenter", "com.apple.SecurityAgent", "com.apple.accessibility.universalAccessAuthWarn", "com.apple.coreservices.uiagent", "com.apple.LocalAuthentication.UIAgent"].contains(app.bundleIdentifier ?? "") }

    /// Asked process by process. The list of NSWorkspace stands still in a program without windows, so apps opened later are missing in it.
    static func running() -> [NSRunningApplication] {
        var pids = [pid_t](repeating: 0, count: 8_192)
        let count = Int(proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size)))
        return pids.prefix(max(0, count)).filter { $0 > 0 }.compactMap(NSRunningApplication.init(processIdentifier:)).filter { !$0.isTerminated }
    }
}

final class RealProgram: Program {
    let app: NSRunningApplication
    private let top: AXUIElement
    private var left: (was: CGPoint, to: CGPoint)?  // where the mouse was, and where hover has left it
    private let keys = CGEventSource(stateID: .privateState)  // so that a key the user holds does not count
    let isNew: Bool, isPanel: Bool
    init(_ app: NSRunningApplication, isNew: Bool = false, isPanel: Bool = false) {
        self.app = app; self.isNew = isNew; self.isPanel = isPanel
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

    func answers() -> Bool {
        var role: AnyObject?
        return AXUIElementCopyAttributeValue(top, kAXRoleAttribute as CFString, &role) != .cannotComplete || kill(app.processIdentifier, 0) != 0
    }
    func windows() throws -> [Node] {
        _ = wakesWeb
        var all: [AXUIElement] = []
        for w in [top.element(kAXFocusedWindowAttribute), top.element(kAXMainWindowAttribute)].compactMap({ $0 }) + top.elements(kAXWindowsAttribute) where !all.contains(where: { CFEqual($0, w) }) { all.append(w) }
        guard isPanel else { return all.map(RealNode.init) }
        // The menu of an icon lies in no window. Widgets on the desktop belong to the same program as the notifications.
        let open = top.element("AXExtrasMenuBar")?.elements(kAXChildrenAttribute).flatMap { $0.elements(kAXChildrenAttribute) } ?? []
        return (open.isEmpty ? all.filter { ($0.get(kAXSubroleAttribute) as? String) != "AXUnknown" || app.bundleIdentifier != "com.apple.notificationcenterui" } : open).map(RealNode.init)
    }
    func menuBar() -> Node? { top.element(kAXMenuBarAttribute).map(RealNode.init) }
    func focused() -> Node? { top.element(kAXFocusedUIElementAttribute).map(RealNode.init) }
    func isFront() -> Bool { top.get(kAXFrontmostAttribute) as? Bool ?? false }
    func bringToFront() {
        app.activate()
        AXUIElementSetAttributeValue(top, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    }

    private static let codes: [String: CGKeyCode] = ["return": 36, "escape": 53, "tab": 48, "space": 49, "delete": 51, "forward_delete": 117, "up": 126, "down": 125, "left": 123, "right": 124, "home": 115, "end": 119, "page_up": 116, "page_down": 121,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111, "f13": 105, "f14": 107, "f15": 113, "f16": 106, "f17": 64, "f18": 79, "f19": 80, "f20": 90]
    private static let flags: [Chord.Held: CGEventFlags] = [.cmd: .maskCommand, .shift: .maskShift, .option: .maskAlternate, .control: .maskControl]
    func key(_ chord: Chord) {
        var held = chord.held.reduce(into: CGEventFlags()) { $0.insert(Self.flags[$1]!) }
        if let code = Self.codes[chord.key] {
            if ["up", "down", "left", "right"].contains(chord.key) { held.formUnion([.maskNumericPad, .maskSecondaryFn]) }
            return post(code, nil, held, chord.seconds)
        }
        guard let (code, needsShift) = Layout.key(for: chord.key) else { return post(0, Array(chord.key.utf16), held) }
        post(code, nil, needsShift ? held.union(.maskShift) : held, chord.seconds)
    }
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
    func click(_ place: CGPoint, _ how: How, _ seconds: Double) {
        if how == .right { return rightClick(place) }
        if how == .hover {
            if left == nil { left = CGEvent(source: nil).map { (was: $0.location, to: place) } } else { left?.to = place }
            for off in [2.0, 1, 0] { CGEvent(mouseEventSource: keys, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: place.x + off, y: place.y), mouseButton: .left)?.post(tap: .cghidEventTap); Thread.sleep(forTimeInterval: 0.03) }
            return Thread.sleep(forTimeInterval: 0.25)
        }
        let held = [How.cmd: Chord.Held.cmd, .shift: .shift, .option: .option][how].flatMap { Self.flags[$0] } ?? []
        borrow { mouse in
            mouse(.mouseMoved, place, .left)
            for n in 1...(how == .double ? 2 : how == .triple ? 3 : 1) {
                for kind in [CGEventType.leftMouseDown, .leftMouseUp] {
                    if kind == .leftMouseUp { Thread.sleep(forTimeInterval: max(0.05, seconds)) }  // lists miss clicks that are shorter than a hand can do
                    guard let e = CGEvent(mouseEventSource: keys, mouseType: kind, mouseCursorPosition: place, mouseButton: .left) else { continue }
                    e.setIntegerValueField(.mouseEventClickState, value: Int64(n)); e.flags = held
                    e.post(tap: .cghidEventTap); Thread.sleep(forTimeInterval: 0.03)
                }
            }
        }
    }
    /// Only when nobody has moved the mouse since.
    func letGo() {
        guard let l = left else { return }
        left = nil
        if let now = CGEvent(source: nil)?.location, abs(now.x - l.to.x) < 3, abs(now.y - l.to.y) < 3 { CGEvent(mouseEventSource: keys, mouseType: .mouseMoved, mouseCursorPosition: l.was, mouseButton: .left)?.post(tap: .cghidEventTap) }
    }
    func scroll(_ way: Way, _ place: CGPoint, _ far: Double) {
        let step = Int32(max(1, far / 5)), (y, x): (Int32, Int32) = switch way { case .up: (step, 0); case .down: (-step, 0); case .left: (0, step); case .right: (0, -step) }
        borrow { mouse in
            mouse(.mouseMoved, place, .left)
            for _ in 0..<5 {
                CGEvent(scrollWheelEvent2Source: keys, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0)?.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: 0.02)
            }
        }
    }
    func draw(_ line: [CGPoint]) {
        borrow { mouse in
            mouse(.mouseMoved, line[0], .left); mouse(.leftMouseDown, line[0], .left)
            for (a, b) in zip(line, line.dropFirst()) {
                let parts = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 12))
                for n in 1...parts { let p = Double(n) / Double(parts); mouse(.leftMouseDragged, CGPoint(x: a.x + (b.x - a.x) * p, y: a.y + (b.y - a.y) * p), .left) }
            }
            mouse(.leftMouseUp, line[line.count - 1], .left)
        }
    }
    func drag(_ from: CGPoint, _ to: CGPoint, slowly: Bool) {
        borrow { mouse in
            mouse(.mouseMoved, from, .left); mouse(.leftMouseDown, from, .left)
            Thread.sleep(forTimeInterval: 0.12)
            for n in 1...16 { let part = Double(n) / 16; mouse(.leftMouseDragged, CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part), .left); if slowly { Thread.sleep(forTimeInterval: 0.02) } }
            if slowly { for n in 0..<6 { mouse(.leftMouseDragged, CGPoint(x: to.x + Double(n % 2), y: to.y), .left); Thread.sleep(forTimeInterval: 0.08) } }
            Thread.sleep(forTimeInterval: 0.15)
            mouse(.leftMouseUp, to, .left)
        }
    }
    private func post(_ code: CGKeyCode, _ text: [UniChar]?, _ flags: CGEventFlags = [], _ seconds: Double = 0) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: keys, virtualKey: code, keyDown: down) else { return }
            event.flags = flags
            if let text { event.keyboardSetUnicodeString(stringLength: text.count, unicodeString: text) }
            event.postToPid(app.processIdentifier)
            if down, seconds > 0 { Thread.sleep(forTimeInterval: seconds) }
        }
    }
}
