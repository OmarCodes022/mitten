import CoreGraphics
import Foundation

/// What needs a place on the screen: right clicks, scrolling and dragging. A place is only used after the app itself has said that the
/// thing lies there, so that nothing hits a window that has just come in between.
extension Act {
    static let half = 300.0  // about half a page
    func menus() throws -> [Seen] { try app.menus().compactMap { try Seen.read($0) } }

    func rightPress(_ name: String, _ step: Job.Step) throws {
        let (h, tree) = try thing(name, step)
        try mayUse(h, tree)
        h.target.node.reveal()
        try stillFree()
        began = true
        // Asked for its menu, an app often only answers once the menu is closed again.
        if h.target.node.showMenu() != .no, try until(most: 1, { !self.app.menus().isEmpty }) { return }
        try front()
        let place = try place(of: h.target)
        app.rightClick(place)
        try opensMenu(place)
    }

    /// A page only shows it a moment later, and the next step has to know that it is there.
    func opensMenu(_ place: CGPoint) throws {
        clickedAt = place
        _ = try until(most: 0.8) { !self.app.menus().isEmpty || self.isMenu(self.app.at(CGPoint(x: place.x + 8, y: place.y + 8))) }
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
            app.scroll(way, middle, Self.half)
            mac.sleep(Self.pause)
        }
        guard try until(most: 1.5, { self.places() != before }) else { throw Stop(why: "nothing moved. It may be at the end already, or cannot be scrolled") }
    }
    private func places() -> [String] { ((try? trees()) ?? []).first.map { $0.all.compactMap { s in s.facts.box.map { "\(s.line) \(Int($0.minX)) \(Int($0.minY))" } } } ?? [] }

    func drag(_ name: String, _ to: String, _ step: Job.Step) throws {
        let (h, tree) = try thing(name, step), (goal, _) = try thing(to, step)
        try mayUse(h, tree)
        try mayDrop(goal, to, step)
        try front()
        let from = try place(of: h.target), end = try place(of: goal.target)
        _ = try mayClick(end, goal.target, step, drops: true)
        guard hypot(end.x - from.x, end.y - from.y) > 10 else { throw Stop(why: "both are at the same place") }
        try goOn()
        guard app.at(from) != nil else { throw Stop(why: "another window came over it") }
        began = true
        app.drag(from, end, slowly: false)
    }

    /// Where it goes decides what happens: the trash deletes. In Finder, the text of a field is the name.
    func mayDrop(_ goal: Find.Hit, _ to: String, _ step: Job.Step) throws {
        if let no = Rules.objection(Rules.judge(goal.target.facts.isField && goal.target.facts.text == to ? [to] : goal.target.names, hints: goal.target.facts.hints, content: Facts.content.contains(goal.target.facts.role)), step.effect) { throw Stop(why: "\"\(short(to))\": \(no)") }
        try sends(goal.target.names)
    }

    func thing(_ name: String, _ step: Job.Step) throws -> (Find.Hit, Seen) {
        try hit("\"\(short(name))\"", name, step) { try Find.thing(name, in: $0, inside: $1) }
    }
    func mayUse(_ h: Find.Hit, _ tree: Seen) throws {
        let dialog = h.target.dialog ?? (tree.facts.isDialog ? tree : nil)
        if Rules.answersPermission(h.target.names) || dialog?.asksPermission == true || tree.asksPermission { throw Stop(why: Self.permission) }
    }
    /// The middle of it, when the app says that just this lies there.
    func sight(of seen: Seen, in app: Program) -> CGPoint? {
        guard let box = seen.node.frame() else { return nil }
        let middle = CGPoint(x: box.midX, y: box.midY)
        var at = app.at(middle)
        for _ in 0..<12 { guard let now = at else { return nil }; if now.isSame(seen.node) || seen.all.contains(where: { $0.node.isSame(now) }) { return middle }; at = now.parent() }
        return nil
    }
    /// The same, scrolled into sight and with a moment to come.
    func place(of seen: Seen) throws -> CGPoint {
        seen.node.reveal()
        var middle: CGPoint?
        _ = try until(most: 1) { middle = self.sight(of: seen, in: self.app); return middle != nil }
        guard let middle else { throw Stop(why: "\"\(short(seen.names.first ?? seen.line))\" cannot be seen, or something lies over it. Scroll to it first") }
        return middle
    }
}
