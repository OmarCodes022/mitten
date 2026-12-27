import CoreGraphics
import Foundation

/// Step 1 of Mitten 2: keys, clicks by place, and values.
func lookTests() {
    let mail = String(repeating: "word ", count: 60) + "pineapple", text = N("StaticText", mail).at(10, 50, 400, 100), b = N("Button", "Reply").at(10, 10, 40, 20)
    let page = N("WebArea", nil, [b, text, N("Group", "Totals", [N("StaticText", "Invoice 42").at(10, 200, 80, 20)])]), secret = N("TextField", "Password", value: "invoice", sub: "AXSecureTextField"), a = FakeApp("x.z", "Z", N("Window", "Z", [page, secret]).at(0, 0, 500, 500)), m = FakeMac(a), kept = Memory()
    func see(_ d: [String: Any]) -> String { do { return Act(m, kept).run(try Job(d.merging(["steps": []]) { a, _ in a })).text } catch { return (error as! Stop).why } }
    check("short stays short", !see(["app": "Z"]).contains("pineapple")); check("all of it", see(["app": "Z", "show": "all"]).contains("pineapple")); check("in the order of the page", { let t = see(["app": "Z", "show": "all"]); return t.range(of: "Reply")!.lowerBound < t.range(of: "pineapple")!.lowerBound }())
    let f = see(["app": "Z", "find": "invoice"]); check("where it stands", f.contains("Invoice 42") && f.contains("at 50,210") && f.contains("in group \"Totals\"") && !f.contains("Reply"), f); check("nothing of a secret", !f.contains("password"), f)
    check("nowhere", see(["app": "Z", "find": "zebra"]).contains("nowhere")); m.shown = [(a, CGRect(x: 0, y: 0, width: 500, height: 500))]; check("on the whole screen", see(["find": "invoice"]).contains("Invoice 42") && see(["show": "all"]).contains("pineapple"))
    _ = see(["app": "Z"]); check("nothing new", see(["app": "Z", "show": "changes"]).contains("the same as")); page.add(N("Button", "Undo")); b.gone = true
    let c = see(["app": "Z", "show": "changes"]); check("what is new and what is gone", c.contains("+ button \"Undo\"") && c.contains("- button \"Reply\"") && !c.contains("Invoice"), c)
    check("no address, no selection", !see(["app": "Z"]).contains("selected") && !see(["app": "Z"]).contains("address"))
    page.page = "https://example.org/a"; page.marked = "these words"; a.focus = page; let s = see(["app": "Z"]); check("what is selected, and where", s.contains("selected: \"these words\"") && s.contains("address: https://example.org/a"), s)
    secret.marked = "hunter2"; a.focus = secret; check("never of a password", !see(["app": "Z"]).contains("hunter2"))
    let r = Act(m, kept).run(try! Job(["app": "Z", "steps": [["press": "Undo"]], "show": "all"])); check("after the steps", !r.failed && r.text.contains("Done: 1 step") && r.text.contains("pineapple"), r.text)
    let menu = N("Menu", nil, [N("MenuItem", "Rename")]); a.opened = [menu]; check("an open menu is new", see(["app": "Z", "show": "changes"]).contains("+ menuitem \"Rename\""))
}

