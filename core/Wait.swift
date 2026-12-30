import Foundation

/// Waiting, for minutes if need be. Between two looks other calls may have the hands, so what was there before counts for nothing afterwards.
extension Act {
    static func stranger(_ app: Program) -> String { "another job has used \(app.name) while this one waited, so what is there now may belong to that one. Look at it, and give the steps that are left anew" }

    func wait(_ text: String, _ gone: Bool, _ most: Double) throws {
        if !gone, let old = searched {
            guard try arrived(text, old, most, rests: true) else { throw Stop(why: "the page with \"\(short(text))\" did not come after the search") }
            return
        }
        let from = mac.now, last = from + most
        var known: [String: Bool] = [:]  // comparing costs more than reading, and most of it stays the same
        func fits(_ name: String) -> Bool { if let k = known[name] { return k }; let new = match(name, text) != nil; known[name] = new; return new }
        while true {
            let began = mac.now, now = try glimpse(isLast: began >= last)
            if let now, now.contains(where: { shows($0, text, fits) }) != gone { break }
            guard mac.now < last else {
                throw Stop(why: "after \(Int(most)) seconds " + (now == nil ? Stop.busy : "\"\(short(text))\" is \(gone ? "still" : "not") there. With seconds it waits longer") + (strange.contains(app.id) ? ". Another job has used \(app.name) meanwhile" : ""))
            }
            try pause(since: from, looked: mac.now - began, quick: 0.2, until: last)
        }
        guard strange.contains(app.id) else { return }
        // Another page has other words on it.
        if !gone { return said.append("Another job has used \(app.name) while this one waited.") }
        throw Stop(why: "\"\(short(text))\" is not there any more, but another job has used \(app.name) meanwhile, so that may be why")
    }

    /// One short look. nil when the app does not answer, or when somebody else should have the hands first.
    func glimpse(isLast: Bool) throws -> [Seen]? {
        mac.answers(within: patient < Self.soon.count ? Self.soon[patient] : Self.usual)
        defer { mac.answers(within: Self.usual) }
        do {
            guard app.answers() else { throw Stop(why: Stop.busy) }
            roots = try autoreleasepool { try app.windows().compactMap { try Seen.read($0) { !isLast && self.hands.areWanted } } }
            return roots.map(\.front)
        } catch let stop as Stop where stop.why == Stop.busy { patient = (patient + 1) % (Self.soon.count + 1); return nil } catch let stop as Stop where stop.why == Stop.wanted { return nil }
    }

    /// The first second belongs to this call, since most things come at once, and a menu closes when another app comes to the front.
    /// Later on, only a hundredth of the time goes into looking. So a large page is looked at every 10 seconds, and a small window about every second.
    func pause(since from: Double, looked: Double, quick: Double, until last: Double) throws {
        let lasted = mac.now - from, long = lasted < 5 ? quick : max(1, lasted / 100, min(10, looked * min(100, 20 + lasted)))
        let next = min(mac.now + long, max(last, mac.now + quick))
        guard lasted > 1 else { mac.sleep(quick); return try goOn() }
        let was = hands.used, copies = mac.copies()
        hands.letGo()
        while mac.now < next, !stopped() { mac.sleep(min(0.25, max(0.01, next - mac.now))) }
        hands.take(hands.lineUp(toLook: !stopped()))  // also when it was called off, to tidy up
        strange.formUnion(been.filter { hands.used[$0] != was[$0] })
        if hands.used != was {
            if app.isPanel { strange.insert(app.id) }  // it closes when something else is used
        }
        if mac.copies() != copies { (isOverwritten, mine) = (true, nil) }  // also when it was the user
        try goOn()
    }
}
