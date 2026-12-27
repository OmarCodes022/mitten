import Foundation

/// What every kind of step has to pass, whatever it uses: a key, the mouse, a menu or a name.
extension Act {
    /// In an app for terminals a program may ask in plain text, and nearly everything could be the answer.
    func passesTerminal(_ move: Job.Move) throws {
        guard Rules.isTerminal(app) else { return }
        switch move { case .wait, .collect, .branch, .window, .type, .key, .icon: return; default: break }  // keys are checked where they go
        try readsTerminals(move)
    }
    func readsTerminals(_ move: Job.Move) throws {
        let fields = try trees().flatMap(\.all).map(\.facts).filter(\.isField)
        if fields.contains(where: { Rules.asksInTerminal($0.text) }) { throw Stop(why: Self.asked) }
        if case .press(_, nil, _) = move { return }
        if case .menu(let path) = move, !Rules.pastes(path) { return }
        if !fields.contains(where: { !$0.text.isEmpty }) { try onlyShell() }
    }
    static let asked = "a program in this terminal asks for a permission or a password. Only the user answers that"
    /// When what stands there cannot be read, macOS still tells which programs run in it. A shell that waits asks for no permission.
    func onlyShell() throws {
        if let name = app.inTerminal() { throw Stop(why: "what stands in this terminal cannot be read, and \"\(short(name))\" runs in it, which may be asking for a permission. Use a command instead") }
    }

    /// Whatever puts something in: a shortcut, a menu, or a button called so.
    func mayPaste(_ step: Job.Step) throws {
        var at = try app.focused()
        for _ in 0..<5 {
            guard let now = at, let facts = try now.read()?.facts else { return }
            if Rules.isSecret(facts), facts.isField || facts.isSecret { throw Stop(why: "nothing is put into a field for a secret. Only the user does that") }
            if facts.isField, Rules.isTerminal(app, facts) {
                try asksNothing(facts)
                if step.effect == nil { throw Stop(why: "what is put into a terminal may run at once. Say with effect what it does") }
            }
            at = now.parent()
        }
    }

    /// In an open menu, return and space choose something that no button tells.
    func hasMenu() throws -> Bool {
        if try !menus().isEmpty { return true }
        if let p = clickedAt, isMenu(app.at(CGPoint(x: p.x + 8, y: p.y + 8))) { return true }
        guard let now = try app.focused(), let (facts, kids) = try now.read() else { return false }
        if ["AXMenu", "AXMenuItem"].contains(facts.role) { return true }
        if try kids.contains(where: { try $0.read()?.facts.role == "AXMenu" }) { return true }
        return try facts.kind == .choice && menuOver(now) != nil
    }

    func isMenu(_ node: Node?) -> Bool { (try? node?.read())??.facts.role.hasPrefix("AXMenu") ?? false }
}
