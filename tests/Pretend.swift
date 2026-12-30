import Foundation

/// A pretended Mac with a clock of its own, in which things happen later.
class FakeMac: Mac {
    var now = 0.0, apps: [FakeApp], later: [(at: Double, what: () -> Void)] = []
    init(_ apps: FakeApp...) { self.apps = apps }
    func after(_ s: Double, _ what: @escaping () -> Void) { later.append((now + s, what)) }
    func sleep(_ s: Double) { now += s; let due = later.filter { $0.at <= now }; later.removeAll { $0.at <= now }; due.forEach { $0.what() } }
    var shown: [(FakeApp, CGRect)] = []
    func screen() -> [(app: Program, box: CGRect)] { shown.map { ($0.0, $0.1) } }
    var closed: [FakeApp] = [], away: [String] = [], files: Set<String> = [], count = 0, onCopy: (() -> Void)?
    var copied = "mine" { didSet { count += 1 } }
    func elsewhere() -> [String] { away }
    var bar: [Icon] = [], unfolds = 0, open: [(id: Int, program: Program)] = [], waits: [Double] = []
    func icons(everywhere: Bool) -> [Icon] { bar }
    func unfold(_ i: Icon, _ n: Int) -> Bool { guard n < 3 else { return false }; unfolds += 1; if n == unfoldsAt { (i.program as! FakeApp).tells = true }; return true }
    var unfoldsAt = 9, folds = 0
    func fold() { folds += 1 }
    func panels() -> [(id: Int, program: Program)] { open }
    func answers(within s: Double) { waits.append(s) }
    func room(at _: CGPoint) -> CGRect? { CGRect(x: 0, y: 30, width: 1000, height: 800) }
    func isFile(_ path: String) -> Bool { files.contains(path) }
    func clipboard() -> Any { copied }
    func copies() -> Int { count }
    func restore(_ old: Any) { copied = old as! String }
    func copy(file: String) { copied = file; onCopy?() }
    func program(_ name: String, opens: Bool) throws -> Program {
        if opens, let i = closed.firstIndex(where: { $0.name == name }) { let a = closed.remove(at: i); a.isNew = true; apps.append(a) }
        guard let app = apps.first(where: { $0.id == name || $0.name == name }) else { throw Stop(why: "does not run") }
        return app
    }
}

