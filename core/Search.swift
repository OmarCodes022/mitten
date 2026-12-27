import Foundation

/// The page from which a search was sent off. Its words stand in the suggestions already, while the old page is still there with its own buttons.
/// So until something is used, everything is about the page that comes.
struct Left {
    let trees: [Seen], address: String?
    init(_ trees: [Seen]) { self.trees = trees; address = Self.address(trees) }
    static func address(_ trees: [Seen]) -> String? { trees.lazy.flatMap(\.all).first { $0.facts.role == "AXWebArea" }?.node.address() }
}

extension Act {
    static let forPage = 8.0, still = 2.0, slow = 6.0  // slow: a page that has not even changed its address
    private func isSameAddress(_ left: Left, _ now: [Seen]) -> Bool { left.address != nil && Left.address(now) == left.address }

    /// Whether the text is on the new page: at a place that was not there before, or at an old one once nothing changes any more.
    func arrived(_ when: String, _ left: Left, _ most: Double = Act.forPage) throws -> Bool {
        let before = left.trees.flatMap { $0.places(when) }, was = left.trees.flatMap(\.text)
        var last: [String] = [], since = mac.now, isOver = false
        return try until(most: most) {
            let now = try self.trees(), places = now.flatMap { $0.places(when) }
            if places.contains(where: { p in !before.contains { $0.node.isSame(p.node) } }) { return true }
            // Some pages never come to rest. Another address with the text on it is the new one.
            if !places.isEmpty, left.address != nil, let new = Left.address(now), new != left.address { return true }
            let lines = now.flatMap(\.text)
            if lines != last { (last, since) = (lines, self.mac.now) }
            let rests = self.mac.now - since >= Self.still
            // The new page has come to rest without it, so it will not come any more. Whoever has said how long gets that time.
            isOver = most <= 10 && places.isEmpty && rests && lines != was && !self.isSameAddress(left, now)
            return isOver || !places.isEmpty && rests
        } && !isOver
    }

    /// The same button may stand on both pages, and some pages use it again for the new one. What stands around it tells which one it is.
    /// If that stays the same, it is something like a menu at the side, and the page only has to have come to rest.
    func notOld(_ first: (Find.Hit, Seen), _ find: () throws -> (Find.Hit, Seen)) throws -> (Find.Hit, Seen) {
        var found = first
        guard !found.0.target.facts.isField, let left = searched, let old = left.trees.lazy.flatMap(\.all).first(where: { $0.node.isSame(found.0.target.node) }) else { return found }
        let around = old.around, from = mac.now
        var last = found.1.text, since = mac.now
        while found.0.target.node.isSame(old.node), found.0.target.around == around {
            let isSame = isSameAddress(left, [found.1])
            if mac.now - since >= Self.still, !isSame || mac.now - from >= Self.slow { break }
            if mac.now - from >= Self.slow + Self.still { break }
            try goOn()
            mac.sleep(Self.pause)
            found = try find()
            let lines = found.1.text
            if lines != last { (last, since) = (lines, mac.now) }
        }
        return found
    }
}

extension Seen {
    /// What is written, without numbers, since a clock never comes to rest.
    var text: [String] { all.map { $0.line.filter { !$0.isNumber } } }
    /// The texts of the part of the page in which it stands.
    var around: [String] {
        let part = ups.prefix(5).prefix { !["AXWebArea", "AXWindow", "AXScrollArea", "AXSheet"].contains($0.facts.role) }.last { $0.count(upTo: 80) < 80 }
        return part?.text ?? text
    }
    private func count(upTo most: Int) -> Int { kids.reduce(1) { $0 >= most ? $0 : $0 + $1.count(upTo: most) } }
}
