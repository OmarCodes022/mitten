import CoreGraphics
import Foundation

/// Icons in the menu bar, notifications, and proofs that do not wait for nothing.
func iconTests() {
    func bar(_ id: String = "x.vpn", _ name: String = "Tailscale", seen: Bool = true, kids: [N]) -> (FakeMac, FakeApp, FakeApp) {
        let vpn = FakeApp(id, name, N("Window", nil, kids).at(100, 0, 200, 300)), z = FakeApp("x.z", "Z", N("Window", "Z", [N("Button", "Fine")])), m = FakeMac(z, vpn)
        vpn.isPanel = true; m.bar = [Icon(name: name, program: vpn, place: CGPoint(x: 110, y: 10), node: nil)]; vpn.tells = seen
        vpn.onClick = { m.open = m.open.isEmpty ? [(id: 7, program: vpn)] : [] }
        return (m, vpn, z)
    }
    do { let c = N("MenuItem", "Connect"), (m, vpn, _) = bar(kids: [c]); let r = Act(m).run(try! Job(["steps": [["icon": "Tailscale"], ["press": "Connect"]]])); check("an icon, then what is in its menu", !r.failed && c.pressed == 1, r.text); check("and closed again", vpn.clicks.count == 2 && m.open.isEmpty) }
    do { let (m, vpn, _) = bar(kids: [N("MenuItem", "Connect")]); works("only opened, so it stays open", job(m, "Z", [["icon": "tailscale"]]), vpn.clicks.count == 1 && !m.open.isEmpty) }
    do { let (m, vpn, _) = bar(kids: [N("MenuItem", "Connected to home")]); let r = Act(m).run(try! Job(["steps": [["icon": "Tailscale"]], "show": "all"])); check("what is in it", r.text.contains("Connected to home") && vpn.clicks.count == 2, r.text) }
    do { let (m, _, _) = bar(seen: false, kids: [N("MenuItem", "Connect")]); m.unfoldsAt = 0; works("one that is folded away", job(m, "Z", [["icon": "Tailscale"]]), m.unfolds == 1 && m.folds == 1) }
    do { let (m, vpn, _) = bar(seen: false, kids: []); stops("one that cannot be seen", job(m, "Z", [["icon": "Tailscale"]]), "not in sight"); check("no click", vpn.clicks.isEmpty && m.unfolds == 3 && m.folds == 1); stops("no such icon", job(m, "Z", [["icon": "Dropbox"]]), "Tailscale") }
    do { let (m, vpn, _) = bar(kids: [N("MenuItem", "Allow")]); stops("a permission in it", job(m, "Z", [["icon": "Tailscale"], ["press": "Allow"]]), "permission"); check("closed all the same", vpn.clicks.count == 2)
        let (m2, vpn2, _) = bar("com.apple.MenuBarAgent", "System & App Protection Override", kids: []); stops("the one about access", job(m2, "Z", [["icon": "Override"]]), "permission"); check("not clicked", vpn2.clicks.isEmpty)
        let (m3, vpn3, _) = bar("com.apple.SecurityAgent", "Agent", kids: []); stops("of a closed program", job(m3, "Z", [["icon": "Agent"]]), "only the user presses"); check("not clicked either", vpn3.clicks.isEmpty)
        Rules.closedByHost = ["x.host"]; let (m4, vpn4, _) = bar("x.host", "Host", kids: []); stops("of the host", job(m4, "Z", [["icon": "Host"]]), "closed"); check("nor that", vpn4.clicks.isEmpty); Rules.closedByHost = [] }
    do { let w = N("CheckBox", "Home network"), cc = FakeApp("com.apple.controlcenter", "Control Center", N("Window", "Wi-Fi", [w])); cc.isRegular = false; let i = N("MenuBarItem", "Wi-Fi", press: true), agent = FakeApp("com.apple.MenuBarAgent", "MenuBarAgent", N("Window", nil, [i])); agent.isRegular = false
        let z = FakeApp("x.z", "Z", N("Window", "Z", [])), m = FakeMac(z); m.bar = [Icon(name: "Wi‑Fi, connected, 3 bars", program: agent, place: .zero, node: i)]; agent.isPanel = true; i.onPress = { m.open = m.open.isEmpty ? [(id: 3, program: cc)] : [] }
        works("one of macOS", job(m, "Z", [["icon": "Wi-Fi"], ["press": "Home network"]]), w.pressed == 1 && i.pressed == 2) }
    do { let n = N("Group", "Mail, Lunch?", press: true), nc = FakeApp("com.apple.notificationcenterui", "Notification Center", N("Window", nil, [n])); nc.isRegular = false; n.offers = ["Show Details", "Close", "Allow", "Delete"]; let m = FakeMac(nc)
        works("a notification is dismissed", job(m, "Notification Center", [["press": "Lunch", "action": "close"]]), n.done == ["Close"] && n.pressed == 0); works("opened", job(m, "Notification Center", [["press": "Lunch"]]), n.pressed == 1)
        stops("what it does not offer", job(m, "Notification Center", [["press": "Lunch", "action": "Snooze"]]), "Show Details"); stops("no permission that way", job(m, "Notification Center", [["press": "Lunch", "action": "Allow"]]), "permission"); stops("nor deleting", job(m, "Notification Center", [["press": "Lunch", "action": "Delete"]]), "effect: delete"); check("nothing more was done", n.done == ["Close"])
        stops("action alone", job(m, "Notification Center", [["key": "return", "action": "Close"]]), "action belongs to press") }
    // Found on 27 December: a window in the menu "Window" was taken for a purchase
    do { let i = N("MenuItem", "Budget - Notes", press: true, hint: "makeKeyAndOrderFront:"), a = FakeApp("x.z", "Z", N("Window", "Z", [])); a.bar = N("MenuBar", nil, [N("MenuBarItem", "Apple", []), N("MenuBarItem", "Window", [N("Menu", nil, [i])])]); works("a window in the menu", job(FakeMac(a), "Z", [["menu": ["Window", "Budget - Notes"]]]), i.pressed == 1) }
    check("an order is still one", Rules.judge(["Go"], hints: ["placeOrder:"]) != .fine)
    // The music plays, and the page is deaf for seconds
    do { let song = N("Button", "Play Dai Dai"), t = N("Button", "Play"), other = N("StaticText", "Songs"), a = FakeApp("x.m", "M", N("Window", "M", [song, t, other])), m = FakeMac(a)
        song.onPress = { other.busy = { true }; m.after(2) { t.facts.names = ["Pause"] } }; let r = job(m, "M", [["press": "Play Dai Dai"]], "Pause"); works("the button alone is proof enough", r, m.now < 2.5) }
    do { let song = N("Button", "Play Dai Dai"), t = N("Button", "Pause"), other = N("StaticText", "Songs"), a = FakeApp("x.m", "M", N("Window", "M", [song, t, other])), m = FakeMac(a)
        song.onPress = { other.busy = { true } }; let r = job(m, "M", [["press": "Play Dai Dai"]], "Pause"); works("no wait for what was there before", r, m.now < 0.5 && r.text.contains("as it was before")); check("the usual patience is back", m.waits.last == 1.5)
        other.busy = nil; song.onPress = { t.facts.names = ["Play"] }; stops("but when it goes, that is told", job(m, "M", [["press": "Play Dai Dai"]], "Pause"), "is not there") }
}

