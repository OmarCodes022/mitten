import Foundation

private func page(_ f: N, web: Bool = true) -> (FakeMac, FakeApp) { let a = FakeApp("x.z", "Z", N("Window", "Z", [web ? N("WebArea", nil, [f]) : f])); return (FakeMac(a), a) }
private func write(_ m: FakeMac, _ text: String, _ over: String) -> (text: String, failed: Bool) { job(m, "Z", [["type": text, "into": "Letter", "over": over]]) }

/// Drafts on web pages: their paragraphs are no places, so no number says where the end is.
func draftTests() {
    let old = "Dear Ann,\nsecond line"
    func letter(_ role: String = "TextArea", _ value: String = old) -> N { let f = N(role, "Letter", value: value); f.breaks = 1; f.marks = { _ in true }; return f }
    for (over, want) in [("replace", "Bob"), ("add", old + " Bob")] {
        let text = over == "add" ? " Bob" : "Bob"
        do { let f = letter(), (m, _) = page(f); works("a draft of two paragraphs, \(over)", write(m, text, over), f.facts.value == want && m.now < 0.3, "\(f.facts.value ?? "") \(m.now)") }
        do { let f = letter(), (m, _) = page(f); var from: Double?; f.marks = { _ in from = from ?? m.now; return m.now - from! >= 0.2 }; works("marked 0.2 s late, \(over)", write(m, text, over), f.facts.value == want && m.now < 1, "\(m.now)") }
        do { let f = letter(), (m, a) = page(f); f.marks = { _ in false }; stops("never marked, \(over)", write(m, text, over), "could not be selected"); check("nothing is typed, \(over)", a.typed.isEmpty && f.facts.value == old && m.now < 1) }
        do { let f = letter(), (m, _) = page(f); f.marks = nil; f.breaks = 0; works("an app without marks, \(over)", write(m, text, over), f.facts.value == want) }
        for (role, web) in [("TextField", true), ("ComboBox", true), ("TextArea", false)] { let f = letter(role, "Dear Ann"), (m, _) = page(f, web: web); f.breaks = 0; var asked = false; f.marks = { _ in asked = true; return true }; works("no draft: \(role), web \(web), \(over)", write(m, text, over), !asked && f.facts.value == (over == "add" ? "Dear Ann Bob" : "Bob"), f.facts.value ?? "") }
    }
    // In the web view of macOS the numbers are right, when all letters count
    for over in ["replace", "add"] { let f = letter("TextArea", "Dear Ann\n\u{FEFF}\nBest"), (m, _) = page(f); f.breaks = 0; f.marks = nil; _ = write(m, "Bob", over); check("a letter that nobody sees, \(over)", f.facts.value == (over == "add" ? "Dear Ann\n\u{FEFF}\nBestBob" : "Bob"), f.facts.value?.debugDescription ?? "") }
    for (value, want) in [("one\n\n", "oneBob\n\n"), ("\none", "\noneBob")] { let f = letter("TextArea", value), (m, _) = page(f); f.breaks = 0; f.marks = nil; _ = write(m, "Bob", "add"); check("empty lines around: \(value.debugDescription)", f.facts.value == want, f.facts.value?.debugDescription ?? "") }
    // How a page tells it afterwards
    func shows(_ value: @escaping (String) -> String, _ over: String, web: Bool = true) -> (text: String, failed: Bool) { let f = letter(), (m, a) = page(f, web: web); f.breaks = 0; f.takesKeys = false; f.takesInsert = false; a.onType = { f.facts.value = value($0) }; return write(m, "Bob", over) }
    for sign in ["1. ", "12. ", "• ", "◦ "] { check("in a list, with its sign: \(sign)", !shows({ sign + $0 }, "replace").failed) }
    for breaks in ["\n", "\n\n\n"] { check("in an empty paragraph at the end, \(breaks.count)", !shows({ old + breaks + $0 }, "add").failed) }
    for (what, value) in [("something is left before it", { (t: String) in "Dear " + t }), ("something is left after it", { $0 + " line" }), ("other letters", { _ in "1. Eve" }), ("nothing", { _ in old })] as [(String, (String) -> String)] { check("not taken for right: \(what)", shows(value, "replace").failed) }
    // The letters after a break wait until the break is there
    do { let f = letter(), (m, a) = page(f); f.takesKeys = false; var seen = f.facts.value!, early = false, at = -9.0; a.onType = { if m.now - at < 0.15 { early = true }; seen = seen == old ? $0 : seen + $0; f.facts.value = seen }; a.onSoft = { at = m.now; m.after(0.15) { seen += "\n"; f.facts.value = seen } }
        works("a break that needs 0.15 s", write(m, "One\nTwo", "replace"), !early && f.facts.value == "One\nTwo", f.facts.value ?? "") }
    // The old text goes first. When that or the typing does not work, it comes back
    /// left: what stays when all is deleted. undo: what each cmd+z brings.
    func editor(left: String = "", undo: [String] = [old]) -> (FakeMac, FakeApp, N) {
        let f = letter(), (m, a) = page(f); var back = undo; f.takesKeys = false; a.onType = { f.facts.value! += $0 }
        a.onKey = { switch a.keys.last { case Chord("delete"): f.facts.value = left; case Chord("z", [.cmd]): if !back.isEmpty { f.facts.value = back.removeFirst() }; case Chord("z", [.cmd, .shift]): f.facts.value = "again"; default: break } }
        return (m, a, f)
    }
    func undone(_ a: FakeApp) -> Int { a.keys.filter { $0 == Chord("z", [.cmd]) }.count }
    do { let (m, a, f) = editor(); works("replaced", write(m, "Bob", "replace"), f.facts.value == "Bob" && undone(a) == 0) }
    for sign in ["1. ", "\u{2022} "] { let (m, a, f) = editor(left: sign); works("the sign of a list may stay: \(sign)", write(m, "Bob", "replace"), f.facts.value == sign + "Bob" && undone(a) == 0, f.facts.value!) }
    do { let (m, a, f) = editor(left: "@Ann"); stops("a part that stays", write(m, "Bob", "replace"), "as before"); check("the old text is back", f.facts.value == old && a.typed.isEmpty && undone(a) == 1) }
    do { let (m, a, f) = editor(left: old); stops("nothing goes away", write(m, "Bob", "replace"), "does not go away"); check("so nothing is taken back", f.facts.value == old && a.typed.isEmpty && undone(a) == 0) }
    do { let (m, a, f) = editor(left: "@Ann", undo: ["what the user wrote before"]); let r = write(m, "Bob", "replace"); check("one step too many is done again, and the old text is told", r.failed && undone(a) == 1 && a.keys.last == Chord("z", [.cmd, .shift]) && r.text.contains("second line") && a.typed.isEmpty, r.text); _ = f }
    do { let (m, a, f) = editor(left: "came late", undo: [old + "\ncame late"]); stops("the page adds something meanwhile", write(m, "Bob", "replace"), "as before"); check("the old text is back beside it", f.facts.value == old + "\ncame late" && a.keys.last == Chord("z", [.cmd]) && undone(a) == 1, f.facts.value!) }
    let long = "A text of more than twenty letters"
    do { let (m, a, f) = editor(undo: ["", old, "more"]); a.onType = { f.facts.value! += a.typed.count == 1 ? $0 : "" }; stops("the typing breaks off", write(m, long, "replace"), "the old text is back"); check("both steps are taken back, and no more", f.facts.value == old && undone(a) == 2) }
    do { let (m, a, f) = editor(undo: []); a.onType = { f.facts.value! += a.typed.count == 1 ? $0 : "" }; let r = write(m, long, "replace"); check("no way back: the old text is in the answer", r.failed && r.text.contains("NOT in the field") && r.text.contains("> Dear Ann,\n> second line\n") && undone(a) == 1, r.text) }
    // Another app comes in front after the old text went away
    func away(_ old: String = old, _ then: @escaping (FakeMac, FakeApp, N) -> Void = { _, _, _ in }) -> (r: (text: String, failed: Bool), m: FakeMac, a: FakeApp, f: N) {
        let (m, a, f) = editor(undo: ["", old]); f.facts.value = old; a.onType = { f.facts.value! += $0; a.inFront = false; then(m, a, f) }
        return (write(m, long, "replace"), m, a, f)
    }
    let much = (1...900).map { "Line \($0) of it" }.joined(separator: "\n")
    do { let x = away(much); check("it stays away: nothing is pressed, and all of the old text is told", x.r.failed && undone(x.a) == 0 && !x.a.inFront && x.m.now > 10 && x.m.now < 11 && x.r.text.contains("NOT in the field") && x.r.text.contains(much.replacingOccurrences(of: "\n", with: "\n> ")), "\(x.m.now) \(x.r.text.prefix(300))") }
    do { let x = away { m, a, _ in m.after(6) { a.inFront = true } }; check("it comes back after 6 s, and so does the old text", x.r.failed && x.f.facts.value == old && undone(x.a) == 2 && x.r.text.contains("the old text is back") && x.m.now < 7, "\(x.m.now) \(x.r.text)") }
    do { let x = away { m, a, f in m.after(6) { a.inFront = true; f.facts.value = "the user was faster" } }; check("the user has changed it: nothing is pressed", x.r.failed && undone(x.a) == 0 && x.f.facts.value == "the user was faster" && x.r.text.contains("> second line"), x.r.text) }
    do { let x = away { m, a, f in m.after(6) { a.inFront = true; f.facts.value = old } }; check("the user has brought it back", x.r.failed && undone(x.a) == 0 && x.f.facts.value == old && x.r.text.contains("the old text is back"), x.r.text) }
    do { let x = away { m, a, _ in m.after(6) { a.inFront = true; a.focus = nil } }; check("the focus is elsewhere: nothing is pressed", x.r.failed && undone(x.a) == 0 && x.r.text.contains("NOT in the field"), x.r.text) }
    for (count, fits) in [(20_000, true), (20_001, false)] { let (m, a, f) = editor(), text = String(repeating: "a", count: count); f.facts.value = text; let r = write(m, "Bob", "replace"); check("an old text of \(count) letters", fits ? !r.failed && f.facts.value == "Bob" : r.failed && f.facts.value == text && a.keys.isEmpty && r.text.contains("by hand"), String(r.text.prefix(200))) }
    do { let (m, a, f) = editor(undo: ["", old]); var off = false; a.onType = { f.facts.value! += $0; off = true }; let r = Act(m, stopped: { off }).run(try! Job(["app": "Z", "steps": [["type": long, "into": "Letter", "over": "replace"]]])); check("called off: it comes back all the same", r.failed && f.facts.value == old, r.text) }
    // An editor that remembers each change, and another field on the page
    func kept(_ first: String, late: Double = 0, records: Bool = true, _ typing: @escaping (Int, String) -> String? = { $1 }) -> (m: FakeMac, a: FakeApp, f: N, other: N) {
        let f = letter("TextArea", first), other = N("TextField", "Subject", value: "the subject"), a = FakeApp("x.z", "Z", N("Window", "Z", [N("WebArea", nil, [other, f])])), m = FakeMac(a); var past: [String] = [], next: [String] = [], n = 0
        func change(_ t: String) { if records { past.append(f.facts.value!) }; f.facts.value = t }
        f.takesKeys = false; a.onType = { n += 1; if let t = typing(n, $0) { change(f.facts.value! + t) } }
        a.onKey = { switch a.keys.last {
            case Chord("delete"): if late > 0 { m.after(late) { change("") } } else { change("") }
            case Chord("z", [.cmd]): if let p = past.popLast() { next.append(f.facts.value!); f.facts.value = p } else { other.facts.value = "" }
            case Chord("z", [.cmd, .shift]): if let p = next.popLast() { past.append(f.facts.value!); f.facts.value = p } else { other.facts.value = "the subject" }
            default: break } }
        return (m, a, f, other)
    }
    for (first, new) in [("Dear Ann", "Dear Ann, thank you for the letter and the cake"), ("Hi", "A much longer text, Hi, and so on"), ("D", "Do write to me again soon")] { let e = kept(first) { $0 > 1 ? nil : first == "D" ? "Do" : $1 }, r = write(e.m, new, "replace"); check("the old text is a part of the new one: \(first)", r.failed && r.text.contains("the old text is back") && e.f.facts.value == first && undone(e.a) == 2, "\(e.f.facts.value!) \(r.text)") }
    for late in [0.5, 1.2, 2.5] { let e = kept(old, late: late); works("deleted \(late) s late", write(e.m, "Bob", "replace"), e.f.facts.value == "Bob" && undone(e.a) == 0, e.f.facts.value!) }
    do { let e = kept(old, late: 5), r = write(e.m, "Bob", "replace"); check("deleted later than that: the old text is told", r.failed && e.a.typed.isEmpty && undone(e.a) == 0 && r.text.contains("> second line"), r.text) }
    do { let e = kept(old, records: false) { $0 > 1 ? nil : $1 }, r = write(e.m, long, "replace"); check("cmd+z goes to another field: it is made good again", r.failed && e.other.facts.value == "the subject" && undone(e.a) == 1 && r.text.contains("> second line"), "\(e.other.facts.value!) \(r.text)") }
    do { let e = kept(old) { $1 + ($0 == 2 ? " MY OWN WORDS" : "") }, r = write(e.m, long, "replace"); check("what the user writes behind it stays", r.failed && undone(e.a) == 0 && e.f.facts.value == long + " MY OWN WORDS" && r.text.contains("> second line"), "\(e.f.facts.value!) \(r.text)") }
    do { let e = kept(old) { $0 == 2 ? "other words" : $1 }, r = write(e.m, long, "replace"); check("what is gone with it is told", r.failed && e.f.facts.value == old && r.text.contains("Before that, this stood there") && r.text.contains("other words\n"), r.text) }
    do { let e = kept("Hi Ann") { $0 == 1 ? $1.replacingOccurrences(of: ":)", with: "\u{1F642}") : $1 }, r = write(e.m, "Hi Ann :) how are you, and how is the cat", "replace"); check("the editor makes a smile of it", r.failed && e.f.facts.value == "Hi Ann" && r.text.contains("the old text is back"), "\(e.f.facts.value!) \(r.text)") }
    do { var e: (m: FakeMac, a: FakeApp, f: N, other: N)!; e = kept("Hi Ann") { n, t in if n == 1 { e.f.facts.value = "Hi Ann :"; return nil }; return t }; let r = write(e.m, "Hi Ann :) how are you, and how is the cat", "replace"); check("a letter gets lost: the old text is not taken for back", r.failed && (e.f.facts.value == "Hi Ann") == r.text.contains("the old text is back"), "\(e.f.facts.value!) \(r.text)") }
    do { let (m, a, f) = editor(undo: ["Hi Ann, see you\ncame late", "more"]); f.facts.value = "Hi Ann, see you"; a.onType = { _ in f.facts.value = "H" }; let r = write(m, "Hi", "replace"); check("the new text is a part of the old one, and the page adds something", r.failed && f.facts.value == "Hi Ann, see you\ncame late" && undone(a) == 1 && r.text.contains("the old text is back"), "\(f.facts.value!) \(r.text)") }
    // Nobody hears the answer of a job that was called off
    do { let (m, a, f) = editor(undo: []); var off = false; a.onType = { f.facts.value! += $0; off = true }
        func call(_ steps: String) -> String { Server.answer("{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"act\",\"arguments\":{\"app\":\"Z\",\"steps\":[\(steps)]}}}", m, stopped: { off }) ?? "" }
        _ = call("{\"type\":\"\(long)\",\"into\":\"Letter\",\"over\":\"replace\"}"); off = false; let next = call(""), third = call("")
        check("called off without a way back: the next answer has the old text, once", next.contains("called off") && next.contains("> second line") && !third.contains("> second line"), next) }
    // Right to left, told in the order in which one sees it
    let hebrew = "\u{5E9}\u{5DC}\u{5D5}\u{5DD}"
    for (what, tells, isRight) in [("as one sees it", { (t: String) in t + " " + hebrew }, true), ("a letter is missing", { t in String(t.dropLast()) + " " + hebrew }, false)] as [(String, (String) -> String, Bool)] { let f = letter("TextArea", hebrew), (m, a) = page(f); f.breaks = 0; f.takesKeys = false; a.onType = { f.facts.value = tells($0) }; check("right to left: \(what)", write(m, " Bob", "add").failed != isRight) }
    for (first, tells) in [("Dear Ann,\nthis is long\n" + hebrew, { (t: String, was: String) in t + was }), ("Dear Ann,\nsee " + hebrew, { t, was in was.replacingOccurrences(of: "Dear", with: "raeD") + t })] as [(String, (String, String) -> String)] { let f = letter("TextArea", first), (m, a) = page(f); f.breaks = 0; f.takesKeys = false; a.onType = { f.facts.value = tells($0, first) }; check("a line without Hebrew has to be exact", write(m, " Bob", "add").failed) }
    check("the sign of a list only counts on a page", shows({ "1. " + $0 }, "replace", web: false).failed)
}
