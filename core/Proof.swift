import Foundation

/// Whether the text that proves the job is there. A page that has just got something to do may be deaf for seconds, so it is asked little and often.
extension Act {
    static let quick = 0.15, usual = 1.5
    /// Buttons that turn into each other: where one of them stood, the other one comes.
    private static let pairs = [["play", "pause"], ["start", "stop"], ["connect", "disconnect"], ["mute", "unmute"], ["follow", "following"], ["resume", "pause"], ["lecture", "pause"], ["wiedergabe", "pause"]]

    func proven(_ done: String, _ before: [Seen]) throws -> Bool {
        if let old = searched { return try arrived(done, old) }
        let asked = words(done), turned = Self.pairs.compactMap { p in p.firstIndex { [$0] == asked }.map { p[1 - $0] } }
        let watched = turned.isEmpty ? [] : before.flatMap(\.all).filter { s in Facts.controls.contains(s.facts.role) && s.facts.names.contains { turned.contains(words($0).joined(separator: " ")) } }.suffix(12).map(\.node)
        defer { mac.answers(within: Self.usual) }
        let from = mac.now
        return try until {
            self.mac.answers(within: Self.quick)
            for node in watched { if let f = try? node.read()?.facts, f.enabled, f.names.contains(where: { match($0, done) == 0 }) { return true } }
            self.mac.answers(within: self.mac.now - from < 2.5 ? 2 * Self.quick : Self.usual)  // a slow app gets its time in the end
            return try self.glance().contains { self.shows($0, done) }
        }
    }
    /// It stood there before, so waiting proves nothing. One look tells whether it has gone.
    func stays(_ done: String) throws -> Bool {
        defer { mac.answers(within: Self.usual) }
        mac.answers(within: Self.quick)
        guard let now = try? app.windows().compactMap({ try Seen.read($0) }).map(\.front) else { return true }  // busy, and each step was confirmed by itself
        return now.contains { shows($0, done) }
    }
    /// What can be read at once. An app that does not answer is asked again by whoever waits.
    private func glance() throws -> [Seen] {
        do { return try app.windows().compactMap { try Seen.read($0) }.map(\.front) } catch let stop as Stop where stop.why == Stop.busy { return [] }
    }
}
