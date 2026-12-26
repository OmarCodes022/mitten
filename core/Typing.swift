import Foundation

/// Text and keys. They only go to an element that has the focus, asked again before each piece.
extension Act {
    static let piece = 20  // letters in one key event

    func type(_ text: String, _ field: Seen, _ tree: Seen, _ over: Job.Over?) throws {
        let facts = field.facts, name = field.line
        if Rules.isSecret(facts) { throw Stop(why: "\(short(name)) is for a secret, and those only the user types") }
        if tree.asksPermission { throw Stop(why: "the window asks for a permission. Only the user answers that") }
        if Rules.isTerminal(app, facts) { return try typeInTerminal(text, field.node, facts) }
        let old = facts.text
        let replaces = over == .replace || (over == nil && Rules.isSearch(facts))
        if !old.isEmpty, over == nil, !replaces { throw Stop(why: "there is text in it already. Say over: replace or add") }
        let start = replaces ? "" : old, goal = start + text
        let node = field.node, range = replaces ? NSRange(location: 0, length: old.utf16.count) : NSRange(location: old.utf16.count, length: 0)
        func ready() throws {
            try focus(node)
            if !old.isEmpty, !node.select(range) { throw Stop(why: "the text that is in it could not be selected") }
        }

        if text.contains("\n"), facts.role != "AXTextArea" || Rules.isSearch(facts) { throw Stop(why: "\(short(name)) takes only one line") }
        typedIn = node
        if field.isWeb { try front() }  // a page takes no focus while its app is behind
        try ready()
        // Without the keyboard it cannot go anywhere else, and the app may stay in the background. Web pages do not notice such a change.
        if !field.isWeb {
            try goOn()
            if node.insert(text) {
                began = true
                if try until(most: 0.6, { try self.stands(goal, in: node, facts) }) { return }
                guard try node.read()?.facts.text == old else { throw Stop(why: "after typing, something else stands in the field") }
                began = false
                try ready()
            }
        }
        try front(); try ready()
        var sent = ""
        for part in Self.pieces(text) {
            try goOn()
            guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away while typing. Typed so far: \(sent.count) letters") }
            began = true
            if part == "\n" { app.softReturn() } else { app.type(part) }
            sent += part
            guard try until(most: 3, { try self.stands(start + sent, in: node, facts) }) else { throw Stop(why: "what was typed does not stand in the field") }
        }
    }

    /// All that was ever written stands in the field of a terminal, so there is nothing to select or replace.
    private func typeInTerminal(_ text: String, _ node: Node, _ facts: Facts) throws {
        if text.contains("\n") { throw Stop(why: "a line break in a terminal runs the command. Type one line, then key return") }
        try asksNothing(facts)
        typedIn = node
        try front(); try focus(node)
        for part in Self.pieces(text) {
            try goOn()
            guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away while typing") }
            began = true
            app.type(part)
        }
        guard try until(most: 1.5, { try node.read()?.facts.text.contains(text) ?? false }) else { throw Stop(why: "what was typed does not stand in the terminal") }
    }
    private func asksNothing(_ facts: Facts) throws {
        if facts.text.isEmpty { throw Stop(why: "what stands in this terminal cannot be read, so nobody knows what a key would answer. Use a command instead") }
        if Rules.asksInTerminal(facts.text) { throw Stop(why: "a program in this terminal asks for a permission or a password. Only the user answers that") }
    }

    static func pieces(_ text: String) -> [String] {
        text.reduce(into: [String]()) { all, letter in
            if letter != "\n", let last = all.last, last != "\n", last.utf16.count + String(letter).utf16.count <= piece { all[all.count - 1].append(letter) } else { all.append(String(letter)) }
        }
    }

