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
        let node = field.node, isDraft = field.isWeb && facts.role == "AXTextArea"
        // Letters that nobody sees count too, and some editors keep one in each empty paragraph. Empty lines at the end do not.
        let raw = (facts.value ?? old).utf16, count = isDraft ? raw.count - raw.reversed().prefix { $0 == 10 }.count : old.utf16.count
        let range = NSRange(location: replaces ? 0 : count, length: replaces ? count : 0)
        func ready() throws {
            try focus(node)
            // Chrome does what is asked, and says so a moment later.
            if !old.isEmpty, try !until(most: 0.6, { (isDraft ? node.mark(end: !replaces) : nil) ?? node.select(range) }) { throw Stop(why: "the text that is in it could not be selected" + (isDraft && count >= 10_000 ? ". It is very long, so the user changes it by hand" : "")) }
        }

        if text.contains("\n"), facts.role != "AXTextArea" || Rules.isSearch(facts) { throw Stop(why: "\(short(name)) takes only one line") }
        (typedIn, typedOn) = (node, Left([tree], (pressed ?? memory.pressed).map { $0.app == app.id ? $0.page : [] } ?? []))  // a press on the field may have hidden the page already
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
        guard isDraft, replaces, !old.isEmpty else { return try send(text, after: start, to: node, facts, isDraft, hint: isDraft && field.mayBeHint) }
        let last = draft(node) ?? old, beside = tree.all.filter { $0.facts.isField && !Rules.isSecret($0.facts) && !$0.node.isSame(node) }.prefix(40).map(\.node)
        try clear(node, last, beside, hint: field.mayBeHint)
        do { try send(text, after: "", to: node, facts, true) } catch let stop as Stop {
            let (isBack, note) = bringBack(last, to: node, over: text, beside, stays: field.mayBeHint)
            if isBack { began = false; throw Stop(why: stop.why + ". So the old text is back" + note) }
            throw gone(stop.why + note + ". The old text is NOT in the field any more", last)
        }
    }

    /// In pieces, each of them seen in the field before the next one. hint: what stood there may go away by itself with the first one.
    private func send(_ text: String, after old: String, to node: Node, _ facts: Facts, _ isDraft: Bool, hint: Bool = false) throws {
        var sent = "", start = old
        parts = 0
        for part in Self.pieces(text) {
            try goOn()
            guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away while typing. Typed so far: \(sent.count) letters") }
            began = true
            if part == "\n" {
                func shown() -> String? { isDraft ? (try? node.read())??.facts.value : nil }
                let was = shown()
                app.softReturn()
                if was != nil { _ = try until(most: 0.4) { shown().map { $0 != was } ?? false } }  // the next letters must not come before the break
            } else { app.type(part) }
            sent += part; parts += 1
            guard try until(most: 3, {
                if try self.stands(start + sent, in: node, facts, draft: isDraft ? [start + sent, start + "\n" + sent] : []) { return true }
                guard hint, self.parts == 1, try self.stands(sent, in: node, facts, draft: [sent]) else { return false }
                start = ""
                if !old.isEmpty { self.said.append("What stood there went away with the first letters, as a hint does. If it was a text, it is gone. It said: \"\(short(old, 200))\".") }
                return true
            }) else { throw Stop(why: "what was typed does not stand in the field") }
        }
    }

    /// Some editors take only one letter over a selection, and some parts of a draft do not go at all. So the old text goes first, and comes
    /// back when not all of it went. The sign of a list may stay.
    private func clear(_ node: Node, _ old: String, _ beside: [Node], hint: Bool) throws {
        if old.utf16.count > Self.tellable { throw Stop(why: "the old text is longer than \(Self.tellable) letters, so it could not be told if something came in between. Nothing was changed. Say over: add, or the user replaces it by hand") }
        guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away, so nothing was typed") }
        (began, parts) = (true, 0)
        app.key(Chord("delete"))
        _ = soon(hint ? 0.6 : 3) { self.draft(node).map { $0 != old } ?? false }
        // A hint goes with the first letters, but not when it is selected. If it was a text after all, they do not stand there alone, and are taken back.
        if hint, draft(node) == old { _ = soon(0.6) { node.mark(end: true) ?? true }; return }
        if soon(1, { self.draft(node).map(Self.isEmpty) ?? false }) { return }
        // Without a change there is nothing to take back, and cmd+z would take something else.
        if draft(node) == old { throw gone("the old text does not go away, so nothing was typed. The page may only need longer, and then it is gone later", old) }
        guard bringBack(old, to: node, over: "", beside).isBack else { throw gone("only a part of the old text went away, and it does not come back. It is NOT whole in the field any more", old) }
        began = false
        throw Stop(why: "a part of the old text cannot be taken out, so it all stands there as before")
    }
    /// With cmd+z, one time for each of our own changes. When something else comes than what was there in between, that was one too many.
    /// The note says what somebody else had written there and is gone with it. stays: the old text may never have gone, and ours stands behind it.
    private func bringBack(_ old: String, to node: Node, over text: String, _ beside: [Node], stays: Bool = false) -> (isBack: Bool, note: String) {
        let new = Self.plain(text), first = Self.pieces(text).map(Self.flat).first { !$0.isEmpty }, left = draft(node)
        var isTaken = false  // one of our own changes, at least
        func isHere() -> Bool { app.isFront() && (try? hasFocus(node)) == true }
        func isOurs(_ now: String) -> Bool {
            let now = Self.withoutSign(Self.plain(now)), letters = now.filter { !$0.isWhitespace }
            return new.hasPrefix(now) || Self.runsLeft(now) && new.filter { !$0.isWhitespace }.prefix(letters.count).sorted() == letters.sorted()
        }
        /// An editor may have made something else of a letter, like a smile, so what it was on the way counts too.
        func isStep(_ now: String) -> Bool { isOurs(now) || Self.flat(left ?? "").hasPrefix(Self.flat(now)) }
        // The page may have added something of its own meanwhile. But the new text may have the old one in it.
        func isBack(_ now: String?) -> Bool {
            guard let now else { return false }
            let a = Self.flat(now), b = Self.flat(old)
            if a == b || text.isEmpty { return a.contains(b) }
            return isTaken && a.contains(b) && !isStep(now) && !(first.map { a.contains($0) && !b.contains($0) } ?? false)
        }
        func others() -> [String?] { beside.map { (try? $0.read())??.facts.value } }
        // The user, or the page, has written behind all that was sent. That stays.
        let sent = Self.flat(Self.plain(Self.pieces(text).prefix(parts).joined())), isForeign = !text.isEmpty && left.map { !isOurs($0) && !isBack($0) && !(stays && $0.filter { !$0.isWhitespace } == Self.plain(old + sent).filter { !$0.isWhitespace }) } ?? false
        // Whoever opened another app types there now, so this one is not pulled to the front. It may come back by itself.
        if !(isForeign && Self.flat(Self.plain(left!)).contains(sent)), isHere() || soon(10, isHere) && draft(node) == left {
            for _ in 0...parts + 2 {  // some editors make more steps of it
                guard let was = draft(node), !isBack(was), isHere() else { break }
                let before = others()
                app.key(Chord("z", [.cmd]))
                let isChanged = soon(0.6) { self.draft(node).map { $0 != was } ?? false }, now = draft(node) ?? was
                // An editor that remembers nothing leaves cmd+z to the page, and that may take it to another field.
                isTaken = isTaken || isChanged
                if isChanged ? isBack(now) || isStep(now) : others() == before { if isChanged { continue } else { break } }
                app.key(Chord("z", [.cmd, .shift])); mac.sleep(0.2); break
            }
        }
        let now = draft(node)
        return (isBack(now), isForeign && now != left ? ". Before that, this stood there:" + Self.told(left!) : "")
    }
    static let tellable = 20_000
    private func gone(_ why: String, _ old: String) -> Stop {
        lost = "This was all of it:" + Self.told(old)
        return Stop(why: why + ". " + lost!)
    }
    /// With a sign before each line, so that none of them can look like an answer of the tool.
    private static func told(_ text: String) -> String { "\n" + text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { "> \($0)\n" }.joined() + "Here it ends" }
    private func draft(_ node: Node) -> String? { (try? node.read())??.facts.text }
    /// Also after somebody has called it off, because the old text has to come back all the same.
    private func soon(_ most: Double, _ isSo: () -> Bool) -> Bool {
        let last = mac.now + most
        while !isSo() { guard mac.now < last else { return false }; mac.sleep(0.03) }
        return true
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
    private func stands(_ goal: String, in node: Node, _ before: Facts, draft: [String] = []) throws -> Bool {
        let now: Facts?
        do { now = try node.read()?.facts } catch let stop as Stop where stop.why == Stop.busy { return false }  // a page that builds its suggestions. It is looked at again
        guard let now, now.value != nil else { return false }
        let a = Self.plain(now.text), b = Self.plain(goal)
        if a == b || Rules.isSearch(before) && a.hasPrefix(b) { return true }
        // In a draft, the text may have gone into an empty paragraph at the end, and a list shows its sign before the line.
        let shown = Self.flat(a), line = Self.withoutSign(shown)
        if Self.runsLeft(shown) { return draft.contains { Self.sameLines(Self.plain($0), a) } }
        return draft.contains { [shown, line].contains(Self.flat(Self.plain($0))) }
    }
    /// Hebrew and Arabic are told in the order in which one sees them, so in such a line only the letters themselves can be compared.
    private static func sameLines(_ goal: String, _ now: String) -> Bool {
        let a = goal.split(separator: "\n").map { flat(String($0)) }, b = now.split(separator: "\n").map { flat(String($0)) }
        func letters(_ line: String) -> [Character] { line.filter { $0 != " " }.sorted() }
        return a.count == b.count && zip(a, b).allSatisfy { want, line in want == line || want == withoutSign(line) || runsLeft(line) && [line, withoutSign(line)].contains { letters($0) == letters(want) } }
    }
    private static func flat(_ s: String) -> String { s.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
    private static func isEmpty(_ draft: String) -> Bool { withoutSign(draft + " ").isEmpty }
    private static func withoutSign(_ line: String) -> String { line.replacingOccurrences(of: "^([•◦▪]|[0-9]+\\.)\\s+", with: "", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines) }
    private static func runsLeft(_ text: String) -> Bool { text.unicodeScalars.contains { (0x590...0x8FF).contains($0.value) || (0xFB1D...0xFDFF).contains($0.value) || (0xFE70...0xFEFC).contains($0.value) } }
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
            // In a message it sends, like the button. In a form or a terminal it may do anything.
            let isText = (Rules.isMessage(facts) || facts.role == "AXTextArea" && key.isPlain) && !Rules.isTerminal(app, facts)
            if !isText, !Rules.isSearch(facts), step.effect == nil { throw Stop(why: "return in \(short(seen.line)) may do something that cannot be undone. Say what it does with effect: none, send, buy or delete") }
            if isText, step.effect != Effect.none { sent = true; try hearOut() }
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
        let all = try trees()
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
