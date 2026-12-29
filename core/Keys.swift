import Foundation

/// A key and what is held down with it, like "return", "f5" or "cmd+shift+s".
struct Chord: Equatable {
    enum Held: String, CaseIterable { case cmd, shift, option, control }
    let key: String, held: Set<Held>
    var seconds = 0.0  // how long it is held down, in a game
    static let named = ["return", "escape", "tab", "space", "delete", "forward_delete", "up", "down", "left", "right", "home", "end", "page_up", "page_down"] + (1...20).map { "f\($0)" }
    static let help = "a letter, a digit or one of \(named.prefix(14).joined(separator: ", ")), f1 to f20, with cmd, shift, option or control before it, like cmd+shift+s"

    init(_ key: String, _ held: Set<Held> = []) { self.key = key; self.held = held }
    init?(_ text: String) {
        var parts = text.lowercased().components(separatedBy: "+")
        if text.hasSuffix("+") { parts = Array(parts.dropLast(2)) + ["+"] }  // cmd++ makes things larger
        guard let last = parts.popLast(), Self.named.contains(last) || last.count == 1 && last.unicodeScalars.allSatisfy({ $0.value > 0x20 && $0.value != 0x7F }) else { return nil }
        let held = parts.compactMap(Held.init)
        guard held.count == parts.count, Set(held).count == held.count else { return nil }
        if last.count == 1, Set(held).isSubset(of: [.shift]), !last.allSatisfy({ $0.isLetter || $0.isNumber }) { return nil }
        self.init(last, Set(held))
    }
    /// A letter alone is typed, not pressed. Only games take it as a key, and only there something happens while it is held.
    var isForGames: Bool { seconds > 0 || key.count == 1 && isPlain }
    var words: String { (Held.allCases.filter(held.contains).map(\.rawValue) + [key]).joined(separator: "+") }
    var isPlain: Bool { held.isSubset(of: [.shift]) }
    /// The ones that press what has the focus, or the main button.
    var presses: Bool { key == "return" || key == "space" }

    // What these do is the same in all apps of the Mac, and none of it is lost.
    private static let harmless = Set(("cmd+a cmd+c cmd+x cmd+v cmd+z cmd+shift+z cmd+f cmd+g cmd+shift+g cmd+n cmd+shift+n cmd+t cmd+shift+t cmd+s cmd+o cmd+w cmd+l cmd+r cmd+m cmd+h cmd+, cmd++ cmd+- cmd+= cmd+0 cmd+[ cmd+] "
        + "cmd+k cmd+b cmd+i cmd+u cmd+y cmd+shift+[ cmd+shift+] control+tab control+shift+tab").split(separator: " ").compactMap { Chord(String($0))?.words } + (1...9).map { "cmd+\($0)" })
    private static let moves: Set = ["up", "down", "left", "right", "home", "end", "page_up", "page_down", "tab", "escape"]
    var isMove: Bool { Self.moves.contains(key) }
    var isQuiet: Bool { isPlain && key != "tab" && key != "escape" && (Self.moves.contains(key) || key.hasSuffix("delete")) }
    func judge(inField: Bool) -> Rules.Verdict {
        if key == "delete" || key == "forward_delete" { return inField && held.isSubset(of: [.shift, .option]) ? .fine : .looks(.delete, hard: false) }
        if key == "return", !isPlain { return .looks(.send, hard: false) }
        if Self.harmless.contains(words) || Self.moves.contains(key) && !held.contains(.control) || key == "tab" { return .fine }
        return .unclear("what \(words) does differs from app to app")
    }
}

