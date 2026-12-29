import Foundation

/// The title beside the field, as in wide windows of apps with a narrow field in the middle, and a hint that is told as text.
func titleTests() {
    let long = "Plan the summer party", steps: [[String: Any]] = [["type": "Hello", "into": "Prompt"], ["press": "Send", "effect": "send", "when": long]]
    /// A window of 2,000 points: a list at the left, a bar over the chat, the field in the middle.
    func wide(window: String = "Plan the summer party - Notes", title: String? = "Plan the summer party", bar: (Double, Double) = (400, 1600), first: [N] = [], tabs: [N] = [], list: Double = 150, _ more: [N] = []) -> (FakeMac, FakeApp, N) {
        let send = N("Button", "Send").at(1500, 920, 30, 30), row = N("Link", "Plan the summer party").at(20, list, 300, 30)
        let head = N("Group", nil, first + (title.map { [N("PopUpButton", $0, [N("StaticText", $0).at(430, 50, 180, 16)]).at(424, 48, 200, 24)] } ?? []) + [N("StaticText", "work").at(700, 50, 60, 16)]).at(bar.0, 41, bar.1, 40)
        let app = FakeApp("x.w", "Wide", N("Window", window, [N("WebArea", window, [N("Group", nil, tabs).at(200, 0, 1790, 40), N("Group", "Sessions", [row]).at(0, 41, 390, 950), N("Group", nil, [head, N("TextArea", "Prompt").at(900, 920, 580, 24), send] + more).at(400, 41, 1600, 950)]).at(0, 0, 2000, 1000)]).at(0, 0, 2000, 1000))
        return (FakeMac(app), app, send)
    }
    func sent(_ what: String, _ x: (FakeMac, FakeApp, N)) { works(what, job(x.0, "Wide", steps), x.2.pressed == 1) }
    func not(_ what: String, _ x: (FakeMac, FakeApp, N)) { stops(what, job(x.0, "Wide", steps), "not proven where this goes"); check("not sent: \(what)", x.2.pressed == 0) }
    sent("a title at the left of a wide window", wide())
    sent("the window has only that name", wide(window: long))
    sent("the project stands beside it, in the bar and in the name of the window", wide(window: "Plan the summer party work"))
    do {  // "Anna" and "Berg" as two texts side by side are one name, and somebody else
        let send = N("Button", "Send").at(1500, 920, 30, 30), head = N("Group", nil, [N("Heading", "Anna").at(424, 48, 60, 24), N("StaticText", "Berg").at(490, 48, 60, 24)]).at(400, 41, 1600, 40)
        let m = FakeMac(FakeApp("x.w", "Wide", N("Window", "Anna Berg", [N("WebArea", nil, [N("Group", nil, [head, N("TextArea", "Prompt").at(900, 920, 580, 24), send]).at(400, 41, 1600, 950)])]).at(0, 0, 2000, 1000)))
        stops("two texts side by side are one name", job(m, "Wide", [["type": "Hello", "into": "Prompt"], ["press": "Send", "effect": "send", "when": "Anna"]]), "not proven where this goes"); check("not sent to Anna Berg", send.pressed == 0)
    }
    for (name, title) in [("Plan the summer party again", long), ("Plan the summer party and Budget - Notes", long)] { not("a longer name of the window: \(name)", wide(window: name, title: title)) }
    not("the first of two tabs, while the name of the window is late", wide(title: "Budget", tabs: [N("Button", "\(long) Close tab", [N("StaticText", long).at(210, 10, 150, 16)]).at(205, 6, 170, 28), N("Button", "Budget Close tab", [N("StaticText", "Budget").at(400, 10, 150, 16)]).at(395, 6, 170, 28)]))
    not("another chat is open, and it is only in the list", wide(window: "Budget - Notes", title: "Budget"))
    not("the list begins at the top", wide(window: "Budget - Notes", title: "Budget", list: 45))
    not("the window has another name", wide(window: "Budget - Notes"))
    not("the name stands in the middle of the name of the window", wide(window: "Notes: Plan the summer party"))
    not("the window has a longer word", wide(window: "Plan the summer partying"))
    not("nothing in the bar", wide(title: nil))
    not("a longer title", wide(title: "Plan the summer party again"))
    not("another text comes first in the bar", wide(first: [N("StaticText", "Budget").at(405, 50, 15, 16)]))
    not("a bar beside the field", wide(bar: (400, 450)))
    not("a second field that the bar does not cover", wide([N("TextArea", "Message").at(1990, 920, 200, 24)]))
    not("a tab of another chat", wide(window: "Budget - Notes", title: "Budget", tabs: [N("Button", "Plan the summer party Close tab", [N("StaticText", long).at(210, 10, 150, 16)]).at(205, 6, 170, 28)]))
    do { let (m, a, send) = wide(); works("return sends there too", job(m, "Wide", [steps[0], ["key": "return", "effect": "send", "when": long]]), a.keys == [Chord("return")] && send.pressed == 0) }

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
