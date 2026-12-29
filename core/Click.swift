import CoreGraphics
import Foundation

/// How the mouse is used. Without one of these, a thing is pressed without the mouse.
enum How: String, CaseIterable { case click, double, triple, right, hold, hover, cmd, shift, option }

/// Clicks with the mouse of the user, by a name or by a place. They follow the same rules as a press.
extension Act {
    func pressAt(_ place: CGPoint, _ how: How, _ times: Int, _ step: Job.Step) throws {
        try front()
        try click(place, nil, how, times, step)
    }
    func click(_ seen: Seen, _ how: How, _ times: Int, _ step: Job.Step) throws {
        try front()
        try click(try place(of: seen), seen, how, times, step)
    }
    private func click(_ place: CGPoint, _ known: Seen?, _ how: How, _ times: Int, _ step: Job.Step) throws {
        try settle(place, known, step)
        app.click(place, how, how == .hold ? Double(times) : 0)
        if how == .right { try opensMenu(place) }
    }
    /// Looking takes a moment, and a window may have come in between. Chrome first tells of the outer part at a place and then of the inner one.
    /// So whatever is there now is judged again, until it is what was judged.
    private func settle(_ place: CGPoint, _ known: Seen?, _ step: Job.Step) throws {
        for _ in 0..<3 {
            let under = try mayClick(place, known, step)
            try stillFree()
            if app.at(place)?.isSame(under) == true { began = true; return }
        }
        throw Stop(why: "something else came to this place just before the click")
    }

    /// The mouse hits whatever lies at a place, so exactly that is judged, not what somebody believes to be there. known: a thing that was found
    /// by its name and judged already, when the place belongs to it.
    func mayClick(_ place: CGPoint, _ known: Seen?, _ step: Job.Step, drops: Bool = false) throws -> Node {
        let at = "\(Int(place.x)),\(Int(place.y))"
        // A window that has just come to the front may lie below the other one for a moment.
        var found = app.at(place)
        if found == nil { _ = try until(most: 1) { found = self.app.at(place); return found != nil } }
        guard let under = found else { throw Stop(why: "at \(at) lies nothing of this app, or another window is over it") }
        let windows = try trees(), menus = try menus()
        var node: Node? = under, hit: (seen: Seen, tree: Seen)?
        for _ in 0..<12 where hit == nil {
            guard let now = node else { break }
            for tree in menus + windows { if let s = tree.all.first(where: { $0.node.isSame(now) }) { hit = (s, tree); break } }
            node = now.parent()
        }
        if windows.first?.isBlind == true { try asksNoPainted() }
        guard let (inner, tree) = hit else { throw Stop(why: "what lies at \(at) cannot be told") }
        if step.effect == .send, tree !== windows.first { throw Stop(why: "this is not the window in which it is proven where it goes") }
        let own = inner.node.isSame(under) ? inner : try Seen.read(under) ?? inner  // it may be new, and not in what was read
        if own !== inner, own.asksPermission || Rules.answersPermission(own.names) { throw Stop(why: Self.permission) }
        let around = own === inner ? [inner] + inner.ups.prefix(4) : [own, inner] + inner.ups.prefix(3)
        let target = around.first { $0.facts.isField || Facts.controls.contains($0.facts.role) } ?? (Self.frames.contains(own.facts.role) || own.names.isEmpty ? nil : own)
        if let target {
            if target.facts.isField {
                if Rules.isTerminal(app, target.facts) { try asksNothing(target.facts) }
                if drops, target.isSecret { throw Stop(why: "nothing is put into a field for a secret. Only the user does that") }
                return under
            }
            guard target.facts.enabled else { throw Stop(why: "\"\(short(target.line))\" is switched off") }
            try allow(target, tree, step, named: own === target ? [] : own.names, exact: true)
        }
        // Web pages have buttons that do not say so.
        for s in around.prefix(while: { !Self.frames.contains($0.facts.role) }) where s !== target && !s.names.isEmpty && s.node.canPress() { try allow(s, tree, step, exact: true) }
        if target != nil { return under }
        if tree.asksPermission { throw Stop(why: Self.permission) }
        if let known, ([inner] + inner.ups).contains(where: { $0.node.isSame(known.node) }) {
            return under
        } else if let no = Rules.objection(Rules.judge([]), step.effect) { throw Stop(why: "at \(at): \(no)") }
        return under
    }
    private static let frames: Set = ["AXWindow", "AXSheet", "AXScrollArea", "AXWebArea", "AXSplitGroup", "AXUnknown", "AXApplication", "AXLayoutArea"]

    /// Along the places, with the mouse held down. Where it begins and ends counts like a click there.
    func draw(_ line: [CGPoint], _ step: Job.Step) throws {
        let length = zip(line, line.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        guard length <= 6_000 else { throw Stop(why: "this line is too long. Draw it in parts of at most 6000 points") }
        if step.effect != Effect.none { throw Stop(why: "say with effect: none that this only draws or moves something") }
        try front()
        for p in line where app.at(p) == nil { throw Stop(why: "at \(Int(p.x)),\(Int(p.y)) lies nothing of this app, or another window is over it") }
        _ = try mayClick(line[line.count - 1], nil, step, drops: true)
        try settle(line[0], nil, step)
        app.draw(line)
    }
}
