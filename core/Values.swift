import CoreGraphics
import Foundation

extension Facts {
    enum Kind { case onOff, amount, choice, date, color }
    /// What can be brought to a value, and how. The switch of macOS says that it is a button.
    var kind: Kind? {
        if ["AXCheckBox", "AXSwitch", "AXToggle", "AXRadioButton"].contains(role) || ["AXSwitch", "AXToggle"].contains(subrole) { return .onOff }
        if ["AXSlider", "AXIncrementor"].contains(role) { return .amount }
        if ["AXDateTimeArea", "AXDateField", "AXTimeField"].contains(role) { return .date }
        if role == "AXColorWell" { return .color }
        return ["AXPopUpButton", "AXMenuButton"].contains(role) ? .choice : nil
    }
}

/// Sliders, switches and lists to choose from: brought to a value, and read again as the proof.
extension Act {
    private static let on: Set = ["on", "1", "true", "yes"], off: Set = ["off", "0", "false", "no"]

    func set(_ name: String, _ goal: String, _ step: Job.Step) throws {
        let (h, tree) = try hit("a slider, switch or list \"\(short(name))\"", name, step) { try Find.value(name, in: $0, inside: $1) }
        guard h.target.facts.kind != nil else { throw Stop(why: "\"\(short(name))\" is no slider, switch or list, but \(short(h.target.line))") }
        try allow(h.target, tree, step, exact: h.exact)
        let node = h.target.node, facts = h.target.facts
        switch facts.kind {
        case .onOff: try turn(node, facts, goal)
        case .amount: try move(node, goal)
        case .date: try put(node, goal)
        case .color: try paint(node, facts, goal)
        default: try choose(node, facts, goal, step)
        }
    }

    private func turn(_ node: Node, _ facts: Facts, _ goal: String) throws {
        let word = goal.lowercased()
        guard Self.on.contains(word) || Self.off.contains(word) else { throw Stop(why: "a switch is set to \"on\" or \"off\"") }
        let want = Self.on.contains(word) ? "1" : "0"
        guard let now = facts.value, ["0", "1"].contains(now) else { throw Stop(why: "it does not say whether it is on or off, so use press") }
        if now == want { return }
        if facts.role == "AXRadioButton", want == "0" { throw Stop(why: "this one goes off when another one is chosen") }
        try push(node, facts)
        guard try until(most: 2, { try node.read()?.facts.value == want }) else { throw Stop(why: "it was pressed, but is not \(word)") }
    }

