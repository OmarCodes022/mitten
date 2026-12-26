import Foundation

/// One call of the tool, read strictly: what is not understood is an error, not a guess.
struct Job {
    enum Move: Equatable {
        case menu([String]), press(String), type(String, into: String), key(Key)
    }
    enum Over: String { case replace, add }
    struct Step {
        var move: Move, effect: Effect?, when: String?, inside: String?, over: Over?
        var words: String {
            switch move {
            case .menu(let path): return "menu \(path.joined(separator: " > "))"
            case .press(let name): return "press \"\(short(name))\""
            case .type(_, let field): return "type into \"\(short(field))\""
            case .key(let key): return "key \(key.rawValue)"
            }
        }
    }
    var app: String?, steps: [Step], done: String?  // without an app it is about the whole screen

    init(_ input: [String: Any]) throws {
        try Self.only(["app", "steps", "done_when"], input, "act")
        guard let raw = (input["steps"] ?? []) as? [[String: Any]], raw.count <= 20 else { throw Stop(why: "steps has to be a list of at most 20 steps") }
        app = try Self.text("app", input)
        done = try Self.text("done_when", input)
        guard app != nil || raw.isEmpty && done == nil else { throw Stop(why: "app is missing: the name or the id of a running app. Only looking at the whole screen goes without") }
        steps = try raw.enumerated().map { n, s in
            do { return try Self.step(s) } catch let e as Stop { throw Stop(why: "step \(n + 1): \(e.why)") }
        }
    }

    private static func step(_ s: [String: Any]) throws -> Step {
        try only(["menu", "press", "type", "into", "key", "in", "when", "effect", "over"], s, "a step")
        guard ["menu", "press", "type", "key"].filter({ s[$0] != nil }).count == 1 else { throw Stop(why: "needs exactly one of menu, press, type or key") }
        let move: Move
        if let path = s["menu"] {
            guard let path = path as? [String], path.count >= 2, path.allSatisfy({ !$0.isEmpty }) else { throw Stop(why: "menu is a list, like [\"File\", \"New\"]") }
            move = .menu(path)
        } else if let name = try text("press", s) { move = .press(name)
        } else if let new = try text("type", s) {
            guard let field = try text("into", s) else { throw Stop(why: "type needs into: the name of the field") }
            guard new.count <= 2_000 else { throw Stop(why: "the text is longer than 2000 letters") }
            // A line break sends in most chats, a tab goes to the next field, and other signs like these may do anything.
            guard !new.unicodeScalars.contains(where: { CharacterSet.controlCharacters.subtracting(CharacterSet(charactersIn: "\u{200C}\u{200D}")).contains($0) || CharacterSet.newlines.contains($0) }) else {
                throw Stop(why: "the text has a line break, a tab or another control sign, and those are never typed. Write it in one line")
            }
            move = .type(new, into: field)
        } else {
            guard let key = (s["key"] as? String).flatMap(Key.init) else { throw Stop(why: "key is one of \(Key.allCases.map(\.rawValue).joined(separator: ", "))") }
            move = .key(key)
        }
        if s["into"] != nil, s["type"] == nil { throw Stop(why: "into belongs to type") }
        if s["over"] != nil, s["type"] == nil { throw Stop(why: "over belongs to type") }
        let effect = try choice("effect", s, Effect.init), over = try choice("over", s, Over.init), when = try text("when", s)
        if effect == .send, when == nil { throw Stop(why: "effect send needs when: a text on the screen that proves where it goes, like the name of the open chat") }
        return Step(move: move, effect: effect, when: when, inside: try text("in", s), over: over)
    }

    private static func only(_ keys: Set<String>, _ d: [String: Any], _ what: String) throws {
        if let odd = d.keys.sorted().first(where: { !keys.contains($0) }) { throw Stop(why: "\(what) has no \"\(short(odd))\". It knows \(keys.sorted().joined(separator: ", "))") }
    }
    private static func text(_ key: String, _ d: [String: Any]) throws -> String? {
        guard let value = d[key] else { return nil }
        guard let t = value as? String, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Stop(why: "\(key) has to be a text") }
        return t
    }
    private static func choice<T>(_ key: String, _ d: [String: Any], _ make: (String) -> T?) throws -> T? {
        guard let value = d[key] else { return nil }
        guard let t = (value as? String).flatMap(make) else { throw Stop(why: "\(key) does not know that value") }
        return t
    }
}
