import CoreGraphics
import Foundation

/// What a window shows that tells nothing, like a game: its picture, and the words in it with their places on the screen.
struct Painted {
    struct Word { let text: String, box: CGRect }
    let words: [Word], jpeg: Data, scale: Double
}

extension Act {
    /// nil when there is no picture to be had.
    func painted(_ tree: Seen, _ find: String? = nil) -> String? {
        guard tree.isBlind, let box = tree.facts.box ?? tree.node.frame(), let shown = app.picture(in: box) else { return nil }
        let fit = shown.words.filter { w in find.map { match(w.text, $0) != nil } ?? true }
        let lines = fit.prefix(120).map { "\"\(short($0.text, 200))\" at \(Int($0.box.midX)),\(Int($0.box.midY))" }
        if find == nil { image = shown.jpeg }
        let place = "Its top left corner lies at \(Int(box.minX)),\(Int(box.minY)) on the screen" + (shown.scale < 1 ? String(format: ", and it is made smaller: divide by %.3f", shown.scale) : "") + "."
        return (find == nil ? "It tells nothing by itself, like a game, so here is its picture. \(place) Words can be pressed by name, everything else with press_at.\n" : "Read from its picture:\n")
            + (lines.isEmpty ? find == nil ? "No words in it." : "It stands nowhere in it." : lines.joined(separator: "\n"))
    }

    /// A window that tells nothing may ask for a permission all the same. Looked at once in a second, so that a game stays fast.
    func asksNoPainted() throws {
        guard mac.now - seenPainting >= 1 else { return }
        seenPainting = mac.now
        guard let tree = try trees().first, tree.isBlind, let box = tree.facts.box ?? tree.node.frame() else { return }
        let texts = app.picture(in: box)?.words.map(\.text)
        sees = texts != nil
        if let texts, texts.contains(where: { Rules.answersPermission([$0]) }) || Rules.asksPainted(texts) { seenPainting = -9; throw Stop(why: Self.permission) }
    }

    /// A letter as a key, or a key that is held down. Anywhere else it would write something, or answer something.
    func play(_ chord: Chord, _ times: Int, _ step: Job.Step) throws {
        let no = "a letter alone is typed, not pressed, and only plain keys are held, in a window that draws all by itself, like a game"
        // An app that is just waking up looks the same.
        guard step.inside == nil, chord.isPlain, awake(app, { try trees() }).first?.isBlind == true else { throw Stop(why: no) }
        if Rules.isTerminal(app) { try readsTerminals(step.move) }
        if chord.presses, step.effect == nil { throw Stop(why: "nobody knows what \(chord.words) presses here. Say what it does with effect") }
        if chord.key.hasSuffix("delete"), let no = Rules.objection(chord.judge(inField: false), step.effect) { throw Stop(why: "\(chord.words): \(no)") }
        for n in 0..<times {
            if n > 0 { mac.sleep(0.03) }
            try front(); try asksNoPainted(); try stillFree()
            if !sees, chord.key.count == 1, step.effect == nil { throw Stop(why: "nobody can see what this window shows, so \(chord.words) may answer something. Say what it does with effect") }
            guard app.isFront() else { throw Stop(why: "another window came in front of the app after \(n) times") }
            guard try trees().first?.isBlind == true else { throw Stop(why: no) }
            began = true
            app.key(chord)
        }
    }

    /// Presses a word that is only painted. false when there is no picture to be had, or not this word in it.
    func pressPainted(_ name: String, _ tree: Seen, _ how: How?, _ times: Int, _ step: Job.Step) throws -> Bool {
        guard let box = tree.facts.box ?? tree.node.frame() else { return false }
        guard let all = app.picture(in: box)?.words else { return false }
        if all.contains(where: { Rules.answersPermission([$0.text]) }) { throw Stop(why: Self.permission) }
        let ranked = all.compactMap { w in match(w.text, name).map { ($0, w) } }, best = ranked.map(\.0).min(), fit = ranked.filter { $0.0 == best }.map(\.1)
        if fit.isEmpty { return false }  // it may come in a moment, or the app begins to tell something
        guard fit.count == 1 else { throw Stop(why: "\"\(short(name))\" is in its picture \(fit.count) times. Use press_at", near: fit.map { "\"\(short($0.text))\" at \(Int($0.box.midX)),\(Int($0.box.midY))" }) }
        if let no = Rules.objection(Rules.judge([fit[0].text], asked: all.map(\.text).filter(Rules.isQuestion)), step.effect) { throw Stop(why: "\"\(short(fit[0].text))\": \(no)") }
        try front()
        let place = CGPoint(x: fit[0].box.midX, y: fit[0].box.midY)
        guard app.at(place) != nil else { throw Stop(why: "another window lies over it") }
        try stillFree()
        began = true
        app.click(place, how ?? .click, how == .hold ? Double(times) : 0)
        return true
    }
}
