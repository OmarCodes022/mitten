import CoreGraphics

/// Something at the right of the menu bar. macOS keeps its own ones, and shows those of other apps in a place that belongs to them.
struct Icon {
    let name: String, program: Program, place: CGPoint
    let node: Node?   // only the ones of macOS can be pressed without the mouse
    /// Else it is folded away, or the menu bar is hidden.
    var isInSight: Bool { program.at(place) != nil }
}

extension Act {
    /// Opens it, and what comes is what the next steps are about: a menu, a panel, or the notifications.
    func icon(_ name: String, _ step: Job.Step) throws {
        var one = try pick(name, mac.icons(everywhere: false))
        defer { mac.fold() }
        // The one that macOS shows while a program controls the Mac leads to who may do that.
        if Rules.answersPermission([one.name]) || Rules.opensAccess(one.program, [one.name]) { throw Stop(why: Self.permission) }
        if let no = Rules.locks(one.program) { throw Stop(why: no) }
        if behind, one.node == nil { throw Stop(why: "this icon needs the mouse, and behind says that the user has it") }
        if !one.isInSight {
            func isThere() throws -> Bool { one = try pick(name, mac.icons(everywhere: true)); return one.isInSight }
            var there = try isThere(), attempt = 0
            while !there, attempt < 2 || !behind, mac.unfold(one, attempt) { there = try until(most: 1.2, isThere); attempt += 1 }
            guard there else { throw Stop(why: "the icon \"\(short(one.name))\" is not in sight. An app in full screen may hide the menu bar") }
        }
        if let no = Rules.objection(Rules.judge([one.name], content: true), step.effect) { throw Stop(why: "\"\(short(one.name))\": \(no)") }
        let before = Set(mac.panels().map(\.id))
        func toggle() -> Bool {
            if let node = one.node { return node.press() == .yes }
            guard !behind, one.program.at(one.place) != nil else { return false }  // looked at again, since the mouse hits whatever lies there
            one.program.click(one.place, .click, 0)
            return true
        }
        // Closed again whatever happens, also when the menu bar has gone in the meantime.
        func close(_ id: Int) {
            guard mac.panels().contains(where: { $0.id == id }) else { return }
            var n = 0
            while one.node == nil, !one.isInSight, n < 3, mac.unfold(one, n) { mac.sleep(0.5); n += 1 }
            _ = toggle(); mac.fold()
        }
        // The user has its menu open already. A click would close it, and it is theirs to close.
        if one.node == nil, try one.program.windows().contains(where: { try $0.read()?.facts.role == "AXMenu" }) { (app, typedIn, searched) = (one.program, nil, nil); return }
        try goOn()
        began = true
        guard toggle() else { began = false; throw Stop(why: "the icon \"\(short(one.name))\" cannot be pressed") }
        var new: (id: Int, program: Program)?
        // Another app may show something at the same moment, like a tooltip.
        func belongs(_ p: Program) -> Bool { p.id == one.program.id || one.node != nil && Rules.isPanel(p) }
        func opens() throws -> Bool { try until(most: 1.5) { new = self.mac.panels().first { !before.contains($0.id) && belongs($0.program) }; return new != nil } }
        // It was open, and now it is closed: once more.
        if try !opens(), !before.isSubset(of: Set(mac.panels().map(\.id))), toggle() { _ = try opens() }
        app.letGo()
        (app, typedIn, searched) = (new?.program ?? one.program, nil, nil)
        if let new { shut = { close(new.id) } }
        guard new != nil else { said.append("\"\(short(one.name))\" was pressed, and nothing opened."); return }
        if let no = lock() { throw Stop(why: no) }
        _ = try until(most: 1) { try !self.trees().allSatisfy(\.isBlind) }  // it is filled a moment later
    }
    func pick(_ name: String, _ all: [Icon]) throws -> Icon {
        let fit = all.compactMap { i in match(i.name, name).map { (rank: $0, icon: i) } }, best = fit.map(\.rank).min(), hits = fit.filter { $0.rank == best }.map(\.icon)
        guard let first = hits.first(where: \.isInSight) ?? hits.first, Set(hits.map(\.name)).count == 1 else {
            throw Stop(why: hits.isEmpty ? "the menu bar has no icon \"\(short(name))\"" : "several icons fit \"\(short(name))\"", near: Set((hits.isEmpty ? all : hits).map { short($0.name) }).sorted())
        }
        return first
    }

    /// What an app offers for a thing besides pressing it, like "Close" for a notification. It is called as the app calls it.
    func act(_ name: String, on target: Seen, _ tree: Seen, _ step: Job.Step) throws {
        let all = target.node.extras(), fit = all.filter { match($0, name) == 0 }
        guard fit.count == 1 else { throw Stop(why: all.isEmpty ? "it offers nothing besides a press" : "it does not offer \"\(short(name))\"", near: all.map { short($0) }) }
        if Rules.setsMode(app, fit) { throw Stop(why: Rules.mode) }
        if Rules.answersPermission(fit) || Rules.refuses(fit) && tree.asksPermission { throw Stop(why: Self.permission) }
        if let no = Rules.objection(Rules.judge(fit), step.effect) { throw Stop(why: "\"\(short(fit[0]))\": \(no)") }
        try stillFree()
        began = true
        guard target.node.perform(fit[0]) else { throw Stop(why: "the app did not say whether it did that") }
    }
}