func waitTests() {
    func make(_ kids: [N], id: String = "x.z", name: String = "Z") -> (FakeMac, FakeApp) { let a = FakeApp(id, name, N("Window", name, kids)); return (FakeMac(a), a) }
    do { let (m, a) = make([N("StaticText", "Loading 3 files")]); m.after(200) { a.wins[0].kids = []; a.wins[0].add(N("StaticText", "Finished")) }
        works("minutes until it is there", job(m, "Z", [["wait": "Finished", "seconds": 300]]), m.now > 199 && m.now < 203) }
    do { let l = N("StaticText", "Loading 3 files"), (m, _) = make([l]); m.after(20) { l.gone = true }; works("until it is gone", job(m, "Z", [["gone": "Loading"]]), m.now > 19 && m.now < 22) }
    do { let (m, _) = make([N("StaticText", "Loading")]); stops("never there", job(m, "Z", [["wait": "Finished", "seconds": 10]]), "after 10 seconds \"Finished\" is not there"); stops("never gone", job(m, "Z", [["gone": "Loading", "seconds": 10]]), "is still there"); check("no longer than said", m.now < 23) }
    do { let (m, _) = make([N("StaticText", "x")]); var off = false; m.after(5) { off = true }; stops("called off while it waits", job(m, "Z", [["wait": "y", "seconds": 600]], stopped: { off }), "called off"); check("at once", m.now < 7) }
    stops("too long", job(FakeMac(), "Z", [["wait": "y", "seconds": 601]]), "1 to 600"); stops("seconds alone", job(FakeMac(), "Z", [["press": "y", "seconds": 5]]), "belongs to wait")
    do { let b = N("Button", "Play"), a = FakeApp("x.m", "M", N("Window", "M", [b])), m = FakeMac(); m.closed = [a]; a.hidden = true; a.comes = false; m.after(6) { a.hidden = false }; a.inFront = true
        stops("looking opens nothing", job(m, "M", []), "does not run"); works("a step opens it, and waits for its window", job(m, "M", [["press": "Play"]]), b.pressed == 1 && m.now >= 6) }
    for n in ["Clear", "Clear search", "Archive", "Print", "Quit"] { check("goes through: \(n)", Rules.judge([n]) == .fine) }
    for n in ["Clear history", "Clear all", "Reset", "Sign out", "Reply", "Follow", "Empty Trash", "Leeren und schließen"] { check("needs a word: \(n)", Rules.judge([n]) != .fine) }
    for n in ["Wi-Fi", "Bluetooth", "Notifications", "Language & Region", "Date & Time", "Storage", "WLAN"] { let b = N("Button", "Fine"), (m, _) = make([b], id: "com.apple.systempreferences", name: n); works("a free page: \(n)", job(m, n, [["press": "Fine"]]), b.pressed == 1) }
    for n in ["Lock Screen", "Network", "VPN", "Internet Accounts", "AirDrop & Handoff", "Wallet & Apple Pay", "Family", "Apple Account"] { let b = N("Button", "Fine"), (m, _) = make([b], id: "com.apple.systempreferences", name: n); stops("a page of the user: \(n)", job(m, n, [["press": "Fine"]]), "only the user presses"); check("nothing", b.pressed == 0) }
    check("a hundred steps", (try? Job(["app": "Z", "steps": Array(repeating: ["press": "a"], count: 100)])) != nil && (try? Job(["app": "Z", "steps": Array(repeating: ["press": "a"], count: 101)])) == nil)
}

