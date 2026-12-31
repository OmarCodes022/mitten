import Foundation

/// A new chat, which has no title yet, and a hint that is told as text.
func titleTests() {
    /// The Claude app with a new session: a list at the left, and nothing that says where it goes.
    func new() -> (FakeMac, FakeApp, N) {
        let send = N("Button", "Send").at(1500, 920, 30, 30), list = ["shop", "notes"].map { N("Button", "New session in \($0)") }
        let app = FakeApp("com.anthropic.claudefordesktop", "Claude", N("Window", "Claude", [N("WebArea", nil, [N("Group", "Sessions", list), N("Group", "Primary pane", [N("Heading", "What\u{2019}s up next?"), N("TextArea", "Prompt").at(900, 920, 580, 24), send])])]).at(0, 0, 2000, 1000))
        return (FakeMac(app), app, send)
    }
    let hello: [String: Any] = ["type": "Hello", "into": "Prompt"]
    for last in [["press": "Send"], ["press": "Send", "in": "Primary pane", "effect": "send"], ["press": "Send", "in": "Primary pane", "effect": "send", "when": "New session"]] as [[String: Any]] {
        let (m, _, send) = new(); works("the first message of a new chat: \(last.keys.sorted())", job(m, "Claude", [hello, last]), send.pressed == 1) }
    for last in [["key": "return"], ["key": "return", "effect": "send"], ["key": "return", "in": "Prompt", "effect": "send", "when": "What's up next?"]] as [[String: Any]] {
        let (m, a, _) = new(); works("and with return: \(last.keys.sorted())", job(m, "Claude", [hello, last]), a.keys == [Chord("return")]) }

    // Send often comes only after something is written
    func late(_ kids: [N], other: [N] = []) -> (FakeMac, FakeApp, N) {
        let send = N("Button", "Send"), text = N("TextArea", "Message"), a = FakeApp("x.c", "Chat", N("Window", "Anna", [text] + kids), N("Window", "Bob", other)), m = FakeMac(a); var isLate = false; text.takesInsert = false
        a.onType = { _ in if !isLate { isLate = true; m.after(0.8) { a.wins.first { $0.facts.names == ["Anna"] }!.add(send) } } }; return (m, a, send)
    }
    let anna: [[String: Any]] = [["type": "Hello", "into": "Message"], ["press": "Send"]]
    do { let bob = N("Button", "Send"), (m, _, send) = late([], other: [bob]); works("the Send of the window that was written in", job(m, "Chat", anna), send.pressed == 1 && bob.pressed == 0) }
    do { let odd = N("Button", "Send feedback"), (m, _, send) = late([odd]); works("not one that only begins like it", job(m, "Chat", anna), send.pressed == 1 && odd.pressed == 0) }
    do { let b = N("Button", "Send message"), m = FakeMac(FakeApp("x.c", "Chat", N("Window", "Anna", [N("TextArea", "Message"), b]))); works("but a longer name is found", job(m, "Chat", anna), b.pressed == 1) }

    // "Tip: ..." in an empty field: an invisible letter, and the hint right behind it
    let tip = "\u{FEFF}Tip: Hide the sidebar", text = "A text of more than twenty letters, for sure"
    /// real: it is a text after all, which begins with a mention. stuck: and nothing deletes it.
    func field(real: Bool = false, stuck: Bool = false, lines: Int = 1, last: Bool = false, _ value: String? = nil) -> (m: FakeMac, a: FakeApp, f: N) {
        let old = value ?? tip, f = N("TextArea", "Prompt", value: old, (0..<lines).map { n in let own = N("StaticText", nil, value: "\u{FEFF}"), hint = N("StaticText", nil, value: "part \(n)"); return N("Group", nil, last ? [hint, own] : [own, hint]) })
        f.breaks = 1; var isAll = false; f.marks = { isAll = !$0; return true }; f.takesKeys = false
        let a = FakeApp("x.z", "Z", N("Window", "Z", [N("WebArea", nil, [f])])), m = FakeMac(a); var past: [String] = []
        a.onType = { past.append(f.facts.value!); f.facts.value = !real && f.facts.value == old && !isAll ? $0 : f.facts.value! + $0 }  // letters over a selected hint go astray
        a.onKey = { switch a.keys.last { case Chord("delete"): if real, !stuck { past.append(f.facts.value!); f.facts.value = "" }; case Chord("z", [.cmd]): if let p = past.popLast() { f.facts.value = p }; default: break } }
        return (m, a, f)
    }
    func write(_ m: FakeMac, _ over: String) -> (text: String, failed: Bool) { job(m, "Z", [["type": text, "into": "Prompt", "over": over]]) }
    for over in ["replace", "add"] { for last in [false, true] { let x = field(last: last); works("a hint is no text, \(over)", write(x.m, over), x.f.facts.value == text && x.m.now < 1.5, "\(x.f.facts.value!) \(x.m.now)") } }
    do { let x = field(real: true); works("a real text that looks like a hint is replaced", write(x.m, "replace"), x.f.facts.value == text) }
    do { let x = field(), r = write(x.m, "add"); check("what went away is told", r.text.contains("as a hint does") && r.text.contains("Hide the sidebar"), r.text) }
    do { let x = field(real: true); works("and added to", write(x.m, "add"), x.f.facts.value == tip + text) }
    do { let x = field(real: true, stuck: true); stops("a real text that does not go away", write(x.m, "replace"), "the old text is back"); check("it stands there as before", x.f.facts.value == tip) }
    do { let x = field(real: true, stuck: true, lines: 2); stops("two paragraphs are no hint", write(x.m, "replace"), "does not go away"); check("nothing typed", x.a.typed.isEmpty && x.f.facts.value == tip) }
    do { let much = tip + String(repeating: " and more", count: 30), x = field(real: true, stuck: true, much); stops("a long text is no hint", write(x.m, "replace"), "does not go away"); check("nothing typed either", x.a.typed.isEmpty) }
}
