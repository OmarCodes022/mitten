import Foundation

/// Looks for one element by its name. Two that fit equally well are no answer.
enum Find {
    struct Hit { let target: Seen, named: Seen, exact: Bool }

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
        try best(tree, name, inside) { $0.facts.isField || $0.up == nil ? nil : $0 }
    }

    /// Chrome lists each of its tabs three times. The same thing at the same place is one thing.
    private static func isOne(_ a: Seen, _ b: Seen) -> Bool {
        a === b || a.node.isSame(b.node) || (a.line == b.line && a.node.frame().map { $0 == b.node.frame() } ?? false)
    }

    private static func best(_ tree: Seen, _ name: String, _ inside: String?, _ target: (Seen) -> Seen?) throws -> Hit? {
        var all = tree.all
        if let inside {
            let places = all.filter { s in !s.kids.isEmpty && s.names.contains { match($0, inside) == 0 } }
            // The outermost ones, so that a group and the heading in it count once.
            let outer = places.filter { p in !p.ups.contains { u in places.contains { $0 === u } } }
            guard outer.count <= 1 else { throw Stop(why: "there are \(outer.count) places called \"\(short(inside))\"", near: outer.map(\.line)) }
            all = outer.first.map { $0.kids.flatMap(\.all) } ?? []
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
            if !hits.contains(where: { isOne($0.target, t) }) { hits.append(Hit(target: t, named: seen, exact: rank < 2)) }
        }
        // A link around a button of the same name: the inner one is meant.
        hits = hits.filter { h in !hits.contains { $0.target.ups.contains { $0 === h.target } } }
        guard hits.count <= 1 else {
            throw Stop(why: "\(hits.count) fit \"\(short(name))\" equally well. Say more of the name, or in: the name of the part of the window", near: hits.prefix(8).map { h in h.target.line + (h.target.ups.first { !$0.names.isEmpty }.map { ", in \($0.line)" } ?? "") })
        }
        return hits.first
    }
}