func handTests() {
    func app(_ kids: [N], _ name: String = "Z") -> (FakeMac, FakeApp) {
        let a = FakeApp("x.z", "Z", N("Window", name, kids).at(0, 0, 500, 500)); return (FakeMac(a), a)
    }
    // Keys
    for (text, words) in [("cmd+s", "cmd+s"), ("SHIFT+Cmd+S", "cmd+shift+s"), ("f5", "f5"), ("cmd++", "cmd++"), ("page_down", "page_down")] { check("read: \(text)", Chord(text)?.words == words, Chord(text)?.words ?? "nil") }
    for bad in ["a", "shift+a", "", "cmd", "cmd+", "+", "hyper+a", "cmd+ab", "cmd+f21", "cmd+\n"] { check("no key: \(bad)", Chord(bad) == nil) }
    do { let (m, a) = app([N("Button", "Fine")]); works("a shortcut", job(m, "Z", [["key": "cmd+s"]]), a.keys == [Chord("s", [.cmd])] && a.fronted == 1); works("five times", job(m, "Z", [["key": "down", "times": 5]]), a.keys.count == 6) }
    for (key, why) in [("cmd+q", "effect"), ("cmd+shift+d", "effect"), ("cmd+option+escape", "effect"), ("cmd+return", "effect: send"), ("cmd+delete", "effect: delete"), ("delete", "effect: delete"), ("return", "nobody knows"), ("space", "nobody knows"), ("control+down", "effect")] {
        let (m, a) = app([N("Button", "Fine")]); if key != "cmd+option+escape" { stops("not without a word: \(key)", job(m, "Z", [["key": key]]), why); check("no key went out", a.keys.isEmpty) } }
    do { let (m, a) = app([N("Button", "Fine")]); works("said what it does", job(m, "Z", [["key": "cmd+q", "effect": "none"]]), a.keys.count == 1); works("delete, said so", job(m, "Z", [["key": "cmd+delete", "effect": "delete"]]), a.keys.count == 2) }
    do { let (m, a) = app([N("Button", "Allow"), N("StaticText", "Z wants to use your camera")]); works("saving answers nothing", job(m, "Z", [["key": "cmd+s"]]), a.keys.count == 1); a.keys = []; for k in ["cmd+w", "f5", "return", "space", "tab", "escape", "down"] { stops("a question for a permission: \(k)", job(m, "Z", [["key": k, "effect": "none"]]), "permission") }; check("no key at all", a.keys.isEmpty) }
    do { let b = N("Button", "Delete all"), (m, a) = app([b]); a.focus = b; stops("space on a button that deletes", job(m, "Z", [["key": "space"]]), "effect: delete"); stops("nor said to be nothing", job(m, "Z", [["key": "return", "effect": "none"]]), "effect: delete"); check("none", a.keys.isEmpty) }
    do { let b = N("Button", "Play"), (m, a) = app([b]); a.focus = b; works("space on a harmless one", job(m, "Z", [["key": "space"]]), a.keys.count == 1) }
    do { let f = N("TextArea", "Message"), (m, a) = app([f]); a.focus = f; stops("return where a message stands", job(m, "Z", [["key": "return"]]), "may send"); works("delete in a field", job(m, "Z", [["key": "delete", "times": 3]]), a.keys.count == 3) }
    do { let f = N("TextField", "Password", sub: "AXSecureTextField"), (m, a) = app([f]); a.focus = f; stops("no paste into a password", job(m, "Z", [["key": "cmd+v"]]), "for a secret"); check("none", a.keys.isEmpty) }
    do { let f = N("TextArea", "shell", value: "Do you want to proceed?\n1. Yes"), a = FakeApp("com.apple.Terminal", "Terminal", N("Window", "T", [f])), m = FakeMac(a); a.focus = f; for k in ["return", "cmd+v", "down", "tab"] { stops("a terminal that asks: \(k)", job(m, "Terminal", [["key": k, "effect": "none"]]), "asks for a permission") }; check("none", a.keys.isEmpty) }
    do { let (m, a) = app([N("Button", "Fine")]); a.onKey = { a.inFront = false }; stops("another window comes in between", job(m, "Z", [["key": "down", "times": 4]]), "after 1 times"); check("only one", a.keys.count == 1) }

    // Clicks
    do { let b = N("Button", "Fine").at(10, 10, 40, 20), (m, a) = app([b]); for h in How.allCases { works("with the mouse: \(h)", job(m, "Z", [["press": "Fine", "how": h.rawValue]]), a.clicks.last?.1 == h && a.clicks.last?.0 == CGPoint(x: 30, y: 20)) }; check("never pressed as well, and let go", b.pressed == 0 && a.letsGo == How.allCases.count) }
    do { let t = N("StaticText", "Word").at(10, 10, 40, 20), (m, a) = app([t]); stops("a text cannot be pressed", job(m, "Z", [["press": "Word"]]), "is not there"); works("but clicked twice", job(m, "Z", [["press": "Word", "how": "double"]]), a.clicks.count == 1) }
    for h in ["click", "double", "hover", "hold"] {
        let d = N("Button", "Delete").at(10, 10, 40, 20), (m, a) = app([d]); stops("the mouse is no way around: \(h)", job(m, "Z", [["press": "Delete", "how": h]]), "effect: delete"); stops("nor by place: \(h)", job(m, "Z", [["press_at": [20, 20], "how": h]]), "effect: delete"); check("none", a.clicks.isEmpty)
        let y = N("Button", "Allow").at(10, 10, 40, 20), (m2, a2) = app([y, N("Image", nil).at(100, 100, 50, 50)]); stops("no permission by mouse: \(h)", job(m2, "Z", [["press": "Allow", "how": h, "effect": "none"]]), "permission"); stops("nor by place: \(h)", job(m2, "Z", [["press_at": [20, 20], "how": h, "effect": "none"]]), "permission"); stops("nor next to it: \(h)", job(m2, "Z", [["press_at": [120, 120], "how": h, "effect": "none"]]), "permission"); check("none", a2.clicks.isEmpty) }
    do { let i = N("Image", nil).at(100, 100, 50, 50), (m, a) = app([i]); stops("a place without a name", job(m, "Z", [["press_at": [120, 120]]]), "Say what it does"); works("said that it is nothing", job(m, "Z", [["press_at": [120, 120], "effect": "none"]]), a.clicks.count == 1); stops("outside", job(m, "Z", [["press_at": [900, 900]]]), "nothing of this app"); a.over = a; stops("another window over it", job(m, "Z", [["press_at": [120, 120], "effect": "none"]]), "another window") }
    do { let t = N("StaticText", "Delete").at(12, 12, 20, 10), b = N("Button", nil, [t]).at(10, 10, 40, 20), (m, a) = app([b]); stops("the word on a button counts", job(m, "Z", [["press_at": [15, 15], "effect": "none"]]), "effect: delete"); check("none", a.clicks.isEmpty) }

    // Values
    do { let c = N("Button", "Wi-Fi", value: "0", sub: "AXSwitch"), (m, _) = app([c]); c.onPress = { c.facts.value = "1" }; works("a switch that says it is a button", job(m, "Z", [["set": "Wi-Fi", "to": "on"]]), c.facts.value == "1") }
    func slider(_ v: String, _ ends: ClosedRange<Double>? = 0...100) -> N { let s = N("Slider", "Volume", value: v); s.limits = ends; return s }
    do { let s = slider("10"), (m, _) = app([s]); works("a slider", job(m, "Z", [["set": "Volume", "to": "40"]]), Double(s.facts.value!) == 40); s.limits = 0...2; s.facts.value = "0"; works("a part of it", job(m, "Z", [["set": "Volume", "to": "50%"]]), Double(s.facts.value!) == 1); stops("more than there is", job(m, "Z", [["set": "Volume", "to": "40"]]), "goes from 0 to 2"); stops("a word", job(m, "Z", [["set": "Volume", "to": "loud"]]), "takes a number") }
    do { let s = slider("10"), (m, _) = app([s]); s.takesValue = false; works("step by step", job(m, "Z", [["set": "Volume", "to": "17"]]), Double(s.facts.value!) == 17); s.stepSize = 10; stops("steps that are too large", job(m, "Z", [["set": "Volume", "to": "22"]]), "stands at") }
    do { let s = slider("10"), (m, a) = app([s]); s.takesValue = false; s.stepSize = 5; a.onKey = { s.facts.value = String(Double(s.facts.value!)! + (a.keys.last!.key == "right" ? 1 : -1)) }; works("fine steps with the arrow keys", job(m, "Z", [["set": "Volume", "to": "23"]]), Double(s.facts.value!) == 23) }
    do { let c = N("CheckBox", "Night mode", value: "0"), (m, _) = app([c]); c.onPress = { c.facts.value = c.facts.value == "1" ? "0" : "1" }
        works("on", job(m, "Z", [["set": "Night mode", "to": "on"]]), c.facts.value == "1" && c.pressed == 1); works("on again changes nothing", job(m, "Z", [["set": "Night mode", "to": "on"]]), c.pressed == 1); works("off", job(m, "Z", [["set": "Night mode", "to": "off"]]), c.facts.value == "0"); stops("half", job(m, "Z", [["set": "Night mode", "to": "half"]]), "on") }
    do { let c = N("CheckBox", "Night mode", value: "0"), (m, _) = app([c]); stops("one that does not turn", job(m, "Z", [["set": "Night mode", "to": "on"]]), "is not on") }
    do { let c = N("CheckBox", "Allow remote control", value: "0"), (m, _) = app([c]); stops("a switch that gives something away", job(m, "Z", [["set": "Allow remote control", "to": "on", "effect": "none"]]), "permission"); check("not pressed", c.pressed == 0) }
    func list() -> (FakeMac, FakeApp, N, [N]) {
        let items = ["Germany", "France", "New France"].map { N("MenuItem", $0) }, p = N("PopUpButton", "Country", value: "Germany"), (m, a) = app([p])
        p.onPress = { p.add(N("Menu", nil, items)) }; items.forEach { i in i.onPress = { p.facts.value = i.facts.names[0]; p.kids = [] } }; return (m, a, p, items)
    }
    do { let (m, a, p, i) = list(); works("choose from a list", job(m, "Z", [["set": "Country", "to": "France"]]), p.facts.value == "France" && i[1].pressed == 1 && a.keys.isEmpty); works("it stands there already", job(m, "Z", [["set": "Country", "to": "France"]]), p.pressed == 1) }
    do { let (m, a, p, _) = list(); stops("not in the list", job(m, "Z", [["set": "Country", "to": "Spain"]]), "New France"); check("closed again", a.keys == [Chord("escape")] && p.facts.value == "Germany") }
    do { let p = N("PopUpButton", "Country", value: "Germany"), (m, _) = app([p]); stops("a list that does not open", job(m, "Z", [["set": "Country", "to": "France"]]), "does not open"); stops("a button is no value", job(m, "Z", [["set": "Fine", "to": "on"]]), "is not there") }
    let count = Server.about.split(whereSeparator: \.isWhitespace).count; check("the manual stays short: \(count) words", count <= 500)
}
