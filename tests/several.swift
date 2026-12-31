import Foundation

/// The same Mac, but with a clock that really goes, ten times as fast, for calls that are open at the same time.
private final class LiveMac: FakeMac {
    static let speed = 10.0
    private let start = ProcessInfo.processInfo.systemUptime
    override var now: Double { get { (ProcessInfo.processInfo.systemUptime - start) * Self.speed } set {} }
    override func sleep(_ s: Double) { Thread.sleep(forTimeInterval: s / Self.speed) }
}
/// A client that notes which answer comes when.
private final class Client {
    let mac: LiveMac, lock = NSLock(); var got: [Int: (text: String, at: Double)] = [:], order: [Int] = [], lines: [String] = [], calls: Calls!
    init(_ apps: FakeApp...) {
        mac = LiveMac(); mac.apps = apps
        calls = Calls(mac) { [unowned self] line in
            let d = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any], id = d?["id"] as? Int ?? -1, r = d?["result"] as? [String: Any]
            lock.withLock { lines.append(line); order.append(id); got[id] = (((r?["content"] as? [[String: Any]])?.first?["text"] as? String) ?? "\(d ?? [:])", mac.now) }
        }
    }
    func send(_ d: [String: Any]) { calls.take(String(decoding: try! JSONSerialization.data(withJSONObject: d), as: UTF8.self)) }
    func call(_ id: Int, _ app: String, _ steps: [[String: Any]]) { send(["id": id, "method": "tools/call", "params": ["name": "act", "arguments": ["app": app, "steps": steps] as [String: Any]] as [String: Any]]) }
    func cancel(_ id: Int) { send(["method": "notifications/cancelled", "params": ["requestId": id]]) }
    func rest(_ s: Double) { Thread.sleep(forTimeInterval: s / LiveMac.speed) }
    func text(_ id: Int) -> String? { lock.withLock { got[id]?.text } }
    /// nil when it has not come within so many seconds.
    func answer(_ id: Int, within most: Double) -> String? { let last = mac.now + most; while mac.now < last { if let t = text(id) { return t }; rest(0.1) }; return text(id) }
}
private func win(_ id: String, _ name: String, _ kids: [N]) -> FakeApp { FakeApp(id, name, N("Window", name, kids).at(0, 0, 500, 500)) }

