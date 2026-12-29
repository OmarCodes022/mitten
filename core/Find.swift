import Foundation

/// Looks for one element by its name. Two that fit equally well are no answer.
enum Find {
    struct Hit {
        let target: Seen, named: Seen, exact: Bool
        var line: String { target.line + (target.ups.first { !$0.names.isEmpty }.map { ", in \($0.line)" } ?? "") }
    }

    static func field(_ name: String, in tree: Seen, inside: String?) throws -> Hit? {
        if let hit = try best(tree, name, inside, { $0.facts.isField ? $0 : nil }) { return hit }
        // Nothing is called so, but one field says it: an old search still stands in it.
        let holding = inside == nil ? tree.all.filter { $0.facts.isField && !$0.facts.isSecret && !$0.facts.text.isEmpty && match($0.facts.text, name) == 0 } : []
        return holding.count == 1 ? Hit(target: holding[0], named: holding[0], exact: false) : nil
    }
    static func pressable(_ name: String, in tree: Seen, inside: String?) throws -> Hit? {
        try best(tree, name, inside) { seen in
            guard !seen.facts.isField else { return nil }
            return ([seen] + seen.ups.prefix(4)).prefix { !Facts.dialogs.contains($0.facts.role) && $0.facts.role != "AXWindow" }.first { $0.node.canPress() }
        }
    }

    static func value(_ name: String, in tree: Seen, inside: String?) throws -> Hit? {
        try best(tree, name, inside) { s in ([s] + s.ups.prefix(2)).first { $0.facts.kind != nil } }
    }
    /// Anything that has the name, for a right click or to drag it.
    static func thing(_ name: String, in tree: Seen, inside: String?) throws -> Hit? {
        try best(tree, name, inside) { $0.facts.isField || $0.up == nil ? nil : $0 }.map { try only($0, name, tree, inside) } ?? label(name, in: tree, inside: inside)
    }
    /// A folder "box" in the list and "Box" at the side: one of them is not meant, and nobody can tell which.
    private static func only(_ hit: Hit, _ name: String, _ tree: Seen, _ inside: String?) throws -> Hit {
        guard let other = try label(name, in: tree, inside: inside) else { return hit }
        throw Stop(why: "2 fit \"\(short(name))\" equally well. Say in: the name of the part of the window", near: [hit.line, other.line])
    }
    /// Finder writes the names of files into fields without a name of their own. The whole text has to fit, and only in a list.
    static func label(_ name: String, in tree: Seen, inside: String?) throws -> Hit? {
        let lists = ["AXList", "AXOutline", "AXTable", "AXBrowser"]
        let hits = tree.all.filter { s in s.facts.role == "AXTextField" && s.facts.names.isEmpty && s.facts.text == name && !s.isSecret && !s.isWeb && s.ups.contains { lists.contains($0.facts.role) } && (inside.map { i in s.ups.contains { $0.names.contains { match($0, i) == 0 } } } ?? true) }
        guard hits.count <= 1 else { throw Stop(why: "\(hits.count) things in lists are called \"\(short(name))\"", near: hits.prefix(20).map { Hit(target: $0, named: $0, exact: true).line }) }
        return hits.first.map { Hit(target: $0, named: $0, exact: true) }
    }

    /// Chrome lists each of its tabs three times. The same thing at the same place is one thing.
    private static func isOne(_ a: Seen, _ b: Seen) -> Bool {
        a === b || a.node.isSame(b.node) || (a.line == b.line && a.node.frame().map { $0 == b.node.frame() } ?? false)
    }

    /// The answers call a place link "Liked Music...", so that is how it comes back.
    private static func printed(_ inside: String) -> (name: String, isCut: Bool)? {
        guard let start = inside.range(of: "^[a-z]+ \"", options: .regularExpression), inside.hasSuffix("\"") else { return nil }
        let name = String(inside[start.upperBound...].dropLast()), isCut = name.hasSuffix("...")
        return (isCut ? name.dropLast(3).split(separator: " ").dropLast().joined(separator: " ") : name, isCut)  // the last word may be cut too
    }

    private static func best(_ tree: Seen, _ name: String, _ inside: String?, _ target: (Seen) -> Seen?) throws -> Hit? {
        var all = tree.all, isSure = true
        if let inside {
            func called(_ fits: (String) -> Bool) -> [Seen] { all.filter { s in !s.kids.isEmpty && s.names.contains(where: fits) } }
            var places = called { match($0, inside) == 0 }
            if places.isEmpty, let printed = printed(inside) { places = called { match($0, printed.name) == 0 || printed.isCut && match($0, printed.name) == 1 } }
            // The outermost ones, so that a group and the heading in it count once.
            let outer = places.filter { p in !p.ups.contains { u in places.contains { $0 === u } } }
            isSure = outer.count <= 1  // of several with this name, the one that has it is meant
            all = outer.flatMap { $0.kids.flatMap(\.all) }
        }
        func rank(_ s: Seen) -> Int? {
            let names = s.names + (s.facts.isField ? [s.facts.placeholder ?? ""] : [])
            guard let fit = names.compactMap({ match($0, name) }).min() else { return nil }
            return fit * 2 + (Facts.controls.contains(s.facts.role) || s.facts.isField ? 0 : 1)
        }
        let ranked = all.compactMap { s in rank(s).map { (rank: $0, seen: s) } }.sorted { $0.rank < $1.rank }
        var hits: [Hit] = [], level: Int?
        for (rank, seen) in ranked {
            if let level, rank > level { break }
            guard let t = target(seen) else { continue }
            level = rank
            if !hits.contains(where: { isOne($0.target, t) }) { hits.append(Hit(target: t, named: seen, exact: rank < 2 && isSure)) }
        }
        // A link around a button of the same name: the inner one is meant.
        hits = hits.filter { h in !hits.contains { $0.target.ups.contains { $0 === h.target } } }
        guard hits.count <= 1 else {
            throw Stop(why: "\(hits.count) fit \"\(short(name))\" equally well. Say more of the name, or in: the name of the part of the window", near: hits.prefix(20).map(\.line), hits: Array(hits.prefix(20)))
        }
        return hits.first
    }
}
