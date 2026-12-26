import Foundation

/// A pretended Mac with a clock of its own, in which things happen later.
final class FakeMac: Mac {
    var now = 0.0, apps: [FakeApp], later: [(at: Double, what: () -> Void)] = []
    init(_ apps: FakeApp...) { self.apps = apps }
    func after(_ s: Double, _ what: @escaping () -> Void) { later.append((now + s, what)) }
    func sleep(_ s: Double) { now += s; let due = later.filter { $0.at <= now }; later.removeAll { $0.at <= now }; due.forEach { $0.what() } }
    var shown: [(FakeApp, CGRect)] = []
    func screen() -> [(app: Program, box: CGRect)] { shown.map { ($0.0, $0.1) } }
    func program(_ name: String) throws -> Program {
        guard let app = apps.first(where: { $0.id == name || $0.name == name }) else { throw Stop(why: "does not run") }
        return app
    }
}

final class FakeApp: Program {
    var id: String, name: String, isRegular = true, wins: [FakeNode] = [], bar: FakeNode?, focus: FakeNode?, inFront = false, comes = true
    var typed: [(FakeNode?, String)] = [], keys: [Key] = [], fronted = 0, hidden = false
    var onType: ((String) -> Void)?, onKey: (() -> Void)?
    var opened: [FakeNode] = [], over: FakeApp?, scrolled: [Way] = [], rights: [CGPoint] = [], drags: [(CGPoint, CGPoint)] = [], onScroll: ((Way) -> Void)?, onRight: (() -> Void)?, sendsOnBreak = false
    func menus() -> [Node] { opened }
    func at(_ place: CGPoint) -> Node? {
        func deepest(_ n: FakeNode) -> FakeNode? { guard !n.gone else { return nil }; for k in n.kids.reversed() { if let hit = deepest(k) { return hit } }; return n.box?.contains(place) == true ? n : nil }
        return over == nil ? wins.compactMap(deepest).first : nil
    }
    func rightClick(_ place: CGPoint) { rights.append(place); onRight?() }
    func scroll(_ way: Way, _ place: CGPoint) { scrolled.append(way); onScroll?(way) }
    func drag(_ from: CGPoint, _ to: CGPoint) { drags.append((from, to)) }
    func softReturn() { if sendsOnBreak { focus?.facts.value = "" } else { focus?.put("\n") } }
    init(_ id: String, _ name: String, _ wins: FakeNode...) { self.id = id; self.name = name; self.wins = wins; wins.forEach { $0.adopt(self, nil) } }
    func windows() -> [Node] { hidden ? [] : wins }
    func menuBar() -> Node? { bar }
    func focused() -> Node? { focus }
    func isFront() -> Bool { inFront }
    func bringToFront() { fronted += 1; if comes { inFront = true; hidden = false } }
    func key(_ key: Key) { keys.append(key); onKey?() }
    /// As on a Mac: the keys go to whatever has the focus.
    func type(_ text: String) {
        typed.append((focus, text))
        if let f = focus, f.takesKeys { f.put(text) }
        onType?(text)
    }
}

final class FakeNode: Node {
    var facts: Facts, kids: [FakeNode], pressable: Bool, pressed = 0, result = Pressed.yes, gone = false
    var takesFocus = true, takesInsert = true, takesKeys = true, takesSelect = true, main: FakeNode?, range = NSRange(location: 0, length: 0)
    var onPress: (() -> Void)?, onRead: (() -> Void)?
    weak var app: FakeApp?; weak var above: FakeNode?; var box: CGRect?
    func frame() -> CGRect? { box }
    func at(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> FakeNode { box = CGRect(x: x, y: y, width: w, height: h); return self }
    init(_ role: String, _ name: String? = nil, press: Bool? = nil, value: String? = nil, sub: String = "", hint: String? = nil, _ kids: [FakeNode] = []) {
        facts = Facts(role: "AX" + role, subrole: sub, names: name.map { [$0] } ?? [], hints: hint.map { [$0] } ?? [], value: value)
        pressable = press ?? Facts.controls.contains("AX" + role); self.kids = kids
        if facts.isField, value == nil { facts.value = "" }
    }
    func adopt(_ app: FakeApp, _ above: FakeNode?) { self.app = app; self.above = above; kids.forEach { $0.adopt(app, self) } }
    func add(_ node: FakeNode) { kids.append(node); node.adopt(app!, self) }
    func put(_ text: String) {
        facts.value = ((facts.value ?? "") as NSString).replacingCharacters(in: range, with: text); range = NSRange(location: range.location + text.utf16.count, length: 0)
    }
    var busy: (() -> Bool)?
    func read() throws -> (facts: Facts, children: [Node])? { if busy?() == true { throw Stop(why: Stop.busy) }; onRead?(); var f = facts; f.box = box; return gone ? nil : (f, kids.filter { !$0.gone }) }
    func isSame(_ other: Node) -> Bool { other === self }
    func parent() -> Node? { above }
    func canPress() -> Bool { pressable }
    func press() -> Pressed { pressed += 1; onPress?(); return result }
    var onMenu: (() -> Void)?, revealed = 0
    func showMenu() -> Pressed { onMenu?(); return onMenu == nil ? .no : .yes }
    func reveal() { revealed += 1 }
    func focus() { if takesFocus { app?.focus = self } }
    func select(_ r: NSRange) -> Bool { if takesSelect { range = r }; return takesSelect }
    func insert(_ text: String) -> Bool { if takesInsert { put(text) }; return takesInsert }
    func defaultButton() -> Node? { main }
}