/// Several calls at the same time.
func severalTests() {
    // "No, wait" comes before the press that cannot be taken back
    do { let b = N("Button", "Delete"), o = N("Button", "Bold"), a = win("x.a", "A", [b, o]), c = Client(a); let talks = NSLock(); var isTalking = true
        Options.isTalkedTo = { talks.withLock { isTalking } }; defer { Options.isTalkedTo = { false } }
        c.call(1, "A", [["press": "Bold"], ["press": "Delete", "effect": "delete"]]); for _ in 0..<200 where o.pressed == 0 { c.rest(0.1) }; c.rest(3); check("nothing is sent while they talk", o.pressed == 1 && b.pressed == 0 && c.text(1) == nil, "\(o.pressed) \(b.pressed)")
        talks.withLock { isTalking = false }; check("and then it is", c.answer(1, within: 10)?.hasPrefix("Done") == true && b.pressed == 1)
        talks.withLock { isTalking = true }; c.call(2, "A", [["press": "Delete", "effect": "delete"]]); c.rest(3); c.cancel(2); c.rest(3); talks.withLock { isTalking = false }; c.rest(5); check("they said never mind", b.pressed == 1 && c.text(2) == nil)
        talks.withLock { isTalking = true }; c.call(9, "A", [["if": "Bold", "then": [["press": "Delete", "effect": "delete"]]]]); c.rest(4); check("also not inside of an if", b.pressed == 1 && c.text(9) == nil); c.cancel(9); c.rest(3)
        talks.withLock { isTalking = true }; c.call(3, "A", [["press": "Delete", "effect": "delete"]]); check("a television does not hold it for ever", c.answer(3, within: 45) != nil && b.pressed == 2) }
    // Sending waits too, without a word for it, whichever way it goes out
    for (what, step) in [("a button", ["press": "Send"]), ("a longer name", ["press": "Nachricht senden"]), ("return", ["key": "return", "in": "Message"]), ("a place", ["press_at": [20, 20]])] as [(String, [String: Any])] {
        let b = N("Button", what == "a longer name" ? "Nachricht senden" : "Send").at(10, 10, 40, 20), a = win("x.a", "A", [b, N("TextArea", "Message").at(10, 100, 200, 40)]), c = Client(a); let talks = NSLock(); var isTalking = true
        Options.isTalkedTo = { talks.withLock { isTalking } }; defer { Options.isTalkedTo = { false } }
        func out() -> Int { b.pressed + a.keys.count + a.clicks.count }
        c.call(1, "A", [step]); c.rest(2); check("sending waits while they talk: \(what)", out() == 0 && c.text(1) == nil)
        talks.withLock { isTalking = false }; check("and goes out then: \(what)", c.answer(1, within: 10)?.hasPrefix("Done") == true && out() == 1, c.text(1) ?? "") }
    // One that waits holds up nobody
    do { let b = N("Button", "Play"), a = win("x.a", "A", []), z = win("x.z", "Z", [b]), c = Client(a, z)
        for n in 1...3 { c.call(n, "A", [["wait": "Finished", "seconds": 60]]) }; c.rest(3); let from = c.mac.now; c.call(4, "Z", [["press": "Play"]]); c.call(5, "A", [])
        let t = c.answer(4, within: 20), u = c.answer(5, within: 20); check("a call while three others wait", t?.hasPrefix("Done") == true && b.pressed == 1 && u != nil && c.mac.now - from < 8, "\(t ?? "nothing") \(c.mac.now - from)"); check("they wait on", c.text(1) == nil && c.text(2) == nil)
        c.cancel(2); a.wins[0].kids = [N("StaticText", "Finished")]; check("two waits see it in the same window", c.answer(1, within: 15)?.hasPrefix("Done") == true && c.answer(3, within: 15)?.hasPrefix("Done") == true); c.rest(3); check("the one that was called off says nothing", c.text(2) == nil && c.order.count == 4)
        check("the hands are free afterwards", { c.call(6, "Z", [["press": "Play"]]); return c.answer(6, within: 10) != nil }() && b.pressed == 2) }
    // In the order in which they came, and nothing in between the steps of one
    do { let f = N("TextArea", "Text"), g = N("TextArea", "Paper"), a = win("x.a", "A", [N("WebArea", nil, [f])]), z = win("x.z", "Z", [N("WebArea", nil, [g])]), c = Client(a, z), log = NSMutableArray()
        for x in [a, z] { x.onType = { _ in log.add(x.name) } }
        for n in 0..<10 { c.call(n, n % 2 == 0 ? "A" : "Z", [["type": String(repeating: "\(n)", count: 60), "into": n % 2 == 0 ? "Text" : "Paper", "over": "add"]]) }; _ = c.answer(9, within: 60)
        let want = (0..<10).flatMap { Array(repeating: $0 % 2 == 0 ? "A" : "Z", count: 3) }; check("ten calls that type, one after the other", c.order == Array(0..<10) && log as! [String] == want, "\(c.order) \(log.count)")
        check("no letter in the wrong field", Set(f.facts.value ?? "") == Set("02468") && Set(g.facts.value ?? "") == Set("13579") && f.facts.value?.count == 300 && g.facts.value?.count == 300) }
    // Neither side starves
    do { let b = N("Button", "Play"), a = win("x.a", "A", []), z = win("x.z", "Z", [b]), c = Client(a, z); c.call(0, "A", [["wait": "Finished", "seconds": 100]]); c.rest(2); a.wins[0].kids = [N("StaticText", "Finished")]
        b.onPress = { c.mac.sleep(0.5) }; for n in 1...75 { c.call(n, "Z", [["press": "Play"]]); c.rest(0.4) }; let t = c.answer(0, within: 60), then = b.pressed; check("a wait gets its look while others keep coming", t != nil && then < 75, "\(then)"); check("and all others are done", { _ = c.answer(75, within: 60); return b.pressed == 75 }()) }
    // Called off while it stands in the line, and the end of the client
    do { let b = N("Button", "Play"), z = win("x.z", "Z", [b]), c = Client(z); b.onPress = { c.mac.sleep(5) }; c.call(1, "Z", [["press": "Play"]]); c.rest(1); c.call(2, "Z", [["press": "Play"]]); c.call(3, "Z", [["press": "Play"]]); c.cancel(2); _ = c.answer(3, within: 40); check("called off before its turn", b.pressed == 2 && c.order == [1, 3], "\(c.order)")
        c.call(4, "Z", [["wait": "never", "seconds": 600]]); c.call(5, "Z", [["wait": "never", "seconds": 600]]); c.rest(4); let from = c.mac.now; c.calls.end(); check("the client is gone: all end at once and say nothing", c.mac.now - from < 8 && c.order == [1, 3], "\(c.mac.now - from)") }
    do { let b = N("Button", "Play"), p = N("Button", "Stop"), z = win("x.z", "Z", [b, p]), c = Client(z, win("x.a", "A", [N("StaticText", "Ready")])); b.onPress = { c.mac.sleep(5) }; c.call(1, "A", [["wait": "never", "seconds": 60]]); c.rest(2); c.call(2, "Z", [["press": "Play"], ["press": "Stop"]]); c.call(3, "Z", []); c.rest(2); c.cancel(2)
        check("the one that has the hands is called off: the next one gets them", c.answer(3, within: 20) != nil && b.pressed == 1 && p.pressed == 0 && c.order == [3]); c.mac.apps[1].wins[0].kids = [N("StaticText", "never")]; check("and the wait beside it goes on to its end, under its own id", c.answer(1, within: 20)?.hasPrefix("Done") == true && c.order == [3, 1]) }
    // Questions that need no hands are answered at once
    do { let c = Client(win("x.z", "Z", [N("Button", "Play")])); c.call(1, "Z", [["press": "Play"], ["wait": "never", "seconds": 30]]); c.send(["id": 2, "method": "ping"]); check("a ping during a job", c.order.first == 2); c.call(3, "Z", []); c.send(["id": 4, "method": "tools/call", "params": ["name": "click"]]); check("a wrong tool blocks nobody", c.answer(4, within: 20) != nil && c.answer(3, within: 20) != nil); c.calls.end() }
    // An app that hangs
    do { let b = N("Button", "Play"), a = win("x.a", "A", [N("StaticText", "Loading")]), z = win("x.z", "Z", [b]), c = Client(a, z); var hangs = false; a.hangs = { hangs }; c.call(1, "A", [["gone": "Loading", "seconds": 30]]); c.rest(3); hangs = true; c.call(2, "Z", [["press": "Play"]]); check("a call beside a wait on an app that hangs", c.answer(2, within: 6) != nil); c.rest(8); check("an app that hangs has not finished", c.text(1) == nil, c.text(1) ?? ""); hangs = false; a.wins[0].kids = []; check("and when it is back, it goes on", c.answer(1, within: 15)?.hasPrefix("Done") == true, c.text(1) ?? "") }
}

