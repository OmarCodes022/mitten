import CoreGraphics
import Foundation

/// Dragging from one app into another. Both have to be seen, so when one lies over the other, they stand next to each other for that moment.
/// The other app has to show that something came. Without that, it is not called done.
extension Act {
    func drag(_ name: String, _ to: String, of other: String, _ step: Job.Step) throws {
        let mine = app!, theirs = try mac.program(other, opens: false)
        func provesGoal() throws {
            if step.goesElsewhere, let when = step.when, !(try until { try trees().first?.isTitled(when) ?? false }) { throw Stop(why: "\"\(short(when))\" is not the title of the open chat in \(theirs.name), so it is not proven where this goes") }
        }
        if strange.contains(theirs.id) { throw Stop(why: Self.stranger(theirs)) }
        guard theirs.id != mine.id else { try provesGoal(); return try drag(name, to, step) }
        been.insert(theirs.id)
        defer { mine.letGo(); theirs.letGo(); hands.used[theirs.id, default: 0] += 1 }
        /// The rules of the app in which something happens count for it. When it stops there, the answer shows that app.
        func there<T>(_ what: () throws -> T) throws -> T { app = theirs; let it = try what(); app = mine; return it }
        let outside = Job.Step(move: step.move, effect: step.effect, when: nil, inside: nil, over: nil, app: nil, extra: nil)

        let (h, tree) = try thing(name, step)
        try mayUse(h, tree)
        let goal = try there {
            if let no = lock() { throw Stop(why: no) }
            try passesTerminal(step.move)
            try provesGoal()
            let (goal, tree) = try hit("\"\(short(to))\"", to, outside) { try Find.thing(to, in: $0, inside: $1) ?? Find.field(to, in: $0, inside: $1) }  // a paper is a field
            try mayUse(goal, tree)
            try mayDrop(goal, to, step)
            return goal
        }
        let back = try sideBySide(mine, theirs, h, goal)
        defer { back() }
        try front()
        let from = try place(of: h.target)
        let (end, old) = try there {
            let end = try place(of: goal.target)
            _ = try mayClick(end, goal.target, outside, drops: true)
            try stillFree()
            let old = try trees()
            if old.contains(where: \.asksPermission) { throw Stop(why: Self.permission) }
            return (end, old)
        }
        // A list that has become narrower may use its lines again for other things.
        for t in [h.target, goal.target] { guard let now = try Seen.read(t.node), now.names == t.names, now.facts.text == t.facts.text else { throw Stop(why: "\(short(t.line)) changed just before it was dragged") } }
        try stillFree()
        guard app.at(from) != nil else { throw Stop(why: "another window came over it") }
        began = true
        app.drag(from, end, slowly: true)
        try there { try arrives(old) }
        landed = (theirs, old)
    }

    /// Something is written there now that was not there before. The model is told what, because a clock would count too.
    private func arrives(_ old: [Seen]) throws {
        let before = Set(old.flatMap(\.all).map(\.line))
        func new() throws -> [String] { try trees().flatMap(\.all).map(\.line).filter { !before.contains($0) } }
        // Looked at twice, because "Drop it here" goes again. In that time the app takes it, before the windows go back.
        guard try until(most: 3, { try !new().isEmpty }), case let new = try { mac.sleep(0.3); return try new() }(), !new.isEmpty else { throw Stop(why: "it was dragged, but nothing changed in \(app.name), so it probably did not arrive") }
        said.append("New in \(app.name) since then: \(new.prefix(3).map { short($0) }.joined(separator: ", ")).")
    }

    /// Gives back how to undo it. Nothing is moved when both can be seen already.
    private func sideBySide(_ mine: Program, _ theirs: Program, _ h: Find.Hit, _ goal: Find.Hit) throws -> () -> Void {
        let instead = ". Nothing was dragged. Use file with into for a file, or copy and paste"
        guard let left = h.target.ups.last?.node, let right = goal.target.ups.last?.node else { throw Stop(why: "the windows are gone") }
        for (p, w) in [(mine, left), (theirs, right)] where w.isFull() { throw Stop(why: "the window of \(p.name) is in full screen, and stays there" + instead) }
        // Just these two. An app may have others, and one of them would lie on top.
        theirs.bringToFront(); right.raise()
        _ = try until(most: 2) { theirs.isFront() }
        try front(); left.raise()
        func bothSeen() -> Bool { sight(of: h.target, in: mine) != nil && sight(of: goal.target, in: theirs) != nil }
        // A window that is told to be in front lies on top a moment later. So one look is not enough.
        if try until(most: 0.6, bothSeen), { mac.sleep(0.2); return bothSeen() }() { return {} }
        guard let a = left.frame(), let b = right.frame(), let room = mac.room(at: CGPoint(x: a.midX, y: a.midY)) else { throw Stop(why: "the windows do not say where they are" + instead) }
        let half = room.width / 2
        left.place(CGRect(x: room.minX, y: room.minY, width: half, height: room.height)); right.place(CGRect(x: room.minX + half, y: room.minY, width: half, height: room.height))
        let undo = { left.place(a); right.place(b) }
        do { guard try until(most: 2, bothSeen) else { throw Stop(why: "both cannot be seen at the same time, maybe because one is on another desktop" + instead) } } catch { undo(); throw error }  // also when it is called off
        return undo
    }
}
