import Foundation

/// Color fields. They open a popup or a panel, and there the numbers are typed. The field itself says the color afterwards.
extension Act {
    /// "#ff8800" as three numbers from 0 to 255.
    static func color(_ text: String) -> [Int]? {
        let hex = text.trimmingCharacters(in: .whitespaces).drop { $0 == "#" }
        guard hex.count == 6, let n = Int(hex, radix: 16) else { return nil }
        return [n >> 16 & 255, n >> 8 & 255, n & 255]
    }
    /// "rgb 0.2 0.4 0.6 1", as fields for a color say it.
    private static func told(_ value: String?) -> [Int]? {
        let parts = (value ?? "").split(separator: " ").compactMap { Double($0) }
        return parts.count >= 3 ? parts.prefix(3).map { Int((min(1, max(0, $0.isFinite ? $0 : 0)) * 255).rounded()) } : nil
    }

    func paint(_ node: Node, _ facts: Facts, _ goal: String) throws {
        guard let want = Self.color(goal) else { throw Stop(why: "a color is written #ff8800") }
        func stands() throws -> Bool { Self.told(try node.read()?.facts.value).map { zip($0, want).allSatisfy { abs($0 - $1) <= 2 } } ?? false }
        if try stands() { return }
        try front()
        let before = try app.windows()
        try push(node, facts)
        var fields: [Seen] = [], panel: Node?
        guard try until(most: 2.5, {
            fields = try Seen.read(node)?.all.filter { $0.facts.isField } ?? []
            // The panel of macOS, and no other palette: it is known by the inner name of its slider.
            if fields.isEmpty { panel = try self.app.windows().first { w in try w.read()?.facts.subrole == "AXFloatingWindow" && Seen.read(w)?.all.contains { $0.facts.hints.contains("opacity") } == true || self.isNewPanel(w, before) } }
            return !fields.isEmpty || panel != nil
        }) else { throw Stop(why: "it opened nothing in which a color can be typed") }
        if let panel { _ = try code(in: panel); try useSRGB(panel); fields = [try code(in: panel)] }
        let texts = fields.count >= 3 ? want.map(String.init) : [want.map { String(format: "%02x", $0) }.joined()]
        for (field, text) in zip(fields, texts) {
            try goOn()
            // The panel of macOS only takes keys after a click in one of its fields.
            if panel != nil, let box = field.node.frame(), try until(most: 1.5, { self.app.at(CGPoint(x: box.midX, y: box.midY))?.isSame(field.node) == true }) { app.click(CGPoint(x: box.midX, y: box.midY), .click, 0); mac.sleep(0.15) } else { try focus(field.node) }
            guard try until(most: 1, { try self.app.isFront() && self.hasFocus(field.node) }) else { throw Stop(why: "the focus went away while the color was typed") }
            app.key(Chord("a", [.cmd])); mac.sleep(0.05)
            for letter in text { app.key(Chord(String(letter))); mac.sleep(0.02) }
            guard try until(most: 1, { try field.node.read()?.facts.value?.lowercased().hasSuffix(text) ?? false }) else { throw Stop(why: "the numbers do not go in") }
            app.key(Chord(panel == nil ? "tab" : "return")); mac.sleep(0.05)
        }
        guard try until(most: 1.5, stands) else { app.key(Chord("escape")); throw Stop(why: "the color does not go in") }
        if let panel { _ = panel.close() } else { app.key(Chord("return")) }  // escape would bring the old color back
        mac.sleep(0.15)
        guard try stands() else { throw Stop(why: "the color does not go in") }
    }

    /// Some apps leave out the slider for the opacity. Then it has to have come just now, with its row of buttons.
    private func isNewPanel(_ w: Node, _ before: [Node]) throws -> Bool {
        try !before.contains { $0.isSame(w) } && w.read()?.facts.subrole == "AXFloatingWindow" && Seen.read(w)?.all.filter { $0.facts.role == "AXButton" && $0.up?.facts.role == "AXToolbar" }.count ?? 0 >= 4
    }
    /// The panel of macOS has its field for the code under the second button, and there only for red, green and blue.
    private func code(in panel: Node) throws -> Seen {
        func parts() throws -> [Seen] { try Seen.read(panel)?.all ?? [] }
        func field() throws -> Seen? { try parts().first { s in s.facts.isField && !s.facts.text.contains("%") && s.facts.text.range(of: "^#?[0-9A-Fa-f]{6}$", options: .regularExpression) != nil } }
        if let found = try field() { return found }
        let tabs = try parts().filter { $0.facts.role == "AXButton" && $0.up?.facts.role == "AXToolbar" }
        guard tabs.count > 1, tabs[1].node.press() == .yes else { throw Stop(why: "the panel for colors looks different than expected") }
        if try until(most: 0.8, { try field() != nil }), let found = try field() { return found }
        guard let kinds = try parts().first(where: { $0.facts.role == "AXPopUpButton" }), kinds.node.press() != .no else { throw Stop(why: "the panel for colors looks different than expected") }
        var second: Seen?
        guard try until(most: 1.5, { second = try Seen.read(kinds.node)?.all.filter { $0.facts.role == "AXMenuItem" }.dropFirst().first; return second != nil }), second?.node.press() != .no,
              try until(most: 1.5, { try field() != nil }), let found = try field() else { throw Stop(why: "the panel for colors has no field for its code") }
        return found
    }

    /// The same numbers are another color in another profile. A code like #ff8800 is meant in sRGB, which is called so in every language.
    private func useSRGB(_ panel: Node) throws {
        guard let menu = try Seen.read(panel)?.all.first(where: { $0.facts.role == "AXMenuButton" }), menu.node.press() != .no else { return }
        var item: Seen?
        _ = try until(most: 1) { item = try Seen.read(menu.node)?.all.first { s in s.facts.role == "AXMenuItem" && s.facts.names.contains { $0.contains("sRGB") } }; return item != nil }
        if let item { _ = item.node.press() } else { app.key(Chord("escape")) }
        mac.sleep(0.2)
    }
}