/// Claude's own apps, and terminals that nobody can read.
func openTests() {
    func claude(_ kids: [N]) -> (FakeMac, FakeApp) { let a = FakeApp("com.anthropic.claudefordesktop", "Claude", N("Window", "Claude", kids)); return (FakeMac(a), a) }
    do { let n = N("Button", "New chat"), f = N("TextArea", "Message"), (m, _) = claude([n, f]); works("Claude's app like any other", job(m, "Claude", [["press": "New chat"], ["type": "hello", "into": "Message"]]), n.pressed == 1 && f.facts.value == "hello") }
    do { let n = N("Button", "New chat"), y = N("Button", "Allow once"), f = N("TextArea", "Message"), (m, a) = claude([n, y, f]); for s in [["press": "Allow once", "effect": "none"], ["press": "New chat"], ["type": "yes", "into": "Message"], ["key": "return", "in": "Message", "effect": "none"], ["key": "cmd+1", "effect": "none"], ["press_at": [5, 5], "effect": "none"]] as [[String: Any]] { stops("while it asks: \(s)", job(m, "Claude", [s]), "only the user") }; check("nothing was touched", n.pressed + y.pressed == 0 && a.keys.isEmpty && a.typed.isEmpty) }
    for name in ["Bypass permissions", "Accept edits", "Auto", "Plan mode", "Ask permissions", "Permission mode", "Auto mode", "Always allow Bash", "Allow edits"] { for role in ["Button", "MenuItem", "Switch"] { let b = N(role, name, press: true), (m, _) = claude([b]); let r = job(m, "Claude", [["press": name, "effect": "none"]]); check("how much it may do: \(role) \(name)", r.failed && b.pressed == 0, r.text) } }
    do { let b = N("MenuItem", "Bypass permissions"), (m, a) = claude([]); a.bar = N("MenuBar", nil, [N("MenuBarItem", "Apple", []), N("MenuBarItem", "View", [N("Menu", nil, [b])])]); stops("nor from the menu", job(m, "Claude", [["menu": ["View", "Bypass permissions"], "effect": "none"]]), "permission"); check("not chosen", b.pressed == 0) }
    do { let f = N("TextArea", "Message"), (m, a) = claude([f]); a.focus = f; stops("nor with the shortcut", job(m, "Claude", [["key": "shift+tab", "effect": "none"]]), "Only the user"); stops("in the field", job(m, "Claude", [["key": "shift+tab", "in": "Message", "effect": "none"]]), "Only the user"); check("no key", a.keys.isEmpty); a.opened = [N("Menu", nil, [N("MenuItem", "Auto")])]; a.focus = nil; stops("a number in an open menu", job(m, "Claude", [["key": "cmd+2", "effect": "none"]]), "menu is open") }
    do { let b = N("Button", "Auto"), a = FakeApp("x.car", "Car", N("Window", "Car", [b])); works("in other apps it is a word like any other", job(FakeMac(a), "Car", [["press": "Auto"]]), b.pressed == 1) }
    for id in ["com.mitchellh.ghostty", "com.apple.Terminal"] {
        let f = N("TextArea", "shell", value: ""), a = FakeApp(id, "T", N("Window", "T", [f])), m = FakeMac(a); a.focus = f; f.range = NSRange(location: 0, length: 0)
        stops("a program runs in it", job(m, "T", [["type": "ls", "into": "shell"]]), "claude"); check("nothing typed", a.typed.isEmpty)
        a.program = nil; f.takesKeys = false; let r = job(m, "T", [["type": "ls", "into": "shell"], ["key": "return", "effect": "none"]]); works("only a shell that waits", r, a.typed.map(\.1) == ["ls"] && a.keys == [Chord("return")] && r.text.contains("not checked"))
        a.program = "sudo"; stops("then one that may ask", job(m, "T", [["key": "return", "in": "shell", "effect": "none"]]), "sudo") }
}