/// Keys that go to the app as it stands, not to a field that was named.
extension Act {
    func key(_ chord: Chord, _ times: Int, _ step: Job.Step) throws {
        if chord.isForGames { return try play(chord, times, step) }
        // Each time anew: the key before may have opened a question, or led to another page.
        var quiet: Node?
        for n in 0..<times {
            if n > 0 { mac.sleep(0.03); if ["up", "down", "left", "right", "delete"].contains(chord.key) { try goOn() } else { try stillFree() }
                guard app.isFront() else { throw Stop(why: "another window came in front of the app after \(n) times") } }
            var step = step
            if n > 0 { step.inside = nil }  // from here on, whatever has the focus
            let now = chord.isQuiet ? try app.focused() : nil
            defer { quiet = now }
            if n > 0, let now, let quiet, now.isSame(quiet), let facts = try now.read()?.facts, chord.isMove || typedIn != nil {
                // These choose nothing by themselves, so it is enough that the same place still has the focus. When something else has it, all is checked.
                if let typedIn, !(try hasFocus(typedIn)) { throw Stop(why: "the focus went away after \(n) times") }
                if facts.isSecret || facts.isField && Rules.isSecret(facts) { throw Stop(why: "no keys go to a field for a secret") }
                if Rules.isTerminal(app) || facts.isField && Rules.isTerminal(app, facts) { do { try asksNothing(facts) } catch let e as Stop { throw Stop(why: "after \(n) times: \(e.why)") } }
                app.key(chord)
                continue
            }
            let was = chord.key == "tab" ? try app.focused() : nil
            let count = mac.copies()
            do { try once(chord, step) } catch let e as Stop where n > 0 { throw Stop(why: "after \(n) times: \(e.why)") }
            if ["cmd+c", "cmd+x"].contains(chord.words) { try copied(since: count) }
            if chord.key == "tab" {
                // It has gone on to the next one. Some apps say so a moment later.
                typedIn = nil
                _ = try until(most: 0.4) { try was.map { w in try !(self.app.focused()?.isSame(w) ?? false) } ?? true }
            }
        }
    }
    private func once(_ chord: Chord, _ step: Job.Step) throws {
        if chord.words == "cmd+v" { try mayPaste(step) }
        if step.inside != nil || typedIn != nil && chord.isPlain { return try fieldKey(chord, step) }
        let all = try trees()
        guard let tree = all.first else { throw Stop(why: "no window of it can be read") }
        // Finding or copying answers nothing. Everything else might.
        let isOther = chord.held.contains(.cmd) && chord.key != "w" && chord.judge(inField: true) == .fine
        if !isOther, tree.asksPermission { throw Stop(why: "the window asks for a permission. Only the user answers that") }
        try front()
        let now = try app.focused(), at = try holding(now, all)
        if let facts = try now?.read()?.facts, Rules.isSecret(facts) { throw Stop(why: "no keys go to a field for a secret") }
        if let at, Rules.isSecret(at.facts) { throw Stop(why: "no keys go to \(short(at.line))") }
        if let at, at.facts.isField, chord.isPlain || chord.key == "return" { typedIn = at.node; return try fieldKey(chord, step) }
        if let at, at.facts.isField, Rules.isTerminal(app, at.facts) { try asksNothing(at.facts) } else if Rules.isTerminal(app) { try readsTerminals(step.move) }
        if chord.key == "tab", chord.held == [.shift], Rules.isClaude(app) || Rules.isTerminal(app) && (app.inTerminal() != nil || all.flatMap(\.all).contains { $0.facts.isField && Rules.cyclesMode($0.facts.text) }) { throw Stop(why: Rules.mode) }
        if chord.presses, tree.isBlind { try asksNoPainted() }
        if chord.presses || Rules.isClaude(app) && !["escape", "up", "down"].contains(chord.key), try hasMenu() { throw Stop(why: "a menu is open. Press what is in it by its name") }
        if chord.presses, chord.isPlain {
            let held = at.flatMap { a in ([a] + a.ups.prefix(4)).first { Facts.controls.contains($0.facts.role) || $0.node.canPress() } }
            if let held { try allow(held, tree, step, exact: true) }
            else if step.effect == nil { throw Stop(why: "nobody knows what \(chord.words) presses here. Press it by its name, or say what it does with effect") }
            if chord.key == "return" { try mainButton(of: at ?? tree, tree, step) }
        } else if let no = Rules.objection(chord.judge(inField: at?.facts.isField ?? false), step.effect) { throw Stop(why: "\(chord.words): \(no)") }
        try stillFree()
        guard app.isFront() else { throw Stop(why: "another window came in front of the app, so no key was pressed") }
        began = true
        app.key(chord)
    }
    /// The field that has the focus. Web pages may name a part inside of it.
    private func holding(_ now: Node?, _ all: [Seen]) throws -> Seen? {
        var at = now, first: Seen?
        for _ in 0..<5 {
            guard let node = at else { break }
            if let s = all.lazy.flatMap(\.all).first(where: { $0.node.isSame(node) }) { if s.facts.isField { return s }; first = first ?? s }
            at = node.parent()
        }
        return first
    }
    /// Return presses the main button of the sheet or window too.
    func mainButton(of seen: Seen, _ tree: Seen, _ step: Job.Step) throws {
        for around in [seen] + seen.ups where around.up == nil || around.facts.isDialog {
            guard let main = try around.node.defaultButton()?.read()?.facts.names, !main.isEmpty else { continue }
            if Rules.answersPermission(main) { throw Stop(why: Self.permission) }
            if let no = Rules.objection(Rules.judge(main, dialog: tree.all.flatMap(\.facts.names)), step.effect) { throw Stop(why: "return presses \"\(short(main[0]))\": \(no)") }
        }
    }
}
