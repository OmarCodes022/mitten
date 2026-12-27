import AppKit
import ApplicationServices

/// The right side of the menu bar. In macOS 27, one program of macOS holds all icons, also those of other apps.
extension RealMac {
    private static let id = "com.apple.MenuBarAgent"
    private func agent() -> (app: NSRunningApplication, top: AXUIElement)? { Self.running().first { $0.bundleIdentifier == Self.id }.map { ($0, AXUIElementCreateApplication($0.processIdentifier)) } }

    func icons(everywhere: Bool) throws -> [Icon] {
        guard let agent = agent() else { return [] }
        var all: [Icon] = [], known: [pid_t: RealProgram] = [:]
        let own = RealProgram(agent.app, isPanel: true)
        func walk(_ e: AXUIElement, _ depth: Int) {
            guard depth < 5 else { return }
            for kid in e.elements(kAXChildrenAttribute) {
                let role = kid.get(kAXRoleAttribute) as? String
                if role == "AXApplication" {
                    var pid: pid_t = 0
                    guard AXUIElementGetPid(kid, &pid) == .success, let box = RealNode(e).frame(), let app = known[pid]?.app ?? NSRunningApplication(processIdentifier: pid) else { continue }
                    let program = known[pid] ?? RealProgram(app, isPanel: true)
                    known[pid] = program
                    all.append(Icon(name: kid.get(kAXTitleAttribute) as? String ?? program.name, program: program, place: CGPoint(x: box.midX, y: box.midY), node: nil))
                } else if role == "AXMenuBarItem", let box = RealNode(kid).frame() {
                    let name = [kAXDescriptionAttribute, kAXTitleAttribute].lazy.compactMap { kid.get($0) as? String }.first { !$0.isEmpty }
                    if let name { all.append(Icon(name: name, program: own, place: CGPoint(x: box.midX, y: box.midY), node: RealNode(kid))) }
                } else { walk(kid, depth + 1) }
            }
        }
        // It may be busy for a moment, for example while a menu closes. Seldom it tells nothing for up to a minute.
        let last = now + 4
        while all.isEmpty {
            var raw: AnyObject?
            if AXUIElementCopyAttributeValue(agent.top, kAXWindowsAttribute as CFString, &raw) == .success { bars(agent.top, everywhere).forEach { walk($0, 0) } }
            if all.isEmpty { if now > last { throw Stop(why: "the menu bar of macOS does not answer right now. That passes by itself, mostly within a minute") }; sleep(0.3) }
        }
        return all
    }
    /// macOS keeps one for each display and each desktop. Those of a display look the same, but only one of them is up to date.
    private func bars(_ top: AXUIElement, _ everywhere: Bool) -> [AXUIElement] {
        var had = Set<String>()
        return top.elements(kAXWindowsAttribute).filter { w in RealNode(w).frame().map { $0.height < 45 && (had.insert("\($0)").inserted || everywhere) } ?? false }
    }

    func unfold(_ icon: Icon, _ attempt: Int) -> Bool {
        if attempt < 2 { return toggleFolded() || attempt == 0 }  // once more, because it may just have folded them
        guard attempt == 2, let screen = room(at: icon.place) else { return false }
        // Over an app in full screen, the menu bar comes when the mouse goes to the top.
        if left == nil { left = CGEvent(source: nil)?.location }
        for y in [6.0, 3, 1, 0] { move(CGPoint(x: icon.place.x, y: screen.minY - 40 < icon.place.y ? icon.place.y - 15 + y : y)); sleep(0.05) }
        return true
    }
    func fold() { if let was = left { move(was); left = nil } }
    private func move(_ place: CGPoint) { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: place, mouseButton: .left)?.post(tap: .cghidEventTap) }

    /// The button that macOS shows next to the icons when there is no room for all of them.
    private func toggleFolded() -> Bool {
        guard let agent = agent() else { return false }
        let own = RealProgram(agent.app)
        for bar in bars(agent.top, true) {
            for part in bar.elements(kAXChildrenAttribute) {
                guard let button = ([part] + part.elements(kAXChildrenAttribute)).first(where: { $0.get(kAXRoleAttribute) as? String == "AXButton" }), let box = RealNode(button).frame(),
                      let there = own.at(CGPoint(x: box.midX, y: box.midY)) as? RealNode, there.it.get(kAXRoleAttribute) as? String == "AXButton" else { continue }
                return AXUIElementPerformAction(there.it, kAXPressAction as CFString) == .success
            }
        }
        return false
    }
    func panels() -> [(id: Int, program: Program)] {
        (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { w in
            guard let layer = w[kCGWindowLayer as String] as? Int, (1..<2_000).contains(layer), let id = w[kCGWindowNumber as String] as? Int, let pid = w[kCGWindowOwnerPID as String] as? pid_t,
                  let d = w[kCGWindowBounds as String] as? NSDictionary, let box = CGRect(dictionaryRepresentation: d), box.height > 40, box.width > 40,
                  let app = NSRunningApplication(processIdentifier: pid), app.bundleIdentifier != "com.apple.dock" else { return nil }
            return (id, RealProgram(app, isPanel: true))
        }
    }
    func answers(within seconds: Double) { AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), Float(seconds)) }
}