/// Games: only a picture tells what is there.
func gameTests() {
    func game(_ words: [(String, CGFloat, CGFloat)]?) -> (FakeMac, FakeApp) { let a = FakeApp("x.game", "Game", N("Window", "Game", [N("Image", nil).at(100, 100, 400, 300)]).at(100, 100, 400, 300)); a.painting = words?.map { Painted.Word(text: $0.0, box: CGRect(x: $0.1, y: $0.2, width: 60, height: 20)) }; return (FakeMac(a), a) }
    do { let (m, _) = game([("NEW GAME", 200, 150)]), act = Act(m), r = act.run(try! Job(["app": "Game", "steps": []])); check("words with their place, and the picture", r.text.contains("\"NEW GAME\" at 230,160") && r.text.contains("100,100 on the screen") && act.image != nil, r.text)
        let find = Act(m), f = find.run(try! Job(["app": "Game", "steps": [], "find": "game"])); check("searched in it, without the picture", f.text.contains("230,160") && find.image == nil, f.text) }
    do { let (m, a) = game([("NEW GAME", 200, 150), ("QUIT", 200, 200)]); works("a word that is only painted", job(m, "Game", [["press": "new game"]]), a.clicks.count == 1 && a.clicks[0].0 == CGPoint(x: 230, y: 160)); stops("one that is not there", job(m, "Game", [["press": "Continue"]]), "is not there"); a.over = FakeApp("x.o", "O"); stops("another window over it", job(m, "Game", [["press": "new game"]]), "lies over it") }
    do { let (m, a) = game([("Score", 200, 150)]); works("a letter as a key, held", job(m, "Game", [["key": "d", "seconds": 2], ["key": "w", "times": 3], ["key": "right", "seconds": 1.5]]), a.keys.map(\.key) == ["d", "w", "w", "w", "right"] && a.keys.map(\.seconds) == [2, 0, 0, 0, 1.5] && a.inFront, "\(a.keys)"); stops("space may be anything", job(m, "Game", [["key": "space", "seconds": 1]]), "effect"); stops("not for minutes", job(m, "Game", [["key": "d", "seconds": 60]]), "10 seconds") }
    do { let (m, a) = game([("Allow", 200, 150)]); stops("no letter where it asks", job(m, "Game", [["key": "y"]]), "permission"); check("not pressed", a.keys.isEmpty) }
    for s in [["key": "a"], ["key": "shift+a"], ["key": "right", "seconds": 2]] as [[String: Any]] { let a = FakeApp("x.z", "Z", N("Window", "Z", [N("Button", "Go")])); stops("not in other windows: \(s)", job(FakeMac(a), "Z", [s]), "draws all by itself"); check("no key", a.keys.isEmpty) }
    do { let a = FakeApp("com.apple.Terminal", "Terminal", N("Window", "x", []).at(0, 0, 90, 90)); stops("not in a terminal that cannot be read", job(FakeMac(a), "Terminal", [["key": "y"]]), "may be asking"); check("no letter", a.keys.isEmpty) }
    do { let (m, a) = game([("BUY COINS", 200, 150)]); stops("buying in a game", job(m, "Game", [["press": "BUY COINS"]]), "effect: buy"); check("not clicked", a.clicks.isEmpty) }
    do { let (m, a) = game([("Allow", 200, 150), ("Fine", 200, 200)]); stops("a painted question for a permission", job(m, "Game", [["press": "Allow", "effect": "none"]]), "permission"); stops("nor beside it", job(m, "Game", [["press": "Fine", "effect": "none"]]), "permission"); check("no click", a.clicks.isEmpty) }
    do { let (m, _) = game(nil), act = Act(m), r = act.run(try! Job(["app": "Game", "steps": []])); check("without the right it only says so", r.text.contains("Nothing in it can be read") && act.image == nil, r.text); stops("and a name is not there", job(m, "Game", [["press": "Play"]]), "not there") }
    Options.pictures = false; _ = try? Options.closed(["--pictures", "--closed", "a.b"]); check("told by the host", Options.pictures); Options.pictures = false
    do { let (m, _) = game([("PLAY", 200, 150)]); let a = Server.answer("{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"act\",\"arguments\":{\"app\":\"Game\",\"steps\":[]}}}", m) ?? ""; check("the picture goes along", a.contains("image/jpeg") && a.contains("AQI=")) }
}