    private func move(_ node: Node, _ goal: String) throws {
        let isPart = goal.hasSuffix("%"), ends = node.ends()
        guard var want = Double(goal.replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)), abs(want) < 1e9 else { throw Stop(why: "this one takes a number, like 40 or 40%") }
        if isPart {
            guard let ends else { throw Stop(why: "it does not say where it ends, so use a number without %") }
            want = ends.lowerBound + (ends.upperBound - ends.lowerBound) * want / 100
        }
        if let ends, !ends.contains(want) { throw Stop(why: "it goes from \(Self.plain(ends.lowerBound)) to \(Self.plain(ends.upperBound))") }
        func value() throws -> Double? { try node.read()?.facts.value.flatMap(Double.init) }
        let near = max(0.001, (ends.map { $0.upperBound - $0.lowerBound } ?? 0) * 0.006)
        guard var now = try value() else { throw Stop(why: "it does not say where it stands") }
        try goOn()
        if abs(now - want) <= near { return }
        began = true
        if node.put(want), try until(most: 0.5, { try value().map { abs($0 - want) <= near } ?? false }) { return }
        // Many only take one step after the other.
        now = try value() ?? now
        for _ in 0..<300 {
            try goOn()
            let left = abs(now - want)
            if left <= near { return }
            guard node.nudge(up: want > now), try until(most: 0.6, { try value() != now }), let new = try value() else { break }
            let isCloser = abs(new - want) < left
            now = new
            if !isCloser { break }  // its steps are larger than what is left
        }
        // The arrow keys go in finer steps, as on many web pages.
        try front(); try focus(node)
        for _ in 0..<100 {
            let left = abs(now - want)
            if left <= near { return }
            guard app.isFront(), try hasFocus(node) else { break }
            app.key(Chord(want > now ? "right" : "left"))
            guard try until(most: 0.6, { try value() != now }), let new = try value(), abs(new - want) < left else { break }
            now = new
        }
        throw Stop(why: "it stands at \(Self.plain(try value() ?? now)) and does not go to exactly \(Self.plain(want))")
    }
    /// "2027-03-14", "18:30", or both. What is not said stays as it is.
    private func put(_ node: Node, _ goal: String) throws {
        guard let now = node.date() else { return try fill(node, goal) }
        var new = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: now), fits = false
        for part in goal.split(separator: " ") {
            let day = part.split(separator: "-").compactMap { Int($0) }, time = part.split(separator: ":").compactMap { Int($0) }
            if day.count == 3, part.contains("-") { (new.year, new.month, new.day) = (day[0], day[1], day[2]); fits = true } else if time.count == 2, part.contains(":") { (new.hour, new.minute) = (time[0], time[1]); fits = true } else { fits = false; break }
        }
        guard fits, new.isValidDate(in: .current), let want = Calendar.current.date(from: new) else { throw Stop(why: "a date is written 2027-03-14, a time 18:30, or both with a space between") }
        try stillFree()
        began = true
        guard node.put(want), try until(most: 1.5, { node.date().map { abs($0.timeIntervalSince(want)) < 60 } ?? false }) else { throw Stop(why: "the date does not go in") }
    }
    /// On a web page each part of a date is a small field of its own: day, month, year, hour, minute, in the order of the country.
    private func fill(_ node: Node, _ goal: String) throws {
        guard let seen = try Seen.read(node) else { throw Stop(why: "it is gone") }
        let parts = seen.all.filter { $0.facts.role == "AXIncrementor" }.compactMap { p in p.node.ends().map { (node: p.node, most: Int(min(1e9, $0.upperBound)), least: Int(max(-1e9, $0.lowerBound))) } }
        guard !parts.isEmpty else { throw Stop(why: "it does not say which date stands in it") }
        var day: [Int] = [], time: [Int] = []
        for part in goal.replacingOccurrences(of: "T", with: " ").split(separator: " ") {
            let d = part.split(separator: "-").compactMap { Int($0) }, t = part.split(separator: ":").compactMap { Int($0) }
            if part.contains("-"), (2...3).contains(d.count), d[0] > 999, (1...12).contains(d[1]), d.count == 2 || (1...31).contains(d[2]) { day = d } else if part.contains(":"), t.count == 2, (0...23).contains(t[0]), (0...59).contains(t[1]) { time = t } else { day = []; time = []; break }
        }
        if day.count == 3, !DateComponents(calendar: Calendar(identifier: .gregorian), year: day[0], month: day[1], day: day[2]).isValidDate { throw Stop(why: "there is no such day") }
        guard !day.isEmpty || !time.isEmpty else { throw Stop(why: "a date is written 2027-03-14, a time 18:30, or both with a space between") }
        var left: [(node: Node, digits: String)] = [], hasYear = false, hasMinute = false, hasMonth = false
        let isTime = seen.facts.role == "AXTimeField"
        for p in parts {
            switch (p.least, p.most) {
            case (_, 1_000...): hasYear = true; if !day.isEmpty { left.append((p.node, String(format: "%04d", day[0]))) }
            case (1, 28...31): if day.count == 3 { left.append((p.node, String(format: "%02d", day[2]))) } else if !day.isEmpty { throw Stop(why: "it wants a day too") }
            case (1, 12) where !hasMonth && !isTime: hasMonth = true; if day.count > 1 { left.append((p.node, String(format: "%02d", day[1]))) }
            case (0, 23): if !time.isEmpty { left.append((p.node, String(format: "%02d", time[0]))) }
            case (0, 59) where !hasMinute: hasMinute = true; if !time.isEmpty { left.append((p.node, String(format: "%02d", time[1]))) }
            case (0, 59): break  // seconds
            default: if !time.isEmpty { throw Stop(why: "this field counts the hours only to 12. Set its parts one by one, by their names") }
            }
        }
        guard hasYear || day.isEmpty, hasMinute || time.isEmpty, !left.isEmpty else { throw Stop(why: "it takes \(hasYear ? "a date" : "a time")\(hasYear && hasMinute ? " and a time" : "")") }
        func stands(_ p: (node: Node, digits: String)) throws -> Bool { try p.node.read()?.facts.value.flatMap(Double.init) == Double(p.digits) }
        try front()
        for p in left {
            for attempt in 0..<2 where try attempt == 0 || !stands(p) {
                try goOn(); try focus(p.node)
                guard app.isFront(), try hasFocus(p.node) else { throw Stop(why: "the focus went away while the date was typed") }
                began = true
                for digit in p.digits { app.key(Chord(String(digit))); mac.sleep(0.02) }  // text that comes in one piece is ignored here
                _ = try until(most: 0.6) { try stands(p) }
            }
        }
        guard try until(most: 1, { try left.allSatisfy(stands) }) else { throw Stop(why: "the date does not go in") }
    }
    private static func plain(_ n: Double) -> String { n == n.rounded() && abs(n) < 1e12 ? String(Int(n)) : String(format: "%.2f", n) }

    /// A web page does not tell of its open list. But it lies over its button.
    func menuOver(_ node: Node) throws -> Seen? {
        guard let box = node.frame() else { return nil }
        var at = app.at(CGPoint(x: box.midX, y: box.midY))
        for _ in 0..<3 { guard let now = at else { return nil }; if try now.read()?.facts.role == "AXMenu" { return try Seen.read(now) }; at = now.parent() }
        return nil
    }

    private func choose(_ node: Node, _ facts: Facts, _ goal: String, _ step: Job.Step, again: Bool = false) throws {
        if let now = facts.value, match(now, goal) == 0 { return }
        try stillFree()
        began = true
        if node.press() == .no { began = false; throw Stop(why: "the app does not let it be opened this way") }  // many only answer once the list is closed again
        var list: [Seen] = []
        let isOpen = try until(most: 2) {
            // Chrome has it twice: once in its page, where the items have no names, and once really open. While it opens, an app may not answer.
            if let open = try? self.menuOver(node) { list = [open] } else {
                list = (try? (node.read()?.children ?? []).compactMap { try Seen.read($0) }.filter { $0.facts.role == "AXMenu" } + self.menus()) ?? []
            }
            return list.contains { $0.all.contains { $0.facts.role == "AXMenuItem" && $0.names.contains { match($0, goal) == 0 } } }  // while it opens, some are missing
        }
        guard isOpen || list.contains(where: { $0.all.contains { $0.facts.role == "AXMenuItem" } }) else { throw Stop(why: "its list does not open. Press it, look, and press what is in it") }
        let items = list.flatMap(\.all).filter { $0.facts.role == "AXMenuItem" && !$0.names.isEmpty }
        // Now and then a list opens without telling what is in it. Opened once more, it does.
        if items.isEmpty, !again {
            app.key(Chord("escape")); mac.sleep(0.4)
            return try choose(node, facts, goal, step, again: true)
        }
        let same = items.filter { $0.names.contains { match($0, goal) == 0 } }, fit = same.isEmpty ? items.filter { $0.names.contains { match($0, goal) != nil } } : same
        func close(_ why: String, _ near: [String] = []) -> Stop { app.key(Chord("escape")); return Stop(why: why, near: near) }
        guard fit.count == 1, let one = fit.first else { throw close(fit.isEmpty ? "\"\(short(goal))\" is not in its list" : "\(fit.count) in its list fit \"\(short(goal))\"", (fit.isEmpty ? items : fit).prefix(40).map { short($0.names[0]) }) }
        if !one.facts.enabled { throw close("\"\(short(goal))\" is switched off") }
        if Rules.setsMode(app, one.names) || items.contains(where: { Rules.setsMode(app, $0.names) }) { throw close(Rules.mode) }
        if let no = Rules.objection(Rules.judge(one.names, hints: one.facts.hints), step.effect) { throw close("\"\(short(one.names[0]))\": \(no)") }
        if Rules.answersPermission(one.names) { throw close(Self.permission) }
        if one.node.press() == .no { throw close("the app does not let \"\(short(goal))\" be chosen this way") }
        guard try facts.value == nil || until(most: 2, { ((try? node.read())??.facts.value).map { match($0, one.names[0]) == 0 } ?? false }) else { throw Stop(why: "it was chosen, but does not stand there") }
    }
}
