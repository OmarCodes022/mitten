import Foundation

private func win(_ id: String, _ name: String, _ kids: [N]) -> FakeApp { FakeApp(id, name, N("Window", name, kids).at(0, 0, 500, 500)) }
private func call(_ m: FakeMac, _ k: Memory, _ steps: [[String: Any]], _ done: String? = nil) -> (text: String, failed: Bool) {
    var d: [String: Any] = ["app": "Z", "steps": steps]; d["done_when"] = done
    do { return Act(m, k).run(try Job(d)) } catch { return ("NOTHING DONE: " + (error as! Stop).why, true) }
}
private func call(_ m: FakeMac, _ steps: [[String: Any]], _ done: String? = nil) -> (text: String, failed: Bool) { call(m, Memory(), steps, done) }

/// What the last review found on 28 December.
func lastTests() {
    // 1 The results need their time, also where no address tells of a new page
    for wait in [1.0, 3, 5] { for web in [false, true] {
        let f = N("SearchField", "Search"), page = N("Group", nil, [N("StaticText", "Recently played")]), area = N(web ? "WebArea" : "Group", nil, [f, page]), play = N("Button", "Play"), a = win("x.z", "Z", [area]), m = FakeMac(a)
        if web { area.page = "https://x/home" }
        a.onKey = { if web { area.page = "https://x/search?q=abba" }; m.after(wait) { page.kids = []; page.add(N("Heading", "ABBA")); page.add(play) } }
        works("results after \(wait) s, web: \(web)", call(m, [["type": "abba", "into": "Search"], ["key": "return"], ["press": "Play", "when": "ABBA"]]), play.pressed == 1, "\(m.now)")
    } }
    // 4 A new heading over the old list
    for rows in [2, 10, 60] { for hold in [0.6, 1.0, 1.6] {
        let f = N("TextField", "Search"), old = (0..<rows).map { N("Button", $0 == 0 ? "Play top result" : "Play \($0) x") }, new = N("Button", "Play top result")
        let main = N("Group", nil, [N("List", nil, old.enumerated().map { N("Group", nil, [N("StaticText", "ABBA song \($0)"), N("Link", "ABBA \($0)"), $1]) })]), area = N("WebArea", nil, [f, N("Link", "Home"), N("Link", "Library"), main]), a = win("x.z", "Z", [area]), m = FakeMac(a); area.page = "https://x/search?q=abba"
        a.onKey = { area.page = "https://x/search?q=queen"; m.after(0.2) { let h = N("Heading", "Results for Queen"); main.kids.insert(h, at: 0); h.adopt(a, main) }
            m.after(hold) { main.kids = []; main.add(N("Heading", "Results for Queen")); main.add(N("List", nil, [N("Group", nil, [N("StaticText", "Queen song"), new])])) } }
        works("the heading comes first, \(rows) old rows, \(hold) s", call(m, [["type": "queen", "into": "Search"], ["key": "return"], ["press": "Play top result", "when": "Queen"]]), old[0].pressed == 0 && new.pressed == 1, "\(old[0].pressed) \(m.now)")
    } }
    // The heading is replaced where it stands, and the old list stays for a while
    for hold in [1.0, 1.8] { for spins in [false, true] {
        let f = N("TextField", "Search"), old = (0..<60).map { N("Button", $0 == 0 ? "Play top result" : "Play \($0) x") }, new = N("Button", "Play top result"), head = N("Heading", "Results for abba")
        let main = N("Group", nil, [head, N("List", nil, old.enumerated().map { N("Group", nil, [N("StaticText", "ABBA song \($0)"), N("Link", "ABBA \($0)"), $1]) })]), area = N("WebArea", nil, [f, N("Link", "Home"), N("Link", "Library"), main]), a = win("x.z", "Z", [area]), m = FakeMac(a); area.page = "https://x/search?q=abba"
        a.onKey = { area.page = "https://x/search?q=queen"; m.after(0.2) { head.facts.names = ["Results for Queen"]; if spins { let l = N("StaticText", "Loading"); main.kids.insert(l, at: 1); l.adopt(a, main) } }
            m.after(hold) { main.kids = []; main.add(N("Heading", "Results for Queen")); main.add(N("List", nil, [N("Group", nil, [N("StaticText", "Queen song"), new])])) } }
        works("the heading is replaced, \(hold) s, loading: \(spins)", call(m, [["type": "queen", "into": "Search"], ["key": "return"], ["press": "Play top result", "when": "Queen"]]), old[0].pressed == 0 && new.pressed == 1, "\(m.now)")
    } }
    // An artist page that comes at once is pressed at once
    for flat in [false, true] { let f = N("ComboBox", "Search"), area = N("WebArea", nil, [f]), a = win("x.z", "Z", [area]), m = FakeMac(a); area.page = "https://x/abba"; var on = "", at = 0.0
        func show(_ who: String) { let b = N("Button", "Shuffle"), k = [N("Heading", who), N("StaticText", "Artist"), N("StaticText", "monthly audience"), b]; b.onPress = { on = who; at = m.now }; area.kids = [f]; area.add(N("Link", "Home")); if flat { k.forEach(area.add) } else { area.add(N("Group", nil, k)) } }
        show("Abba"); a.onKey = { m.after(1) { area.page = "https://x/queen"; show("Queen") } }
        works("an artist page, flat: \(flat)", call(m, [["type": "queen", "into": "Search"], ["key": "return"], ["press": "Shuffle", "when": "Queen"]]), on == "Queen" && at < 1.2, "\(on) \(at)") }
    // 7 The same search, but from another part of its results
    for part in ["page=3", "p=2", "start=20", "offset=20", "from=10"] {
        let f = N("TextField", "Search"), old = N("Button", "Open first"), new = N("Button", "Open first"), main = N("Group", nil, [N("Heading", "Results for abba, page 3"), old]), area = N("WebArea", nil, [f, main]), a = win("x.z", "Z", [area]), m = FakeMac(a); area.page = "https://x/search?q=abba&" + part
        a.onKey = { m.after(0.8) { area.page = "https://x/search?q=abba"; main.kids = []; main.add(N("Heading", "Results for abba, page 1")); main.add(new) } }
        works("the first page still comes: \(part)", call(m, [["type": "abba", "into": "Search"], ["key": "return"], ["press": "Open first", "when": "abba"]]), old.pressed == 0 && new.pressed == 1)
    }

    // 2 What is held follows the same rules
    for key in ["delete", "forward_delete", "cmd+delete", "cmd+q", "cmd+v", "cmd+return", "space"] { let a = win("x.z", "Z", []); check("not held: \(key)", call(FakeMac(a), [["key": key, "seconds": 1]]).failed && a.keys.isEmpty) }
    do { let a = win("x.z", "Z", []); works("with its effect", call(FakeMac(a), [["key": "delete", "seconds": 1, "effect": "delete"]]), a.keys.count == 1) }
    do { let f = N("TextArea", "Message"), a = win("x.z", "Z", []), m = FakeMac(a); m.after(0.3) { a.wins[0].add(f); a.focus = f }; stops("an app that wakes up is no game", call(m, [["key": "d"]]), "draws all by itself"); check("no letter", a.keys.isEmpty) }
    do { let f = N("TextArea", "Message"), a = win("x.z", "Z", []), m = FakeMac(a); a.painting = []; a.onKey = { if a.wins[0].kids.isEmpty { a.wins[0].add(f); a.focus = f } }; stops("nor one that shows a field in between", call(m, [["key": "d", "times": 5]]), "draws all by itself"); check("one letter, not five", a.keys.count == 1) }

    // 3 A number of a button is no field
    func two(_ role: String, _ name: String, id: String = "x.z") -> (FakeMac, [N]) { let all = [N(role, name), N(role, name)]; if role == "Button" { all.forEach { $0.takesFocus = false; $0.takesInsert = false } }; return (FakeMac(win(id, "Z", [N("Group", "One", [N("StaticText", "Song A"), all[0]]), N("Group", "Two", [N("StaticText", "Song B"), all[1]])])), all) }
    for step in [["type": "x", "into": "#2"], ["file": "/a.png", "into": "#2"], ["fill": "#2"], ["set": "#2", "to": "on"]] as [[String: Any]] {
        let (m, all) = two("Button", "Play"), k = Memory(); m.files = ["/a.png"]; check("it has a number", call(m, k, [["press": "Play"]]).text.contains("#2 button")); let r = call(m, k, [step]); check("a button is not pressed by \(step.keys.sorted()[0])", r.failed && r.text.contains("is no ") && all[1].pressed == 0, r.text)
    }
    // 10 A number in "in" is that number, or nothing
    do { let (m, all) = two("TextField", "Comment"), other = N("TextField", "Line 2"), k = Memory(), a = m.apps[0]; a.wins[0].add(other); check("fields get numbers", call(m, k, [["type": "x", "into": "Comment"]]).text.contains("#2 textfield")); works("return goes to that field", call(m, k, [["key": "tab", "in": "#2"]]), a.focus === all[1]) }
    do { let g = N("TextField", "Line 2"), a = win("x.z", "Z", [g]); stops("an old number is not the field Line 2", call(FakeMac(a), [["key": "return", "in": "#2", "effect": "none"]]), "is not there"); check("no key", a.keys.isEmpty) }
    do { let p = N("Button", "Go"), a = win("x.z", "Z", [N("Group", "2", [p]), N("Button", "Go")]); stops("nor the place 2", call(FakeMac(a), [["press": "Go", "in": "#2"]]), "is not in"); check("nothing is pressed", p.pressed == 0); works("a place 2 by its name", call(FakeMac(a), [["press": "Go", "in": "2"]]), p.pressed == 1) }
    do { let a = win("x.z", "Z", []), m = FakeMac(a); a.painting = [Painted.Word(text: "2", box: .init(x: 10, y: 10, width: 20, height: 20))]; check("nor a painted 2", call(m, [["press": "#2"]]).failed && a.clicks.isEmpty) }

    // 5 The proof stands in the app where the job ends
    do { let a = win("x.z", "Z", [N("StaticText", "Saved")]), b = win("x.b", "B", [N("Button", "Export")]); stops("Saved stands in the first app", call(FakeMac(a, b), [["app": "B", "press": "Export"]], "Saved"), "is not there") }
    do { let go = N("Button", "Export"), a = win("x.z", "Z", [N("StaticText", "Saved")]), b = win("x.b", "B", [go]), m = FakeMac(a, b); go.onPress = { m.after(1) { b.wins[0].add(N("StaticText", "Saved")) } }; works("and here in the second", call(m, [["app": "B", "press": "Export"]], "Saved")) }
    do { let play = N("Button", "Play"), a = win("x.z", "Z", [play]), b = win("x.b", "B", [N("Button", "Go")]), m = FakeMac(a, b); m.after(0.5) { play.facts.names = ["Pause"] }; stops("nor is a button of the first one asked", call(m, [["app": "B", "press": "Go"]], "Pause"), "is not there") }

    // All is done, and the song still loads
    func song(after: Double?) -> (FakeMac, N) { let p = N("Button", "Play"), m = FakeMac(win("x.z", "Z", [p])); p.onPress = { if let after { m.after(after) { p.facts.names = ["Pause"] } } }; return (m, p) }
    for after in [0.0, 6, 7.5] { let (m, p) = song(after: after); works("a song that starts after \(after) s", call(m, [["press": "Play"]], "Pause"), p.pressed == 1 && m.now < after + 0.3, "\(m.now)") }
    do { let (m, p) = song(after: nil), r = call(m, [["press": "Play"]], "Pause"); check("one that never starts", r.failed && p.pressed == 1 && m.now > 7.9 && m.now < 8.5 && r.text.contains("all steps are done and confirmed") && r.text.contains("Step 1 is done, do not repeat it") && r.text.contains("one look: {\"app\": \"Z\", \"steps\": [{\"wait\": \"Pause\"}], \"find\": \"Pause\"}"), "\(m.now) \(r.text)") }
    do { let (m, p) = song(after: 12), k = Memory(); _ = call(m, k, [["press": "Play"]], "Pause"); let r = Act(m, k).run(try! Job(["app": "Z", "steps": [["wait": "Pause"]], "find": "Pause"])); works("and the one look finds it", r, r.text.contains("button \"Pause\"") && p.pressed == 1 && m.now < 13.5, "\(m.now) \(r.text)") }
    do { let (m, _) = song(after: nil); check("only asking stays short", call(m, [], "Pause").failed && m.now < 4.5, "\(m.now)") }
    // 6, 9 Dragging: right before it, and right after
    func across(_ to: N, covered: Bool = false, row: Bool = false) -> (FakeMac, FakeApp, FakeApp, N) {
        let name = N("StaticText", "photo.jpg").at(20, 100, 100, 20), f = row ? N("Row", nil, [name]).at(20, 100, 100, 20) : name, a = FakeApp("x.z", "Z", N("Window", "Z", [f]).at(0, 0, 400, 500)), o = FakeApp("x.o", "O", N("Window", "O", [to]).at(covered ? 0 : 500, 0, 400, 500)), m = FakeMac(a, o)
        if covered { a.over = o; for w in [a.wins[0], o.wins[0]] { w.onPlace = { a.over = a.wins[0].box!.maxX <= o.wins[0].box!.minX ? nil : o } } }
        a.onDrag = { o.wins[0].add(N("StaticText", "dropped")) }; return (m, a, o, name)
    }
    let drag: [[String: Any]] = [["drag": "photo.jpg", "to": "Drop zone", "to_app": "O"]]
    func zone() -> N { N("Group", "Drop zone").at(600, 200, 100, 50) }
    for row in [false, true] { let (m, a, _, f) = across(zone(), covered: true, row: row), was = a.wins[0].onPlace; a.wins[0].onPlace = { was?(); f.facts.names = [a.wins[0].box!.width > 401 ? "taxes.pdf" : "photo.jpg"] }; stops("its line is used again for another file, a row: \(row)", call(m, drag), "changed just before"); check("not that one", a.drags.isEmpty && a.wins[0].box?.width == 400) }
    do { let t = zone(), (m, a, o, _) = across(t, covered: true), was = o.wins[0].onPlace; o.wins[0].onPlace = { was?(); t.facts.names = ["Other zone"] }; stops("nor when the goal is another one", call(m, drag), "changed just before"); check("not there", a.drags.isEmpty) }
    do { let t = N("TextField", "Drop zone").at(600, 200, 100, 50), (m, a, o, _) = across(t, covered: true), was = o.wins[0].onPlace; o.wins[0].onPlace = { was?(); if o.wins[0].kids.count == 1 { o.wins[0].add(N("Button", "Allow").at(900, 400, 10, 10)) } }; stops("it asks while the windows move", call(m, drag), "permission"); check("nothing goes there", a.drags.isEmpty && o.wins[0].box?.minX == 0) }
    do { let (m, a, o, _) = across(zone()); a.onDrag = { let h = N("StaticText", "Drop files here"); o.wins[0].add(h); m.after(0.2) { h.gone = true } }; stops("only a hint for a moment", call(m, drag), "did not arrive") }

    // 8 A slow app is known as slow
    for need in [0.7, 1.0] { let b = N("Button", "Fine"), a = win("x.z", "Z", [b, N("StaticText", "Ready")]), m = FakeMac(a), k = Memory()
        a.wins[0].busy = { let t = m.waits.last ?? 1.5; if t < need { m.now += t; return true }; m.now += need; return false }
        works("an app that needs \(need) s", call(m, k, [["press": "Fine"], ["press": "Fine"], ["press": "Fine"]], "Ready"), b.pressed == 3 && m.now < 4 * need + 2.5, "\(m.now)"); let n = m.waits.count; m.now += 61; _ = call(m, k, [["press": "Fine"]]); check("after a minute it gets another chance", m.waits[n...].contains(0.6)) }

    // Typed, and then the page has no time for a moment
    do { let f = N("ComboBox", "Search", value: "old"), web = N("WebArea", nil, [f]), a = win("x.z", "Z", [web]), m = FakeMac(a); var deaf = 0; a.onType = { _ in deaf = 2 }; f.busy = { if deaf > 0 { deaf -= 1; return true }; return false }; works("no answer right after typing", call(m, [["type": "abba", "into": "Search"]]), f.facts.value == "abba") }
    do { let f = N("ComboBox", "Search", value: "old"), web = N("WebArea", nil, [f]), a = win("x.z", "Z", [web]), m = FakeMac(a); var deaf = false; a.onType = { _ in deaf = true }; f.busy = { deaf }; check("not for ever", call(m, [["type": "abba", "into": "Search"]]).failed && m.now < 12, "\(m.now)") }
    // Chrome selects, and says so a moment later
    for (over, want) in [("replace", "Bob"), ("add", "AnnBob")] { for web in [true, false] { let f = N("TextField", "Name", value: "Ann"), (m, _) = { let m = FakeMac(win("x.z", "Z", [web ? N("WebArea", nil, [f]) : f])); return (m, 0) }(); var from: Double?; f.onSelect = { from = from ?? m.now; return m.now - from! >= 0.2 }
        works("selected 0.2 s late, \(over), web: \(web)", call(m, [["type": "Bob", "into": "Name", "over": over]]), f.facts.value == want && m.now < 1, "\(f.facts.value ?? "") \(m.now)") } }
    do { let f = N("TextField", "Name", value: "Ann"), a = win("x.z", "Z", [N("WebArea", nil, [f])]), m = FakeMac(a); f.onSelect = { false }; stops("one that never says so", call(m, [["type": "Bob", "into": "Name", "over": "replace"]]), "could not be selected"); check("nothing is typed, and soon", a.typed.isEmpty && f.facts.value == "Ann" && m.now < 1, "\(m.now)") }
    // 11 A file before a button that only has its name in it
    func finder(_ buttons: [String], _ files: [String]) -> (FakeMac, FakeApp, [N]) { let b = buttons.map { N("Button", $0) }, a = win("x.z", "Z", b + [N("List", "files", files.enumerated().map { N("TextField", nil, value: $1).at(10, 100 + 30 * Double($0), 80, 20) }).at(0, 90, 400, 300)]); return (FakeMac(a), a, b) }
    for buttons in [["Open box folder"], ["Open box folder", "Close box folder"]] { let (m, a, b) = finder(buttons, ["box"]); works("the file box, beside \(buttons.count) buttons", call(m, [["press": "box"]]), a.clicks.count == 1 && b.allSatisfy { $0.pressed == 0 }) }
    do { let (m, a, b) = finder(["box"], ["box"]); works("a button box is still a button", call(m, [["press": "box"]]), b[0].pressed == 1 && a.clicks.isEmpty) }
    do { let (m, a, b) = finder(["Open box folder"], ["other"]); works("and a part of a name still counts", call(m, [["press": "box"]]), b[0].pressed == 1 && a.clicks.isEmpty) }
    do { let b = N("Button", "Initiate search"), f = N("ComboBox", "Search"), a = win("x.z", "Z", [b, f]); works("a button before the field of that name", call(FakeMac(a), [["press": "Search"]]), b.pressed == 1) }
}