/// Dates on web pages, part by part.
func dateTests() {
    func field(_ role: String, _ ends: [(String, ClosedRange<Double>)]) -> (FakeMac, FakeApp, [FakeNode]) {
        let parts = ends.map { e -> FakeNode in let n = N("Incrementor", e.0, value: "0"); n.limits = e.1; return n }, f = N(role, "Due", [N("Group", nil, parts)]), a = FakeApp("x.web", "W", N("Window", "W", [N("WebArea", nil, [f])]))
        var last: FakeNode?, had = ""; a.onKey = { if a.focus !== last { (last, had) = (a.focus, "") }; had += a.keys.last!.key; a.focus?.facts.value = String(Int(had) ?? -1) }
        return (FakeMac(a), a, parts)
    }
    let day = ("Day", 1.0...31), month = ("Month", 1.0...12), year = ("Year", 1.0...275_760), hour = ("Hours", 0.0...23), minute = ("Minutes", 0.0...59)
    do { let (m, a, p) = field("DateField", [day, month, year]); works("a date on a page", job(m, "W", [["set": "Due", "to": "2027-03-14"]]), p.map { $0.facts.value } == ["14", "3", "2027"]); check("with all its digits", a.keys.map(\.key).joined() == "14032027") }
    do { let (m, _, p) = field("DateField", [month, day, year]); works("in the order of another country", job(m, "W", [["set": "Due", "to": "2027-03-14"]]), p.map { $0.facts.value } == ["3", "14", "2027"]) }
    do { let (m, _, p) = field("TimeField", [hour, minute]); works("a time", job(m, "W", [["set": "Due", "to": "18:05"]]), p.map { $0.facts.value } == ["18", "5"]); stops("a date for a time", job(m, "W", [["set": "Due", "to": "2027-03-14"]]), "takes a time") }
    do { let (m, _, p) = field("DateField", [day, month, year, hour, minute]); works("both", job(m, "W", [["set": "Due", "to": "2027-03-14 18:30"]]), p.map { $0.facts.value } == ["14", "3", "2027", "18", "30"]) }
    do { let (m, _, p) = field("DateField", [month, year]); works("only a month", job(m, "W", [["set": "Due", "to": "2027-05"]]), p.map { $0.facts.value } == ["5", "2027"]) }
    do { let (m, a, _) = field("TimeField", [("Hours", 1...12), minute]); stops("hours up to 12", job(m, "W", [["set": "Due", "to": "18:30"]]), "only to 12"); check("nothing typed", a.keys.isEmpty); stops("nonsense", job(m, "W", [["set": "Due", "to": "tomorrow"]]), "is written") }
    do { let (m, a, _) = field("DateField", [day, month, year]); a.onKey = {}; stops("it does not go in", job(m, "W", [["set": "Due", "to": "2027-03-14"]]), "does not go in") }
    // Colors: the popup of a page, and the panel of macOS
    do { let f = ["Red", "Green", "Blue"].map { N("TextField", $0, value: "0") }, well = N("ColorWell", "Paint", press: true, value: "rgb 0 0 0 1"), a = FakeApp("x.web", "W", N("Window", "W", [well])), m = FakeMac(a)
        well.onPress = { if well.kids.isEmpty { f.forEach(well.add) } }; a.onKey = { let k = a.keys.last!; guard let on = a.focus else { return }; if k.held == [.cmd] { on.facts.value = "" } else if k.key.count == 1 { on.facts.value! += k.key }; well.facts.value = "rgb " + f.map { String((Double($0.facts.value!) ?? 0) / 255) }.joined(separator: " ") + " 1" }
        works("a color on a page", job(m, "W", [["set": "Paint", "to": "#ff8800"]]), f.map { $0.facts.value } == ["255", "136", "0"] && a.keys.last == Chord("return")); let had = a.keys.count; works("already so", job(m, "W", [["set": "Paint", "to": "FF8800"]]), a.keys.count == had); stops("no color", job(m, "W", [["set": "Paint", "to": "orange"]]), "#ff8800") }
}

/// The user goes on writing in another app meanwhile.
func behindTests() {
    let p = N("Button", "Play"), f = N("TextArea", "Note", value: "old"), v = N("Slider", "Volume", value: "10"), page = N("WebArea", nil, [p, f, v]), a = FakeApp("x.web", "W", N("Window", "W", [page])), m = FakeMac(a); v.limits = 0...100
    func go(_ s: [[String: Any]], _ more: [String: Any] = [:]) -> (text: String, failed: Bool) { Act(m).run(try! Job(["app": "W", "steps": s, "behind": true].merging(more) { $1 })) }
    var r = go([["press": "Play"], ["type": "new", "into": "Note", "over": "replace"], ["set": "Volume", "to": "40"]]); check("all of it behind", !r.failed && p.pressed == 1 && f.facts.value == "new" && v.facts.value == "40.0" && a.fronted == 0 && a.typed.isEmpty, r.text)
    r = go([["type": " one", "into": "Note", "over": "add"]]); check("added", f.facts.value == "new one", r.text)
    for s in [["key": "return", "in": "Note", "effect": "none"], ["press": "Play", "how": "double"], ["press_at": [5, 5], "effect": "none"], ["scroll": "down"]] as [[String: Any]] { r = go([s]); check("what needs the front says so: \(s)", r.failed && a.fronted == 0 && a.keys.isEmpty && a.clicks.isEmpty, r.text) }
    f.takesWrite = false; r = go([["type": "x", "into": "Note", "over": "replace"]]); check("a field that does not take it", r.failed && a.fronted == 0, r.text)
    m.closed = [FakeApp("x.c", "Closed", N("Window", "C", []))]; r = Act(m).run(try! Job(["app": "Closed", "steps": [["press": "A"]], "behind": true])); check("nothing is opened over the user", r.failed && m.closed.count == 1)
    check("behind is yes or no", (try? Job(["app": "W", "steps": [], "behind": "yes"])) == nil)
}

