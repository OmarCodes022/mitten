import Foundation

/// One of several that fit. It gets a number in the answer, and the next call can name it by that, like "#2".
struct Fit {
    let hit: Find.Hit, part: [String]
    /// nil: nothing around it tells which one it is, so a number could mean another one a moment later. Or it may send, buy or delete, and that takes its name.
    init?(_ hit: Find.Hit) {
        (self.hit, part) = (hit, Self.part(hit.target))
        let names = hit.target.names + hit.named.names + (hit.target.facts.isField ? [hit.target.facts.text] : [])  // in Finder, the name is the text of a field
        if part.count < 2 || Act.verdict(hit.target, names) != .fine || Rules.answersPermission(names) { return nil }
    }
    /// Everything in the small part of the window in which it stands, with numbers, and the names of what is above that.
    private static func part(_ s: Seen) -> [String] {
        let ups = s.ups.prefix(12).prefix { !["AXWebArea", "AXWindow", "AXScrollArea", "AXSheet"].contains($0.facts.role) }
        return (ups.last { $0.all.count < 30 } ?? s).all.map(\.line) + ups.filter { !$0.names.isEmpty }.map(\.line)
    }
    /// The very same thing, with the same words, and the same around it. Lists use their parts again for other things.
    func now(in tree: Seen) -> Find.Hit? {
        let old = hit.target
        return tree.all.first { $0.node.isSame(old.node) && $0.facts.names == old.facts.names && $0.facts.text == old.facts.text && Self.part($0) == part }.map { Find.Hit(target: $0, named: hit.named, exact: false) }  // so never for sending, buying or deleting
    }
    static func isNumber(_ name: String) -> Bool { name.range(of: "^#[0-9]+$", options: .regularExpression) != nil }
    /// "Fix login #2" says it, and neither "2" nor "#23" does.
    static func says(_ name: String, _ number: String) -> Bool { name.range(of: number + "\\b", options: .regularExpression) != nil }
    static func says(_ s: Seen, _ number: String) -> Bool { (s.names + [s.facts.text]).contains { says($0, number) } }
}

extension Act {
    /// What fits, for the answer. With numbers, if each can be told again and nothing in the window says one of them already.
    func listed(_ stop: Stop) -> String {
        let new = stop.hits.compactMap(Fit.init), all = ((try? trees() + menus()) ?? []).flatMap(\.all)
        // Another caller may still have an answer with numbers that nobody has used, so these go on from there.
        let first = mac.now - memory.given.at < 60 ? memory.given.last + 1 : 1
        guard !new.isEmpty, new.count == stop.near.count, !all.isEmpty, !new.indices.contains(where: { n in all.contains { Fit.says($0, "#\(n + first)") } }) else { return "These fit:\n" + stop.near.joined(separator: "\n") }
        memory.fits = (app.id, first, new)
        memory.given = (first + new.count - 1, mac.now)
        return "These fit. In the very next call, the number is enough as the name, like {\"press\": \"#\(first + 1)\"}:\n" + stop.near.enumerated().map { "#\($0 + first) \($1)" }.joined(separator: "\n")
    }
    /// What the call right before has called so.
    func fit(_ name: String) -> Fit? {
        guard Fit.isNumber(name), fits.app == app.id, let n = Int(name.dropFirst()).map({ $0 - fits.first }), fits.all.indices.contains(n) else { return nil }
        if memory.given.last == fits.first + fits.all.count - 1 { memory.given.last = 0 }
        return fits.all[n]
    }
    func numbered(_ fit: Fit, _ name: String, _ tree: Seen) throws -> Find.Hit? {
        let all = try menus() + [tree]
        if all.contains(where: { $0.all.contains { Fit.says($0, name) } }) { throw Stop(why: "\"\(name)\" is now also in the name of something in the window") }
        return all.lazy.compactMap { fit.now(in: $0) }.first
    }
    /// Not in the part that was named. The answer says where it is, so that nobody has to look.
    func elsewhere(_ what: String, _ inside: String, _ look: (Seen, String?) throws -> Find.Hit?) throws {
        var all: [Find.Hit] = []
        for tree in try trees() { do { if let h = try look(tree, nil) { all.append(h) } } catch let stop as Stop { all += stop.hits } }
        if !all.isEmpty { throw Stop(why: "\(what) is not in \"\(short(inside))\"", near: all.prefix(20).map(\.line), hits: Array(all.prefix(20))) }
    }
}
