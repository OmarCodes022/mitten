import Foundation

/// There is one mouse, one keyboard and one app in front, so only one call at a time has the hands. One that waits lets go of them between its
/// looks. Next is whoever came first, but a look counts as if it had come 2 seconds later: what somebody wants done goes before it, and it
/// still gets its turn when others keep coming.
final class Hands {
    static let later = 2.0
    private let lock = NSCondition()
    private var line: [(turn: Int, since: Double)] = [], last = 0, holder: (turn: Int, since: Double)?
    /// How often something was done in each app. Only for whoever has the hands.
    var used: [String: Int] = [:]

    /// A place in the line, before the thread that does the call has even begun.
    func lineUp(toLook: Bool = false) -> Int {
        lock.withLock { last += 1; line.append((last, ProcessInfo.processInfo.systemUptime + (toLook ? Self.later : 0))); return last }
    }
    /// false when the call was called off before it was its turn.
    @discardableResult func take(_ turn: Int, stopped: () -> Bool = { false }) -> Bool {
        lock.lock(); defer { lock.unlock() }
        while true {
            if holder == nil, let next = line.min(by: { ($0.since, $0.turn) < ($1.since, $1.turn) }), next.turn == turn { holder = next; leave(turn); return true }
            if stopped() { leave(turn); lock.broadcast(); return false }
            lock.wait(until: Date(timeIntervalSinceNow: 0.2))
        }
    }
    func letGo() { lock.withLock { holder = nil; lock.broadcast() } }
    private func leave(_ turn: Int) { line.removeAll { $0.turn == turn } }
    /// Somebody else should have them first, so a look ends early.
    var areWanted: Bool { lock.withLock { holder.map { h in line.contains { $0.since < h.since } } ?? false } }
}

/// Each call of the client runs on a thread of its own, so one that waits holds up nobody. The answers come as the calls end.
final class Calls {
    private let mac: Mac, hands = Hands(), tell: (String) -> Void
    private let lock = NSLock(), voice = NSLock(), open = DispatchGroup()
    private var isOver = false, calledOff = Set<String>()
    init(_ mac: Mac, _ tell: @escaping (String) -> Void) { self.mac = mac; self.tell = tell }

    func take(_ line: String) {
        let ask = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any], method = ask?["method"] as? String
        if method == "notifications/cancelled" {
            if let id = (ask?["params"] as? [String: Any])?["requestId"] { lock.withLock { _ = calledOff.insert("\(id)") } }
            return
        }
        guard method == "tools/call", let id = ask?["id"].map({ "\($0)" }) else { return say(Server.answer(line, mac)) }
        let turn = hands.lineUp(), isOff = { [self] in lock.withLock { isOver || calledOff.contains(id) } }
        open.enter()
        Thread.detachNewThread { [self] in
            defer { open.leave() }
            guard hands.take(turn, stopped: isOff) else { return }
            let answer = Server.answer(line, mac, hands, stopped: isOff)
            hands.letGo()
            if !isOff() { say(answer) }
        }
    }
    /// The client has ended. Whatever is open stops, tidies up and says nothing.
    func end() { lock.withLock { isOver = true }; open.wait() }
    /// One whole line at a time.
    private func say(_ answer: String?) { if let answer { voice.withLock { tell(answer) } } }
}