    /// Search fields complete by themselves, so there it is enough how it begins.
    private func stands(_ goal: String, in node: Node, _ before: Facts) throws -> Bool {
        guard let now = try node.read()?.facts, now.value != nil else { return false }
        let a = Self.plain(now.text), b = Self.plain(goal)
        return a == b || (Rules.isSearch(before) && a.hasPrefix(b))
    }
    /// Apps make curly quotes and hard spaces by themselves.
    private static func plain(_ text: String) -> String {
        [("\u{00A0}", " "), ("’", "'"), ("‘", "'"), ("“", "\""), ("”", "\"")].reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
            .split(whereSeparator: \.isNewline).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)  // editors differ in how many breaks they show
    }

    func key(_ key: Key, _ step: Job.Step) throws {
        let (all, node) = try holder(step)
        guard let seen = all.flatMap(\.all).first(where: { $0.node.isSame(node) }), let tree = all.first(where: { t in t === seen || seen.ups.contains { $0 === t } }) else { throw Stop(why: "the field is gone") }
        let facts = seen.facts
        if Rules.isSecret(facts) { throw Stop(why: "no keys go to \(short(seen.line))") }
        if Rules.isTerminal(app, facts) { try asksNothing(facts) }
        if tree.asksPermission { throw Stop(why: "the window asks for a permission. Only the user answers that") }
        if key == .enter {
            // It presses the main button of the sheet or window too.
            for around in seen.ups where around.up == nil || around.facts.isDialog {
                guard let main = try around.node.defaultButton()?.read()?.facts.names, !main.isEmpty else { continue }
                if Rules.answersPermission(main) { throw Stop(why: Self.permission) }
                if let no = Rules.objection(Rules.judge(main, dialog: tree.all.flatMap(\.facts.names)), step.effect) { throw Stop(why: "return presses \"\(short(main[0]))\": \(no)") }
            }
            if Rules.isMessage(facts), !Rules.isSearch(facts), step.effect != .send { throw Stop(why: "return may send what stands in \(short(seen.line)). Say effect: send with when, if the user asked for that") }
            if !Rules.isSearch(facts), step.effect == nil { throw Stop(why: "return in \(short(seen.line)) may do something that cannot be undone. Say what it does with effect: none, send, buy or delete") }
        }
        if seen.isWeb { try front() }
        try focus(node); try front(); try focus(node)
        try goOn()
        guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away before the key") }
        if key == .enter, Rules.isSearch(facts) { searched = all }
        began = true
        app.key(key)
    }
    private func holder(_ step: Job.Step) throws -> ([Seen], Node) {
        let all = Array(try trees().prefix(step.effect == .send ? 1 : .max))
        guard let name = step.inside else {
            guard let typedIn else { throw Stop(why: "a key needs in: the name of the field, or a type step before it") }
            return (all, typedIn)
        }
        for tree in all { if let h = try Find.field(name, in: tree, inside: nil) { return (all, h.target.node) } }
        throw Stop(why: "a field \"\(short(name))\" is not there")
    }

    // The focus

    func front() throws {
        if app.isFront() { return }
        app.bringToFront()
        guard try until(most: 3, { self.app.isFront() }) else { throw Stop(why: "the app does not come to the front") }
    }
    /// Somebody may open another window just then. As long as nothing is typed, the app comes to the front once more.
    private func focus(_ node: Node) throws {
        for again in [false, true] {
            if try hasFocus(node) { return }
            node.focus()
            if try until(most: 0.7, { try self.hasFocus(node) }) { return }
            _ = node.press()  // some pages only take it from a click on the field
            if try until(most: 1.5, { try self.hasFocus(node) }) { return }
            guard !again, !began, !app.isFront() else { break }
            try front()
        }
        throw Stop(why: app.isFront() ? "the field does not take the focus, so nothing was typed" : "another window came in front of the app, so nothing was typed. Do the same step again")
    }
    /// The app itself says what has the focus. A web page may name a part inside the field.
    private func hasFocus(_ node: Node) throws -> Bool {
        var at = try app.focused()
        for _ in 0..<4 {
            guard let now = at else { return false }
            if now.isSame(node) { return true }
            guard let role = try now.read()?.facts, !role.isField else { return false }  // another field inside is another field
            at = now.parent()
        }
        return false
    }
}