/// What a call may still trust after it has waited. Another one runs in the middle of its wait, in the same thread.
func strangerTests() {
    func act(_ m: FakeMac, _ h: Hands, _ app: String, _ steps: [[String: Any]], _ k: Memory = Memory()) -> (text: String, failed: Bool) { Act(m, k, h).run(try! Job(["app": app, "steps": steps])) }
    func chat() -> (FakeMac, FakeApp, FakeApp, N) { let f = N("TextArea", "Paper"), a = win("x.a", "A", [N("StaticText", "Anna"), f, N("TextArea", "Notes"), N("Button", "Play")]), z = win("x.z", "Z", [N("Button", "Play")]); return (FakeMac(a, z), a, z, f) }
    let ready: (FakeApp) -> Void = { $0.wins[0].add(N("StaticText", "Finished")) }
    let last: [String: Any] = ["key": "return", "effect": "none"]
    do { let (m, a, _, _) = chat(), h = Hands(); m.after(6) { ready(a) }; works("nobody else was there: return goes to the field as before", act(m, h, "A", [["type": "hello", "into": "Paper"], ["wait": "Finished", "seconds": 60], last]), a.keys == [Chord("return")]) }
    do { let (m, a, z, _) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "Z", [["press": "Play"]]); z.inFront = true; a.inFront = false }; m.after(6) { ready(a) }; works("another app was used: it comes to the front again", act(m, h, "A", [["type": "hello", "into": "Paper"], ["wait": "Finished", "seconds": 60], last]), a.keys == [Chord("return")] && a.inFront) }
    do { let (m, a, _, f) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "A", [["type": " Bob", "into": "Paper", "over": "add"]]) }; m.after(6) { ready(a) }; let r = act(m, h, "A", [["type": "hello", "into": "Paper"], ["wait": "Finished", "seconds": 60], last]); stops("the same field was used: no return", r, "another job has used A"); check("nothing is sent", a.keys.isEmpty && f.facts.value == "hello Bob" && r.text.contains("Steps 1 to 2 are done")) }
    for step in [["press": "Play"], ["type": "x", "into": "Notes"], ["press_at": [10, 10], "effect": "none"], ["key": "cmd+a"], ["menu": ["File", "New"]]] as [[String: Any]] { let (m, a, _, _) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "A", [["press": "Play"]]) }; m.after(6) { ready(a) }; stops("nor any other step there: \(step.keys.sorted()[0])", act(m, h, "A", [["wait": "Finished", "seconds": 60], step]), "another job has used A") }
    do { let (m, a, z, _) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "Z", [["press": "Play"]]) }; m.after(6) { ready(a) }; works("one that this call goes to only now", act(m, h, "A", [["wait": "Finished", "seconds": 60], ["app": "Z", "press": "Play"]]), z.wins[0].kids[0].pressed == 2) }
    do { let (m, a, z, _) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "Z", [["press": "Play"]]) }; m.after(6) { ready(a) }; stops("but not one that it was in before", act(m, h, "Z", [["press": "Play"], ["app": "A", "wait": "Finished", "seconds": 60], ["app": "Z", "press": "Play"]]), "another job has used Z"); check("pressed twice, not three times", z.wins[0].kids[0].pressed == 2) }
    do { let (m, a, _, _) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "A", []); _ = act(m, h, "A", [["wait": "Anna"]]) }; m.after(6) { ready(a) }; works("looking and waiting there takes nothing away", act(m, h, "A", [["type": "hello", "into": "Paper"], ["wait": "Finished", "seconds": 60], last]), a.keys.count == 1) }
    // Gone, because somebody has opened another page
    do { let l = N("StaticText", "Loading"), p = N("Button", "Next page"), a = win("x.a", "A", [l, p]), m = FakeMac(a), h = Hands(); p.onPress = { l.gone = true }; m.after(4) { _ = act(m, h, "A", [["press": "Next page"]]) }; stops("gone is no proof then", act(m, h, "A", [["gone": "Loading"]]), "that may be why"); let (n, b, _, _) = chat(); b.wins[0].add(l); l.gone = false; n.after(4) { l.gone = true }; works("and it is one alone", act(n, Hands(), "A", [["gone": "Loading"]])) }
    do { let (m, a, _, _) = chat(), h = Hands(); m.after(3) { _ = act(m, h, "A", [["press": "Play"]]) }; m.after(6) { ready(a) }; let r = act(m, h, "A", [["wait": "Finished", "seconds": 60]]); works("there, and it says that it was not alone", r, r.text.contains("Another job has used A")) }
    // The clipboard
    for other in ["cmd+c", "cmd+s"] { let (m, a, z, _) = chat(), h = Hands(); a.onKey = { if a.keys.last?.key == "c" { m.copied = "ours" } }; z.onKey = { if z.keys.last?.key == "c" { m.copied = "theirs" } }; m.after(4) { _ = act(m, h, "Z", [["key": other]]) }; m.after(7) { ready(a) }
        let r = act(m, h, "A", [["key": "cmd+c"], ["wait": "Finished", "seconds": 60], ["key": "cmd+v"]]); if other == "cmd+c" { stops("something else was copied meanwhile", r, "nothing is put in"); check("theirs stays, and is not put in", m.copied == "theirs" && a.keys.count == 1, m.copied) } else { works("nothing was copied meanwhile", r, m.copied == "mine" && a.keys.count == 2) } }
    // Numbers of two callers
    do { func row(_ n: String) -> N { N("Row", nil, [N("StaticText", n), N("Button", "Play"), N("Button", "Stop")]) }; let rows = ["Abba", "Queen"].map(row), m = FakeMac(win("x.a", "A", [N("List", nil, rows)])), k = Memory(), h = Hands(); check("one has numbers", act(m, h, "A", [["press": "Play"]], k).text.contains("#2 button \"Play\"")); check("the other one gets others", act(m, h, "A", [["press": "Stop"]], k).text.contains("#4 button \"Stop\"")); let r = act(m, h, "A", [["press": "#2"]], k); check("so #2 is never the one of somebody else", r.failed && rows[1].kids[2].pressed == 0, r.text) }
    // A text that is gone is told by the next one that somebody hears
    do { let (m, a, _, _) = chat(), h = Hands(); m.after(2) { a.hangs = { m.now < 9 } }; m.after(9) { ready(a) }; works("a wait lives through an app that hangs", act(m, h, "A", [["wait": "Finished", "seconds": 60]]), m.now < 15, "\(m.now)"); let (n, b, _, _) = chat(); n.after(2) { b.hangs = { true } }; stops("and says so when it never comes back", act(n, Hands(), "A", [["wait": "Finished", "seconds": 20]]), "does not answer") }
}
