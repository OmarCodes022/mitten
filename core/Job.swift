import Foundation

/// One call of the tool, read strictly: what is not understood is an error, not a guess.
struct Job {
    enum Move: Equatable {
        case menu([String]), press(String), type(String, into: String), key(Key), right(String), scroll(Way, Int), drag(String, to: String)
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
            case .right(let name): return "right_press \"\(short(name))\""
            case .scroll(let way, _): return "scroll \(way.rawValue)"
            case .drag(let name, let to): return "drag \"\(short(name))\" to \"\(short(to))\""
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
        try only(["menu", "press", "type", "into", "key", "in", "when", "effect", "over", "right_press", "scroll", "times", "drag", "to"], s, "a step")
        guard ["menu", "press", "type", "key", "right_press", "scroll", "drag"].filter({ s[$0] != nil }).count == 1 else { throw Stop(why: "needs exactly one of menu, press, right_press, type, key, scroll or drag") }
        let move: Move
        if let path = s["menu"] {
            guard let path = path as? [String], path.count >= 2, path.allSatisfy({ !$0.isEmpty }) else { throw Stop(why: "menu is a list, like [\"File\", \"New\"]") }
            move = .menu(path)
        } else if let name = try text("press", s) { move = .press(name)
        } else if let name = try text("right_press", s) { move = .right(name)
        } else if let name = try text("drag", s) {
            guard let to = try text("to", s) else { throw Stop(why: "drag needs to: the name of the place where it goes") }
            move = .drag(name, to: to)
        } else if s["scroll"] != nil {
            guard let way = (s["scroll"] as? String).flatMap(Way.init) else { throw Stop(why: "scroll is one of \(Way.allCases.map(\.rawValue).joined(separator: ", "))") }
            guard let times = (s["times"] ?? 1) as? Int, (1...20).contains(times) else { throw Stop(why: "times is a number from 1 to 20") }
            move = .scroll(way, times)
        } else if let new = try text("type", s) {
            guard let field = try text("into", s) else { throw Stop(why: "type needs into: the name of the field") }
            guard new.count <= 2_000 else { throw Stop(why: "the text is longer than 2000 letters") }
            // A tab goes to the next field, and other signs like these may do anything. A line break is made in a way that does not send.
            guard !new.unicodeScalars.contains(where: { $0 != "\n" && (CharacterSet.controlCharacters.subtracting(CharacterSet(charactersIn: "\u{200C}\u{200D}")).contains($0) || CharacterSet.newlines.contains($0)) }) else {
                throw Stop(why: "the text has a tab or another control sign, and those are never typed. Only \\n is, for a new line")
            }
            move = .type(new, into: field)
        } else {
            guard let key = (s["key"] as? String).flatMap(Key.init) else { throw Stop(why: "key is one of \(Key.allCases.map(\.rawValue).joined(separator: ", "))") }
            move = .key(key)
        }
        if s["into"] != nil, s["type"] == nil { throw Stop(why: "into belongs to type") }
        if s["over"] != nil, s["type"] == nil { throw Stop(why: "over belongs to type") }
        if s["times"] != nil, s["scroll"] == nil { throw Stop(why: "times belongs to scroll") }
        if s["to"] != nil, s["drag"] == nil { throw Stop(why: "to belongs to drag") }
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
