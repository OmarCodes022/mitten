import Foundation

/// The page from which a search was sent off. Its words stand in the suggestions already, while the old page is still there with its own buttons.
/// So until something is used, everything is about the page that comes.
struct Left {
    let last: [Seen], trees: [Seen], address: String?
    /// last: as it was at the return key. before: as it was when the typing began. All of it is old.
    init(_ last: [Seen], _ before: [Seen] = []) { self.last = last; trees = last + before; address = Self.address(last) }
    private static let asks = Set(["q", "query", "search", "search_query", "keyword", "keywords", "term", "k", "s"]), pages = Set(["page", "p", "start", "offset", "from"])
    /// The page of just this search is open already, so nothing new will come. Some pages change their address while somebody types, before the
    /// results are there. So it has to be the one from before.
    static func isOpen(_ text: String, _ trees: [Seen], since before: String?) -> Bool {
        guard let before, address(trees) == before, let parts = URLComponents(string: before)?.queryItems, !words(text).isEmpty else { return false }
        return !parts.contains { pages.contains($0.name.lowercased()) } && parts.contains { asks.contains($0.name.lowercased()) && words(($0.value ?? "").replacingOccurrences(of: "+", with: " ")) == words(text) }
    }
    static func address(_ trees: [Seen]) -> String? { trees.lazy.flatMap(\.all).first { $0.facts.role == "AXWebArea" }?.node.address() }
}

extension Act {
    static let forPage = 8.0, still = 2.0, slow = 6.0, settled = 0.3  // slow: a page that has not even changed its address
    /// While an app builds its page, the whole page may be missing for seconds. That is no other address.
    private func isSameAddress(_ left: Left, _ now: [Seen]) -> Bool { left.address != nil && (Left.address(now) ?? left.address) == left.address }

    /// Whether the text is on the new page: at a place that was not there before, or at an old one once nothing changes any more.
    func arrived(_ when: String, _ left: Left, _ most: Double = Act.forPage, rests: Bool = false) throws -> Bool {
        let before = left.trees.flatMap { $0.places(when) }, was = left.last.flatMap(\.text)
        var last: [String] = [], since = mac.now, isOver = false
        let end = mac.now + most
        return try until(most: most, rests: rests) {
            guard let now = rests ? try self.glimpse(isLast: self.mac.now >= end) : try self.trees() else { return false }
            let places = now.flatMap { $0.places(when) }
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

    /// The same button may stand on both pages, and some pages use it again for the new one. Browsers do it the other way round too: with the new
    /// address, all that still stands there from the old page counts as something else. So what stands around it tells which one it is.
    /// If that stays the same, it is something like a menu at the side, and the page only has to have come to rest.
    func notOld(_ first: (Find.Hit, Seen), _ when: String?, _ find: () throws -> (Find.Hit, Seen)) throws -> (Find.Hit, Seen) {
        var found = first
        guard !found.0.target.facts.isField, let left = searched else { return found }
        let all = left.trees.flatMap(\.all)
        func twins(_ s: Seen) -> [Seen] { all.filter { $0.node.isSame(s.node) || !s.facts.names.isEmpty && $0.line == s.line } }
        let olds = twins(found.0.target)
        guard let old = olds.first else { return found }
        // Before it stands the name that was asked for, in the place of another one that is gone. That is the new one, so nothing is waited for.
        // A new heading over the old list only pushes the other names away.
        let level = old.level
        let stood = olds.map { o in left.trees.lazy.map { $0.before(o) }.first { !$0.isEmpty } ?? [] }
        func isSure(_ f: (Find.Hit, Seen)) -> Bool {
            let now = f.1.before(f.0.target)
            guard let when, !isSameAddress(left, [f.1]), let at = now.prefix(6).firstIndex(where: { match($0, when) != nil }) else { return false }
            // Only in the same part of the page. A heading far above says nothing about a list that comes later.
            guard level == 0 || f.0.target.around(level).contains(where: { match($0, when) != nil }) else { return false }
            return stood.allSatisfy { was in was.count > at && !now.contains(was[at]) && !was.contains { match($0, when) != nil } }
        }
        if isSure(found) { return found }
        let known = Set(olds.prefix(20).flatMap { $0.around(level) }), page = Set(all.map(\.plain)), from = mac.now
        /// What is new around it. When next to nothing stands around it, what is new on the page.
        func news(_ f: (Find.Hit, Seen)) -> [String] {
            let around = f.0.target.around(level), new = around.filter { !known.contains($0) }
            if !new.isEmpty || known.count > 3 { return known.isSubset(of: Set(around)) ? [] : new }  // something of the old has to be gone too
            let far = f.1.all.filter { !$0.facts.isField && !["AXWebArea", "AXWindow"].contains($0.facts.role) }.map(\.plain).filter { !page.contains($0) }
            return far.count >= 5 ? far : []
        }
        var last = found.1.text, since = mac.now, now = news(found), changed = mac.now
        while true {
            // The old page is taken down piece by piece, with its button still there. So what is new has to stay for a moment.
            if !now.isEmpty, mac.now - changed >= Self.settled { break }
            let isSame = isSameAddress(left, [found.1])
            if mac.now - since >= Self.still, !isSame || mac.now - from >= Self.slow { break }
            if mac.now - from >= Self.slow + Self.still { break }
            try goOn()
            mac.sleep(Self.pause)
            found = try find()
            if twins(found.0.target).isEmpty || isSure(found) { break }
            let lines = found.1.text
            if lines != last { (last, since) = (lines, mac.now) }
            let new = news(found)
            if new != now { (now, changed) = (new, mac.now) }
        }
        return found
    }
}

extension Seen {
    /// What is written, without numbers, since a clock never comes to rest.
    var plain: String { line.filter { !$0.isNumber } }
    var text: [String] { all.map(\.plain) }
    /// The names that stand before one in it, the nearest first.
    func before(_ one: Seen) -> [String] {
        let named = all.filter { !$0.facts.names.isEmpty && !$0.facts.isField }
        return named.firstIndex { $0 === one }.map { named[max(0, $0 - 12)..<$0].flatMap(\.facts.names).reversed() } ?? []
    }
    /// How far up the part of the page goes in which it stands. 0: only itself.
    var level: Int {
        let around = ups.prefix(12).prefix { !["AXWebArea", "AXWindow", "AXScrollArea", "AXSheet"].contains($0.facts.role) }
        return (around.lastIndex { $0.count(upTo: 80) < 80 } ?? -1) + 1
    }
    /// The texts of that part. Of the same height on both pages, because on a page that is taken down, more of it would be small enough.
    func around(_ level: Int) -> [String] { level == 0 ? [plain] : Array(([self] + ups).prefix(level + 1).last!.text) }
    func count(upTo most: Int) -> Int { kids.reduce(1) { $0 >= most ? $0 : $0 + $1.count(upTo: most) } }
}
