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
            // Chrome does what is asked, and says so a moment later.
            if !old.isEmpty, try !until(most: 0.6, { node.select(range) }) { throw Stop(why: "the text that is in it could not be selected") }
        }

        if text.contains("\n"), facts.role != "AXTextArea" || Rules.isSearch(facts) { throw Stop(why: "\(short(name)) takes only one line") }
        (typedIn, typedOn) = (node, Left([tree], memory.pressed.map { $0.app == app.id ? $0.page : [] } ?? []))  // a press on the field may have hidden the page already
        if behind, !app.isFront() {
            try goOn()
            guard field.isWeb ? node.write(goal) : { node.focus(); return node.select(range) || old.isEmpty }() && node.insert(text) else { throw Stop(why: "\(short(name)) takes no text while \(app.name) is behind") }
            began = true
            guard try until(most: 2, { try self.stands(goal, in: node, facts) }) else { throw Stop(why: "\(short(name)) did not take the text while \(app.name) is behind") }
            return
        }
        if field.isWeb { memory.pages.insert(app.id); try front() }  // a page takes no focus while its app is behind
        try ready()
        // Without the keyboard it cannot go anywhere else, and the app may stay in the background. Web pages do not notice such a change.
        if !field.isWeb {
            try stillFree()
            if node.insert(text) {
                began = true
                if try until(most: 0.6, { try self.stands(goal, in: node, facts) }) { return }
                guard try node.read()?.facts.text == old else { throw Stop(why: "after typing, something else stands in the field") }
                began = false
                try ready()
            }
        }
        try front(); try ready(); try stillFree()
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
        if facts.text.isEmpty, try node.read()?.facts.text.isEmpty ?? true { said.append("What stands in this terminal cannot be read, so whether it was typed is not checked."); return }
        guard try until(most: 1.5, { try node.read()?.facts.text.contains(text) ?? false }) else { throw Stop(why: "what was typed does not stand in the terminal") }
    }
    func asksNothing(_ facts: Facts) throws {
        if facts.text.isEmpty { try onlyShell() }
        if Rules.asksInTerminal(facts.text) { throw Stop(why: "a program in this terminal asks for a permission or a password. Only the user answers that") }
    }

    static func pieces(_ text: String) -> [String] {
        text.reduce(into: [String]()) { all, letter in
            if letter != "\n", let last = all.last, last != "\n", last.utf16.count + String(letter).utf16.count <= piece { all[all.count - 1].append(letter) } else { all.append(String(letter)) }
        }
    }

    /// Search fields complete by themselves, so there it is enough how it begins.
    private func stands(_ goal: String, in node: Node, _ before: Facts) throws -> Bool {
        let now: Facts?
        do { now = try node.read()?.facts } catch let stop as Stop where stop.why == Stop.busy { return false }  // a page that builds its suggestions. It is looked at again
        guard let now, now.value != nil else { return false }
        let a = Self.plain(now.text), b = Self.plain(goal)
        return a == b || (Rules.isSearch(before) && a.hasPrefix(b))
    }
    /// Apps make curly quotes and hard spaces by themselves.
    private static func plain(_ text: String) -> String {
        [("\u{00A0}", " "), ("’", "'"), ("‘", "'"), ("“", "\""), ("”", "\"")].reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
            .split(whereSeparator: \.isNewline).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)  // editors differ in how many breaks they show
    }

    func fieldKey(_ key: Chord, _ step: Job.Step) throws {
        var (all, node) = try holder(step), found: Seen?
        // While a page builds its suggestions, it may leave out the field, or all of itself, for a moment.
        _ = try until { found = all.flatMap(\.all).first { $0.node.isSame(node) }; if found == nil { (all, node) = try holder(step) }; return found != nil }
        guard let seen = found, let tree = all.first(where: { t in t === seen || seen.ups.contains { $0 === t } }) else { throw Stop(why: "the field is gone") }
        let facts = seen.facts
        if Rules.isSecret(facts) { throw Stop(why: "no keys go to \(short(seen.line))") }
        if Rules.isTerminal(app, facts) { try asksNothing(facts) }
        if tree.asksPermission { throw Stop(why: "the window asks for a permission. Only the user answers that") }
        if Rules.isClaude(app) || Rules.isTerminal(app, facts) && (Rules.cyclesMode(facts.text) || Rules.isTerminal(app) && app.inTerminal() != nil), key.key == "tab" && key.held == [.shift] { throw Stop(why: Rules.mode) }
        if key.presses, try hasMenu() { throw Stop(why: "a menu is open. Press what is in it by its name") }
        let isEnter = key.key == "return"  // also with cmd or shift, since each app sends with another one
        if !isEnter, let no = Rules.objection(key.key == "space" && key.isPlain ? .fine : key.judge(inField: true), step.effect) { throw Stop(why: "\(key.words): \(no)") }
        if isEnter {
            try mainButton(of: seen, tree, step)
            if Rules.isMessage(facts), !Rules.isSearch(facts), step.effect != .send { throw Stop(why: "return may send what stands in \(short(seen.line)). Say effect: send with when, if the user asked for that") }
            if !Rules.isSearch(facts), step.effect == nil { throw Stop(why: "return in \(short(seen.line)) may do something that cannot be undone. Say what it does with effect: none, send, buy or delete") }
        }
        if seen.isWeb { try front() }
        try focus(node); try front(); try focus(node)
        try stillFree()
        guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away before the key") }
        if isEnter, Rules.isSearch(facts), !Rules.isFind(facts), !Left.isOpen(facts.text, all, since: typedOn.address) { searched = Left(all, typedOn.trees) }
        began = true
        app.key(key)
    }
    private func holder(_ step: Job.Step) throws -> ([Seen], Node) {
        let all = Array(try trees().prefix(step.effect == .send ? 1 : .max))
        guard let name = step.inside else {
            guard let typedIn else { throw Stop(why: "a key needs in: the name of the field, or a type step before it") }
            return (all, typedIn)
        }
        let fit = fit(name)
        for tree in all { if let h = try fit != nil ? numbered(fit!, name, tree) : Find.field(name, in: tree, inside: nil), h.target.facts.isField { return (all, h.target.node) } }
        throw Stop(why: "a field \"\(short(name))\" is not there")
    }

    // The focus

    func front() throws {
        if app.isFront() { return }
        if behind { throw Stop(why: "this only works with \(app.name) in front, and behind says that it stays where it is. Behind go press without how, menu, set, type, wait and looking") }
        app.bringToFront()
        if try until(most: 6, { self.app.isFront() }) { return }  // some answer nothing for 2 to 5 s while they come. A stop costs more
        // Some need long to start.
        if app.isNew { app.bringToFront() }
        guard app.isNew, try until(most: 12, { self.app.isFront() }) else { throw Stop(why: "the app does not come to the front") }
    }
    /// Somebody may open another window just then. As long as nothing is typed, the app comes to the front once more.
    func focus(_ node: Node) throws {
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
    func hasFocus(_ node: Node) throws -> Bool {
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