final class FakeApp: Program {
    var id: String, name: String, isRegular = true, isNew = false, wins: [FakeNode] = [], bar: FakeNode?, focus: FakeNode?, inFront = false, comes = true
    var typed: [(FakeNode?, String)] = [], keys: [Chord] = [], fronted = 0, hidden = false
    var onType: ((String) -> Void)?, onKey: (() -> Void)?
    var opened: [FakeNode] = [], over: FakeApp?, scrolled: [Way] = [], rights: [CGPoint] = [], drags: [(CGPoint, CGPoint)] = [], onScroll: ((Way) -> Void)?, onRight: (() -> Void)?, sendsOnBreak = false
    func menus() -> [Node] { opened }
    var painting: [Painted.Word]?
    func picture(in _: CGRect) -> Painted? { painting.map { Painted(words: $0, jpeg: Data([1, 2]), scale: 1) } }
    var isPanel = false, program: String? = "claude"
    func inTerminal() -> String? { program }
    var coarse = 0  // how often it only tells of the part around
    var tells = true
    func at(_ place: CGPoint) -> Node? {
        guard tells else { return nil }; if isPanel { return wins.first }
        func deepest(_ n: FakeNode) -> FakeNode? { guard !n.gone else { return nil }; for k in n.kids.reversed() { if let hit = deepest(k) { return hit } }; return n.box?.contains(place) == true ? n : nil }
        let hit = over == nil ? wins.compactMap(deepest).first : nil
        if coarse > 0, let up = hit?.above { coarse -= 1; return up }
        return hit
    }
    func rightClick(_ place: CGPoint) { rights.append(place); onRight?() }
    var clicks: [(CGPoint, How)] = [], letsGo = 0, onClick: (() -> Void)?
    func click(_ place: CGPoint, _ how: How, _: Double) { clicks.append((place, how)); onClick?() }
    func letGo() { letsGo += 1 }
    func scroll(_ way: Way, _ place: CGPoint, _: Double) { scrolled.append(way); onScroll?(way) }
    var drawn: [[CGPoint]] = []
    func draw(_ line: [CGPoint]) { drawn.append(line) }
    func drag(_ from: CGPoint, _ to: CGPoint, slowly: Bool) { drags.append((from, to)); slow = slowly; onDrag?() }
    var onDrag: (() -> Void)?, takes = true
    var slow = false
    var onSoft: (() -> Void)?
    func softReturn() { if let onSoft { return onSoft() }; if sendsOnBreak { focus?.facts.value = "" } else { focus?.put("\n") } }
    init(_ id: String, _ name: String, _ wins: FakeNode...) { self.id = id; self.name = name; self.wins = wins; wins.forEach { $0.adopt(self, nil) } }
    var hangs: (() -> Bool)?
    func answers() -> Bool { hangs?() != true }
    func windows() -> [Node] { hangs?() == true || hidden ? [] : wins }
    func menuBar() -> Node? { bar }
    func focused() -> Node? { focus }
    func isFront() -> Bool { inFront }
    func bringToFront() { fronted += 1; if comes { inFront = true; hidden = false } }
    func key(_ key: Chord) { keys.append(key); if let onKey { onKey() } else if key == Chord("delete"), let f = focus, f.facts.isField, f.range.length > 0 { f.put("") } }  // over a selection, as a field does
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
    var offers: [String] = [], done: [String] = []
    func extras() -> [String] { offers }
    func perform(_ x: String) -> Bool { done.append(x); return true }
    func focus() { if takesFocus { app?.focus = self } }
    var marks: ((Bool) -> Bool)?, breaks = 0  // a draft of paragraphs. That many of its letters are no places, so numbers do not fit
    func mark(end: Bool) -> Bool? { marks.map { m in let all = facts.text.utf16.count; range = NSRange(location: end ? all : 0, length: end ? 0 : all); return m(end) } }
    var onSelect: (() -> Bool)?  // whether it says already that it is selected
    func select(_ r: NSRange) -> Bool { if breaks > 0 { return false }; if takesSelect { range = r }; return takesSelect && onSelect?() ?? true }
    func insert(_ text: String) -> Bool { if takesInsert { put(text) }; return takesInsert }
    var takesWrite = true, count: Int?
    func letters() -> Int { count ?? facts.text.count }
    func write(_ text: String) -> Bool { if takesWrite { facts.value = text }; return takesWrite }
    func defaultButton() -> Node? { main }
    var page: String?, marked: String?, small = false, isFulls = false, fixed = false
    var onPlace: (() -> Void)?
    func place(_ b: CGRect) { if !fixed, !isFulls { box = b; onPlace?() } }
    func hide(_ yes: Bool) { small = yes }
    func isHidden() -> Bool { small }
    func full(_ yes: Bool) { isFulls = yes }
    func isFull() -> Bool { isFulls }
    var onClose: (() -> Void)?
    func close() -> Bool { onClose?(); return onClose != nil }
    func raise() { if let a = app, let i = a.wins.firstIndex(where: { $0 === self }) { a.wins.insert(a.wins.remove(at: i), at: 0) } }
    func address() -> String? { page }
    func selected() -> String? { marked }
    var day: Date?
    func date() -> Date? { day }
    func put(_ d: Date) -> Bool { day = d; return true }
    var limits: ClosedRange<Double>?, takesValue = true, stepSize = 1.0
    func ends() -> ClosedRange<Double>? { limits }
    func put(_ v: Double) -> Bool { if takesValue { facts.value = String(v) }; return takesValue }
    func nudge(up: Bool) -> Bool { guard let v = Double(facts.value ?? "") else { return false }; facts.value = String(v + (up ? stepSize : -stepSize)); return true }
}
