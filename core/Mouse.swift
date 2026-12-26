import CoreGraphics
import Foundation

/// What needs a place on the screen: right clicks, scrolling and dragging. A place is only used after the app itself has said that the
/// thing lies there, so that nothing hits a window that has just come in between.
extension Act {
    func menus() throws -> [Seen] { try app.menus().compactMap { try Seen.read($0) } }

    func rightPress(_ name: String, _ step: Job.Step) throws {
        let (h, tree) = try thing(name, step)
        try mayUse(h, tree)
        h.target.node.reveal()
        try goOn()
        began = true
        // Asked for its menu, an app often only answers once the menu is closed again.
        if h.target.node.showMenu() != .no, try until(most: 1, { !self.app.menus().isEmpty }) { return }
        try front()
        app.rightClick(try place(of: h.target))
    }

    func scroll(_ way: Way, _ times: Int, _ step: Job.Step) throws {
        guard let tree = try trees().first else { throw Stop(why: "no window of it can be read") }
        guard let window = tree.facts.box else { throw Stop(why: "the app does not say where its window is") }
        var area = window
        if let inside = step.inside {
            guard let part = tree.all.first(where: { s in s.names.contains { match($0, inside) == 0 } })?.facts.box?.intersection(window), !part.isNull else { throw Stop(why: "a part called \"\(short(inside))\" is not there") }
            area = part
        } else if let largest = tree.all.filter({ ["AXScrollArea", "AXWebArea"].contains($0.facts.role) }).compactMap({ $0.facts.box?.intersection(window) }).filter({ !$0.isNull }).max(by: { $0.width * $0.height < $1.width * $1.height }) { area = largest }
        try front()
        let middle = CGPoint(x: area.midX, y: area.midY)
        guard app.at(middle) != nil else { throw Stop(why: "another window lies over it") }
        let before = places()
        for _ in 0..<times {
            try goOn()
            app.scroll(way, middle)
            mac.sleep(Self.pause)
        }
        guard try until(most: 1.5, { self.places() != before }) else { throw Stop(why: "nothing moved. It may be at the end already, or cannot be scrolled") }
    }
    private func places() -> [String] { ((try? trees()) ?? []).first.map { $0.all.compactMap { s in s.facts.box.map { "\(s.line) \(Int($0.minX)) \(Int($0.minY))" } } } ?? [] }

    func drag(_ name: String, _ to: String, _ step: Job.Step) throws {
        let (h, tree) = try thing(name, step), (goal, _) = try thing(to, step)
        try mayUse(h, tree)
        // Where it goes decides what happens: the trash deletes, a chat may send.
        if let no = Rules.objection(Rules.judge(goal.target.names, hints: goal.target.facts.hints, content: Facts.content.contains(goal.target.facts.role)), step.effect) { throw Stop(why: "\"\(short(to))\": \(no)") }
        try front()
        let from = try place(of: h.target), end = try place(of: goal.target)
        try goOn()
        began = true
        app.drag(from, end)
    }

    private func thing(_ name: String, _ step: Job.Step) throws -> (Find.Hit, Seen) {
        try hit("\"\(short(name))\"", step) { try Find.thing(name, in: $0, inside: step.inside) }
    }
    private func mayUse(_ h: Find.Hit, _ tree: Seen) throws {
        let dialog = h.target.dialog ?? (tree.facts.isDialog ? tree : nil)
        if Rules.answersPermission(h.target.names) || dialog?.asksPermission == true { throw Stop(why: Self.permission) }
    }
    /// The middle of it, when it can be seen and nothing lies over it.
    private func place(of seen: Seen) throws -> CGPoint {
        seen.node.reveal()
        var middle = CGPoint.zero
        let isThere = try until(most: 1) {
            guard let box = seen.node.frame() else { return false }
            middle = CGPoint(x: box.midX, y: box.midY)
            var at = self.app.at(middle)
            for _ in 0..<12 { guard let now = at else { return false }; if now.isSame(seen.node) || seen.all.contains(where: { $0.node.isSame(now) }) { return true }; at = now.parent() }
            return false
        }
        guard isThere else { throw Stop(why: "\"\(short(seen.names.first ?? seen.line))\" cannot be seen, or something lies over it. Scroll to it first") }
        return middle
    }
}