/// What has worked is kept by itself, without what was said.
func recipeTests() {
    let path = NSTemporaryDirectory() + "mitten-recipes-\(ProcessInfo.processInfo.processIdentifier).json"; defer { try? FileManager.default.removeItem(atPath: path) }
    let r = Recipes(path), app = (id: "x.m", name: "Music")
    func play(_ who: String, _ button: String = "Shuffle") -> [String: Any] { ["app": "Music", "steps": [["type": who, "into": "Search", "over": "replace"], ["key": "return"], ["press": button, "when": who]], "done_when": "Pause"] }
    r.note(play("Daft Punk"), app, failed: false); let once = (try? String(contentsOfFile: path, encoding: .utf8)) ?? "x"; check("once is no habit, so only a mark is kept", !once.contains("Shuffle") && r.known("x.m").isEmpty, once); r.note(play("Adele"), app, failed: false)
    check("the same way with other words is one", r.all.count == 1 && r.all[0].worked == 2 && r.known("x.m").count == 1, "\(r.all)")
    let text = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""; check("nothing of what was typed", !text.isEmpty && !text.contains("Punk") && !text.contains("Adele") && text.contains("$text")); check("only for the user", (try? FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as? Int) == 0o600)
    check("also in a longer name", Recipes.shape(play("Adele", "Play Adele Hello"))?.contains("Adele") == false)
    for bad in [["app": "M", "steps": [["press": "A"]]], ["app": "M", "steps": [["type": "hi", "into": "Message"], ["key": "return", "effect": "send", "when": "Anna"]]], ["app": "M", "steps": [["press": "A"], ["press": "Delete", "effect": "delete"]]], ["app": "M", "steps": [["press": "A"], ["press_at": [1, 2]]]], ["app": "M", "steps": [["press": "Anna"], ["type": "hi", "into": "Message"]]], ["steps": [["press": "A"], ["press": "B"]]]] as [[String: Any]] { check("not kept: \(bad)", Recipes.shape(bad) == nil) }
    check("one step in a place is kept with its proof", Recipes.shape(["app": "M", "steps": [["press": "Play", "in": "Player bar"]], "done_when": "Pause"]) != nil)
    let waits: [[String: Any]] = [["type": "Adele", "into": "Search"], ["key": "return"], ["wait": "Songs"]]
    check("what only waits in the end is not", Recipes.shape(["app": "M", "steps": waits]) == nil && Recipes.shape(["app": "M", "steps": waits, "done_when": "Songs"]) != nil && Recipes.shape(["app": "M", "steps": [["press": "A"]], "done_when": "B"]) == nil)
    do { let old = path + "3"; defer { try? FileManager.default.removeItem(atPath: old) }; func way(_ job: String) -> Recipes.Recipe { .init(app: "x.m", name: "M", job: job, mark: job, worked: 3, failed: 0, last: 1) }
        try! JSONEncoder().encode([way(#"{"steps":[{"into":"Search","type":"$text"},{"wait":"Songs"}]}"#), way(#"{"steps":[{"press":"A"},{"press":"B"}]}"#), way("")]).write(to: URL(fileURLWithPath: old)); check("an old one like that goes", Recipes(old).all.count == 2 && Recipes(old).known("x.m").count == 1) }
    check("read again", Recipes(path).all == r.all); r.note(play("Queen"), app, failed: true); check("one failure is an accident", r.all.count == 1); r.note(play("Queen"), app, failed: true); check("two are none", r.all.isEmpty)
    for n in 0..<20 { r.note(["app": "Music", "steps": [["press": "A\(n)"], ["press": "B"]]], app, failed: false, now: Double(n)) }; check("not too many, and the newest is there", r.all.count <= Recipes.perApp && r.all.contains { $0.last == 19 }, "\(r.all.count)")
    for (what, last, isKept) in [("a button", ["press": "Send"], false), ("return", ["key": "return"], false), ("nothing sent", ["press": "Bold"], true)] as [(String, [String: Any], Bool)] {
        let m = FakeMac(FakeApp("x.m", "Music", N("Window", "Music", [N("TextArea", "general"), N("Button", "Send"), N("Button", "Bold")]))), own = Recipes(path + "4"); Options.recipes = own; defer { Options.recipes = nil; try? FileManager.default.removeItem(atPath: path + "4") }
        let ask: [String: Any] = ["id": 1, "method": "tools/call", "params": ["name": "act", "arguments": ["app": "Music", "steps": [["type": "hi", "into": "general"], last]] as [String: Any]] as [String: Any]]
        _ = Server.answer(String(decoding: try! JSONSerialization.data(withJSONObject: ask), as: UTF8.self), m); check("a job that sends is no way: \(what)", own.all.isEmpty != isKept, "\(own.all)") }
    do { let b = N("Button", "Play"), m = FakeMac(FakeApp("x.m", "Music", N("Window", "Music", [b, N("Button", "Next")]))); Options.recipes = Recipes(path + "2"); defer { Options.recipes = nil; try? FileManager.default.removeItem(atPath: path + "2") }
        func call(_ a: String) -> String { Server.answer("{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"act\",\"arguments\":\(a)}}", m) ?? "" }
        check("nothing known at first", !call("{\"app\":\"Music\",\"steps\":[]}").contains("worked here")); _ = call("{\"app\":\"Music\",\"steps\":[{\"press\":\"Next\"},{\"press\":\"Play\"}]}"); check("not after once", !call("{\"app\":\"Music\",\"steps\":[]}").contains("worked here")); _ = call("{\"app\":\"Music\",\"steps\":[{\"press\":\"Next\"},{\"press\":\"Play\"}]}"); check("told at the next look", call("{\"app\":\"Music\",\"steps\":[]}").contains("worked here before")) }
}

/// Passwords: the user picks and confirms, and nobody here sees them.
func passwordTests() {
    func page(offers: Bool = true) -> (FakeMac, FakeApp, FakeNode, FakeNode, FakeNode) {
        let f = N("TextField", "Password", value: "", sub: "AXSecureTextField").at(100, 100, 200, 30), go = N("Button", "Sign in"), i = N("MenuItem", "Mots de passe…", press: true, hint: offers ? "_handleInsertFromPasswordsCommand:" : "other:")
        let a = FakeApp("x.web", "W", N("Window", "W", [f, go]).at(0, 0, 500, 400)), m = FakeMac(a), panel = FakeApp("com.apple.AutoFillPanelService", "AutoFill", N("Window", nil, [N("StaticText", "anna@example.org")])); panel.isRegular = false; f.count = 0
        a.onRight = { a.opened = [N("Menu", nil, [i])] }; i.onPress = { a.opened = []; m.open = [(id: 9, program: panel)]; m.after(5) { m.open = []; f.count = 12 } }
        m.apps.append(panel); return (m, a, f, go, i)
    }
    do { let (m, a, _, go, i) = page(); let r = job(m, "W", [["fill": "Password"], ["press": "Sign in"]]); works("filled by the user, then on", r, i.pressed == 1 && go.pressed == 1 && r.text.contains("user has filled") && a.typed.isEmpty && !r.text.contains("anna")) }
    do { let (m, _, _, go, i) = page(); i.onPress = { m.open = [(id: 9, program: m.apps[1])]; m.after(3) { m.open = [] } }; stops("the user says no", job(m, "W", [["fill": "Password"], ["press": "Sign in"]]), "closed the password window"); check("so nothing goes on", go.pressed == 0) }
    do { let (m, _, _, _, i) = page(); i.onPress = { m.open = [(id: 9, program: m.apps[1])] }; stops("nobody is there", job(m, "W", [["fill": "Password", "seconds": 20]]), "within 20 seconds") }
    do { let (m, a, _, _, _) = page(offers: false); stops("no such offer", job(m, "W", [["fill": "Password"]]), "offers no password"); check("its menu is closed", a.keys == [Chord("escape")]) }
    do { let (m, _, f, _, i) = page(); f.count = 3; stops("something stands there", job(m, "W", [["fill": "Password"]]), "already"); check("not opened", i.pressed == 0) }
    do { let (m, _, _, _, _) = page(); let n = "AutoFill"; check("the logins are not told", !job(m, n, []).text.contains("anna") && job(m, n, []).text.contains("Only the user")); stops("nor pressed", job(m, n, [["press": "anna@example.org"]]), "only the user presses") }
    do { let (m, _, _, _, _) = page(); let r = Act(m).run(try! Job(["app": "W", "steps": [["fill": "Password"]], "behind": true])); check("not from behind", r.failed && r.text.contains("in front"), r.text) }
}

/// Found by the review of 27 December.
func secondLookTests() {
    // 1. The page changes while a name is looked for
    do { let s = FakeApp("com.apple.systempreferences", "System Settings", N("Window", "Sound", [])), w = s.wins[0], m = FakeMac(s), side = N("Button", "Privacy & Security"), t = N("Switch", "Terminal", press: true, value: "0"); w.add(side)
        side.onPress = { m.after(0.3) { w.facts.names = ["Accessibility"]; w.add(t) } }; let r = job(m, "System Settings", [["press": "Privacy & Security"], ["press": "Terminal", "effect": "none"]]); check("the page about access is not reached", r.failed && t.pressed == 0, r.text) }
    func claude(_ kids: [N]) -> (FakeMac, FakeApp) { let a = FakeApp("com.anthropic.claudefordesktop", "Claude", N("Window", "Claude", kids)); return (FakeMac(a), a) }
    // 2 and 3. The menu for the mode, in any words
    do { let p = N("PopUpButton", "Mode", press: true, value: "Ask"), (m, a) = claude([p]), items = ["Ask permissions", "Accept edits", "Something new"].map { N("MenuItem", $0, press: true) }; p.onPress = { a.opened = [N("Menu", nil, items)]; p.kids = []; p.add(N("Menu", nil, items)) }
        for g in ["Accept edits", "Something new"] { let r = job(m, "Claude", [["set": "Mode", "to": g, "effect": "none"]]); check("not chosen from the list: \(g)", r.failed && items.allSatisfy { $0.pressed == 0 }, r.text) }
        let menu = N("Menu", nil, ["Ask permissions", "Tout faire"].map { N("MenuItem", $0, press: true) }), (m2, _) = claude([menu]); stops("nor pressed in it", job(m2, "Claude", [["press": "Tout faire", "effect": "none"]]), "Only the user") }
    for name in ["Act without asking", "Remote Control", "Accepter les modifications", "Mode automatique", "Ohne Nachfragen"] { let b = N("Button", name), (m, _) = claude([b]); let r = job(m, "Claude", [["press": name, "effect": "none"]]); check("also \(name)", r.failed && b.pressed == 0, r.text) }
    // 4. When it cannot be read
    do { let b = N("Button", "New chat"), (m, _) = claude([b]), x = N("Button", "Allow once"); b.busy = nil; x.busy = { true }; m.apps[0].wins[0].add(x); let r = job(m, "Claude", [["press": "New chat"]]); check("busy is not free", r.failed && b.pressed == 0, r.text); let (m2, a2) = claude([]); stops("empty is not free", job(m2, "Claude", [["key": "return", "effect": "none"]]), "Try again"); check("no key", a2.keys.isEmpty) }
    // 5. A painted question
    do { let a = FakeApp("x.game", "Game", N("Window", "Game", [N("Image", nil).at(100, 100, 400, 300)]).at(100, 100, 400, 300)), m = FakeMac(a); a.painting = [Painted.Word(text: "Allow", box: CGRect(x: 200, y: 150, width: 60, height: 20))]
        for s in [["press_at": [230, 160], "effect": "none"], ["key": "return", "effect": "none"], ["key": "space", "effect": "none"]] as [[String: Any]] { let r = job(m, "Game", [s]); check("not by \(s)", r.failed && a.clicks.isEmpty && a.keys.isEmpty, r.text) }
        a.painting = [Painted.Word(text: "Play", box: .zero)]; works("else a game is a game", job(m, "Game", [["press_at": [230, 160], "effect": "none"]]), a.clicks.count == 1) }
    // 6
    do { let i = N("MenuBarItem", "System & App Protection Override", press: true), a = FakeApp("com.apple.MenuBarAgent", "MenuBarAgent", N("Window", nil, [i])); a.isRegular = false; let r = job(FakeMac(a), "MenuBarAgent", [["press": "System & App Protection Override", "effect": "none"]]); check("the icon about access, by its app", r.failed && i.pressed == 0, r.text) }
    // 7
    do { let f = N("TextArea", "shell", value: "hello\n accept edits on (shift+tab to cycle)"), a = FakeApp("com.apple.Terminal", "T", N("Window", "T", [f])), m = FakeMac(a); a.focus = f; stops("the mode in a terminal", job(m, "T", [["key": "shift+tab", "effect": "none"]]), "Only the user"); check("no key there", a.keys.isEmpty) }
    // 9
    do { let p = FakeApp("com.apple.AutoFillPanelService", "AutoFill", N("Window", nil, [N("StaticText", "anna@example.org")])), m = FakeMac(p); m.shown = [(p, CGRect(x: 0, y: 0, width: 300, height: 300))]; check("no logins on the whole screen", !Act(m).run(try! Job(["steps": []])).text.contains("anna")); check("nor as a proof", job(m, "AutoFill", [], "anna").failed) }
    // 11 to 13
    do { let v = FakeApp("x.vpn", "VPN", N("Menu", nil, [N("MenuItem", "Connect")])), m = FakeMac(FakeApp("x.z", "Z", N("Window", "Z", [])), v); v.isPanel = true; v.tells = false; m.bar = [Icon(name: "VPN", program: v, place: .zero, node: nil)]; let r = Act(m).run(try! Job(["app": "Z", "steps": [["icon": "VPN"]], "behind": true])); check("behind does not move the mouse", r.failed && m.unfolds == 0 && r.text.contains("needs the mouse"), r.text) }
    do { let own = FakeApp("x.o", "O", N("Window", nil, [N("MenuItem", "A")])), m = FakeMac(own); own.isPanel = true; m.bar = [Icon(name: "O", program: own, place: .zero, node: nil)]; own.onClick = { m.open = m.open.isEmpty ? [(id: 4, program: own)] : [] }; let r = job(m, "O", [["icon": "O"], ["press": "Nope"]]); check("closed again after an error", r.failed && m.open.isEmpty && own.clicks.count == 2, r.text) }
    // The second look at the fixes
    do { let menu = N("Menu", nil, [N("MenuItem", "A")]), own = FakeApp("x.o", "O", menu), m = FakeMac(own); own.isPanel = true; m.bar = [Icon(name: "O", program: own, place: .zero, node: nil)]; m.open = [(id: 4, program: own)]; works("a menu that the user has open is used and left", job(m, "O", [["icon": "O"], ["press": "A"]]), own.clicks.isEmpty && !m.open.isEmpty) }
    do { let v = FakeApp("x.v", "V", N("Window", nil, [N("MenuItem", "Quit V")])), tip = FakeApp("x.web", "Web", N("Window", nil, [N("StaticText", "Tooltip")])), m = FakeMac(v, tip); v.isPanel = true; m.bar = [Icon(name: "V", program: v, place: .zero, node: nil)]
        v.onClick = { if m.open.isEmpty { m.open = [(id: 1, program: tip)]; m.after(0.4) { m.open.append((id: 2, program: v)) } } else { m.open = [] } }; let r = Act(m).run(try! Job(["steps": [["icon": "V"]], "show": "all"])); check("what another app shows just then is not its menu", r.text.contains("Quit V") && !r.text.contains("Tooltip"), r.text) }
    do { let hud = FakeApp("x.v", "V", N("Window", nil, [N("StaticText", "HUD")])), m = FakeMac(hud); hud.isPanel = true; m.bar = [Icon(name: "V", program: hud, place: .zero, node: nil)]; m.open = [(id: 1, program: hud)]; hud.onClick = { if m.open.count == 1 { m.open.append((id: 2, program: hud)) } else { m.open.removeLast() } }; works("something else that floats is not its menu", job(m, "V", [["icon": "V"], ["wait": "HUD"]]), hud.clicks.count == 2 && m.open.count == 1) }
    do { let p = FakeApp("x.p", "P", N("Window", nil, [N("Button", "Go")])), m = FakeMac(p); p.isPanel = true; m.bar = [Icon(name: "P", program: p, place: .zero, node: nil)]; m.open = [(id: 1, program: p)]; var n = 1; p.onClick = { if m.open.isEmpty { n += 1; m.open = [(id: n, program: p)] } else { m.open = [] } }; works("a panel that was open opens again", job(m, "P", [["icon": "P"], ["press": "Go"]]), p.wins[0].kids[0].pressed == 1) }
    do { let b = N("Button", "New chat"), (m, a) = claude([]); m.after(0.8) { a.wins[0].add(b) }; works("Claude's app wakes up", job(m, "Claude", [["press": "New chat"]]), b.pressed == 1) }
    for (role, name) in [("Link", "Fix the permission bug"), ("Button", "Approval flow for new invoices of June"), ("Row", "Permission system of the shop, second try")] { let b = N(role, name, press: true), (m, _) = claude([b, N("Button", "Fine")]); works("a chat with such a title: \(name)", job(m, "Claude", [["press": name, "effect": "none"]]), b.pressed == 1) }
    do { let x = N("MenuItem", "Something new"), (m, a) = claude([]); a.wins[0].add(N("Button", "Fine")); a.bar = N("MenuBar", nil, [N("MenuBarItem", "Apple", []), N("MenuBarItem", "Mode", [N("Menu", nil, [N("MenuItem", "Ask permissions"), x])])]); stops("beside a mode in the menu bar", job(m, "Claude", [["menu": ["Mode", "Something new"], "effect": "none"]]), "Only the user"); check("not chosen there", x.pressed == 0)
        let y = N("MenuItem", "Something new"), (m2, _) = claude([N("Menu", nil, [N("Group", nil, [N("MenuItem", "Accept edits")]), N("Group", nil, [y])])]); stops("each in a group of its own", job(m2, "Claude", [["press": "Something new", "effect": "none"]]), "Only the user"); check("not chosen here", y.pressed == 0) }
    do { let f = N("TextArea", "shell", value: "? for shortcuts"), a = FakeApp("com.apple.Terminal", "T", N("Window", "T", [f])), m = FakeMac(a); a.focus = f; stops("the mode, when nothing tells of it", job(m, "T", [["key": "shift+tab", "effect": "none"]]), "Only the user") }
    do { let a = FakeApp("x.game", "Game", N("Window", "Game", [N("Image", nil).at(100, 100, 400, 300)]).at(100, 100, 400, 300)), m = FakeMac(a); a.painting = [Painted.Word(text: "Play", box: .zero)]; a.onClick = { a.painting = [Painted.Word(text: "Allow", box: .zero)]; m.now += 1 }; let r = job(m, "Game", [["press_at": [230, 160], "effect": "none"], ["press_at": [230, 160], "effect": "none"]]); check("a painted question that comes later", r.failed && a.clicks.count == 1, r.text) }
    // 14 and 16
    do { let p = N("Incrementor", "Year", value: "0"), f = N("DateField", "Due", [p]), a = FakeApp("x.web", "W", N("Window", "W", [N("WebArea", nil, [f])])); p.limits = 0...1e300; check("a huge end is no crash", job(FakeMac(a), "W", [["set": "Due", "to": "2027-03-14"]]).failed); stops("no such day", job(FakeMac(a), "W", [["set": "Due", "to": "2027-02-31"]]), "no such day") }
    // 15
    do { let x = N("Button", "Delete layer"), w = N("ColorWell", "Fill", press: true, value: "rgb 0 0 0 1"), a = FakeApp("x.draw", "D", N("Window", "D", [w]), N("Window", "Layers", sub: "AXFloatingWindow", [N("Toolbar", nil, [N("Button", "New layer"), x])])); let r = job(FakeMac(a), "D", [["set": "Fill", "to": "#ff8800"]]); check("another palette is left alone", r.failed && x.pressed == 0, r.text) }
    // 17
    do { let b = N("Button", "Shuffle"), a = FakeApp("x.m", "M", N("Window", "M", []).at(0, 0, 300, 300)), m = FakeMac(a); a.painting = [Painted.Word(text: "Loading", box: .zero)]; m.after(1.3) { a.wins[0].add(b) }; works("an app that wakes up is no game", job(m, "M", [["press": "Shuffle"]]), b.pressed == 1) }
    // 19
    do { let n = N("Group", "Amazon, Your order has shipped", press: true), a = FakeApp("com.apple.notificationcenterui", "Notification Center", N("Window", nil, [n])); a.isRegular = false; n.offers = ["Close"]; works("what a notification says does not count", job(FakeMac(a), "Notification Center", [["press": "Amazon", "action": "Close"]]), n.done == ["Close"]) }
}
