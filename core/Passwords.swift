import CoreGraphics

/// Passwords come from the password app of the user, through AutoFill of macOS. The user picks the login and confirms it with a finger. This only opens
/// that window, and sees whether something stands in the field afterwards, never what.
extension Act {
    static let filler = "com.apple.autofillpanelservice", hint = "_handleInsertFromPasswordsCommand:"

    func fill(_ field: Seen, _ most: Double) throws {
        let node = field.node, name = short(field.line)
        guard field.facts.enabled else { throw Stop(why: "\(name) is switched off") }
        guard node.letters() == 0 else { throw Stop(why: "something stands in \(name) already") }
        try front(); try focus(node)
        guard let box = node.frame(), let under = app.at(CGPoint(x: box.midX, y: box.midY)), under.isSame(node) || (under.parent()?.isSame(node) ?? false) else { throw Stop(why: "\(name) is not in sight") }
        try goOn()
        app.rightClick(CGPoint(x: box.midX, y: box.midY))
        clickedAt = CGPoint(x: box.midX, y: box.midY)
        var item: Seen?
        // Called by its inner name, which is the same in every language.
        guard try until(most: 2, { item = try (self.menus() + self.menuNear()).flatMap(\.all).first { $0.facts.hints.contains(Self.hint) }; return item != nil }), let item, item.facts.enabled else {
            app.key(Chord("escape"))
            throw Stop(why: "macOS offers no password for \(name). Only the user types it")
        }
        try push(item.node, item.facts)
        func isOpen() -> Bool { mac.panels().contains { $0.program.id.lowercased() == Self.filler } }
        guard try until(most: 4, { isOpen() || node.letters() > 0 }) else { throw Stop(why: "the window of the password app did not open") }
        let last = mac.now + most
        while node.letters() == 0 {
            try goOn()
            if !isOpen(), try !until(most: 1.5, { node.letters() > 0 || isOpen() }) { throw Stop(why: "the user has closed the password window, and nothing was filled in") }
            guard mac.now < last else { throw Stop(why: "nobody has confirmed the password within \(Int(most)) seconds. Its window is still open") }
            mac.sleep(0.25)
        }
        said.append("The user has filled in \(name).")
    }
    /// A web page keeps its menu apart, but it lies where the mouse was.
    private func menuNear() throws -> [Seen] {
        guard let p = clickedAt else { return [] }
        var at = app.at(CGPoint(x: p.x + 12, y: p.y + 12))
        for _ in 0..<6 { guard let now = at else { return [] }; if try now.read()?.facts.role == "AXMenu" { return try Seen.read(now).map { [$0] } ?? [] }; at = now.parent() }
        return []
    }
}
