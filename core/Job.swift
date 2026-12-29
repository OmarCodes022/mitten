import CoreGraphics
import Foundation

/// One call of the tool, read strictly: what is not understood is an error, not a guess.
struct Job {
    enum Move: Equatable {
        case menu([String]), press(String, How?, Int), pressAt(CGPoint, How, Int), set(String, to: String), type(String, into: String), key(Chord, Int), right(String), scroll(Way, Int), drag(String, to: String, of: String?), wait(String, gone: Bool, Double), window(Spot), file(String, into: String), draw([CGPoint]), collect(String), icon(String), fill(String, Double)
        indirect case branch(String, then: [Step], otherwise: [Step])
    }
    enum Over: String { case replace, add }
    struct Step: Equatable {
        var move: Move, effect: Effect?, when: String?, inside: String?, over: Over?, app: String?, extra: String?
        var goesElsewhere: Bool { if case .drag(_, _, .some) = move { return effect == .send }; return false }
        var words: String {
            switch move {
            case .fill(let name, _): return "fill \"\(short(name))\""
            case .icon(let name): return "icon \"\(short(name))\""
            case .menu(let path): return "menu \(path.joined(separator: " > "))"
            case .press(let name, _, _): return "press \"\(short(name))\""
            case .pressAt(let p, _, _): return "press at \(Int(p.x)),\(Int(p.y))"
            case .set(let name, let goal): return "set \"\(short(name))\" to \"\(short(goal))\""
            case .type(_, let field): return "type into \"\(short(field))\""
            case .key(let key, _): return "key \(key.words)"
            case .wait(let text, let gone, _): return "wait until \"\(short(text))\" is \(gone ? "gone" : "there")"
            case .window(let spot): return "window \(spot.rawValue)"
            case .file(let path, _): return "file \(short(path))"
            case .draw: return "draw"
            case .collect(let name): return "collect \"\(short(name))\""
            case .branch(let text, _, _): return "if \"\(short(text))\""
            case .right(let name): return "right_press \"\(short(name))\""
            case .scroll(let way, _): return "scroll \(way.rawValue)"
            case .drag(let name, let to, let other): return "drag \"\(short(name))\" to \"\(short(to))\"\(other.map { " of \(short($0))" } ?? "")"
            }
        }
    }
    var app: String?, steps: [Step], done: String?, view = View(), behind = false  // without an app it is about the whole screen

    var beginsWithIcon: Bool { if case .icon? = steps.first?.move { true } else { false } }
    var types: Bool { steps.contains { switch $0.move { case .type, .key: $0.app == nil; default: false } } && !steps.contains { $0.app != nil } }
    var isOnlyIcon: Bool { steps.count == 1 && beginsWithIcon && view == View() && done == nil }

    init(_ input: [String: Any]) throws {
        try Self.only(["app", "steps", "done_when", "show", "find", "behind"], input, "act")
        if let raw = input["behind"] { guard let yes = raw as? Bool else { throw Stop(why: "behind is true or false") }; behind = yes }
        guard let raw = (input["steps"] ?? []) as? [[String: Any]], raw.count <= 100 else { throw Stop(why: "steps has to be a list of at most 100 steps") }
        app = try Self.text("app", input)
        done = try Self.text("done_when", input)
        view = View(show: try Self.choice("show", input, View.Show.init) ?? .short, find: try Self.text("find", input))
        guard app != nil || raw.isEmpty && done == nil || raw.first?["app"] != nil || raw.first?["icon"] != nil else { throw Stop(why: "app is missing: the name or the id of a running app. Only looking at the whole screen goes without") }
        steps = try Self.steps(raw, "")
        guard steps.count <= 400 else { throw Stop(why: "with each, these are more than 400 steps") }
    }

    private static func steps(_ raw: [[String: Any]], _ around: String, _ depth: Int = 0) throws -> [Step] {
        guard depth < 4 else { throw Stop(why: "steps lie in steps more than 3 times") }
        return try raw.enumerated().flatMap { n, s -> [Step] in
            let here = around + "step \(n + 1)"
            do {
                if let all = s["each"] {
                    try only(["each", "do"], s, "each")
                    guard let all = all as? [String], !all.isEmpty, all.count <= 100, let what = s["do"] as? [[String: Any]], !what.isEmpty else { throw Stop(why: "each is written {\"each\": [\"a\", \"b\"], \"do\": [steps with $ where the word goes]}") }
                    return try all.flatMap { word in try steps(what.map { filled($0, word) as! [String: Any] }, here + ", ", depth + 1) }
                }
                if s["if"] != nil {
                    try only(["if", "then", "else", "app"], s, "if")
                    guard let text = try text("if", s), let yes = (s["then"] ?? []) as? [[String: Any]], let no = (s["else"] ?? []) as? [[String: Any]], !(yes + no).isEmpty else { throw Stop(why: "if is written {\"if\": \"a text on the screen\", \"then\": [steps], \"else\": [steps]}") }
                    return [Step(move: .branch(text, then: try steps(yes, here + ", ", depth + 1), otherwise: try steps(no, here + ", ", depth + 1)), effect: nil, when: nil, inside: nil, over: nil, app: try self.text("app", s), extra: nil)]
                }
                return [try step(s)]
            } catch let e as Stop { throw Stop(why: e.why.hasPrefix("step ") ? e.why : "\(here): \(e.why)") }
        }
    }
    /// $ stands for the word, wherever it is written.
    private static func filled(_ any: Any, _ word: String) -> Any {
        if let t = any as? String { return t.replacingOccurrences(of: "$", with: word) }
        if let a = any as? [Any] { return a.map { filled($0, word) } }
        if let d = any as? [String: Any] { return d.mapValues { filled($0, word) } }
        return any
    }

    private static func step(_ s: [String: Any]) throws -> Step {
        try only(["menu", "press", "type", "into", "key", "in", "when", "effect", "over", "right_press", "scroll", "times", "drag", "to", "to_app", "press_at", "how", "set", "wait", "gone", "seconds", "window", "file", "draw", "collect", "app", "icon", "action", "fill"], s, "a step")
        let moves = ["menu", "press", "press_at", "right_press", "set", "type", "key", "scroll", "drag", "wait", "gone", "window", "file", "draw", "collect", "icon", "fill"]
        guard moves.filter({ s[$0] != nil }).count == 1 else { throw Stop(why: "needs exactly one of \(moves.joined(separator: ", "))") }
        let how = try choice("how", s, How.init)
        guard let times = (s["times"] ?? 1) as? Int, (1...20).contains(times) else { throw Stop(why: "times is a number from 1 to 20") }
        guard let seconds = ((s["seconds"] ?? (s["gone"] == nil && s["fill"] == nil ? 10 : 60)) as? NSNumber)?.doubleValue, (1...600).contains(seconds) else { throw Stop(why: "seconds is a number from 1 to 600") }
        if s["seconds"] != nil, s["wait"] == nil, s["gone"] == nil, s["fill"] == nil, s["key"] == nil { throw Stop(why: "seconds belongs to wait, gone, fill and key") }
        let move: Move
        if let path = s["menu"] {
            guard let path = path as? [String], path.count >= 2, path.allSatisfy({ !$0.isEmpty }) else { throw Stop(why: "menu is a list, like [\"File\", \"New\"]") }
            move = .menu(path)
        } else if let name = try text("fill", s) { move = .fill(name, seconds)
        } else if let name = try text("icon", s) { move = .icon(name)
        } else if let gone = try text("gone", s) { move = .wait(gone, gone: true, seconds)
        } else if let there = try text("wait", s) { move = .wait(there, gone: false, seconds)
        } else if let name = try text("collect", s) { move = .collect(name)
        } else if let raw = s["draw"] {
            let line = (raw as? [[NSNumber]] ?? []).filter { $0.count == 2 }.map { CGPoint(x: $0[0].doubleValue, y: $0[1].doubleValue) }.filter { abs($0.x) < 100_000 && abs($0.y) < 100_000 }
            guard line.count > 1, line.count == (raw as? [Any])?.count, line.count <= 500 else { throw Stop(why: "draw is a list of places, like [[100, 200], [150, 260]]") }
            move = .draw(line)
        } else if s["window"] != nil {
            guard let spot = (s["window"] as? String).flatMap(Spot.init) else { throw Stop(why: "window is one of \(Spot.allCases.map(\.rawValue).joined(separator: ", ")). in: a word of its title") }
            move = .window(spot)
        } else if let path = try text("file", s) {
            guard let into = try text("into", s), path.hasPrefix("/") else { throw Stop(why: "file is written {\"file\": \"/whole/path.jpg\", \"into\": \"the field\"}") }
            move = .file(path, into: into)
        } else if let name = try text("press", s) { move = .press(name, how, times)
        } else if let raw = s["press_at"] {
            guard let p = (raw as? [Any])?.compactMap({ ($0 as? NSNumber)?.doubleValue }), p.count == 2, p.allSatisfy({ abs($0) < 100_000 }) else { throw Stop(why: "press_at is a place on the screen, like [400, 300]") }
            move = .pressAt(CGPoint(x: p[0], y: p[1]), how ?? .click, times)
        } else if let name = try text("set", s) {
            guard let to = try text("to", s) else { throw Stop(why: "set needs to: a number, on, off, or what to choose") }
            move = .set(name, to: to)
        } else if let name = try text("right_press", s) { move = .right(name)
        } else if let name = try text("drag", s) {
            guard let to = try text("to", s) else { throw Stop(why: "drag needs to: the name of the place where it goes") }
            move = .drag(name, to: to, of: try text("to_app", s))
        } else if s["scroll"] != nil {
            guard let way = (s["scroll"] as? String).flatMap(Way.init) else { throw Stop(why: "scroll is one of \(Way.allCases.map(\.rawValue).joined(separator: ", "))") }
            move = .scroll(way, times)
        } else if let new = try text("type", s) {
            guard let field = try text("into", s) else { throw Stop(why: "type needs into: the name of the field") }
            guard new.count <= 20_000 else { throw Stop(why: "the text is longer than 20000 letters") }
            // A tab goes to the next field, and other signs like these may do anything. A line break is made in a way that does not send.
            guard !new.unicodeScalars.contains(where: { $0 != "\n" && (CharacterSet.controlCharacters.subtracting(CharacterSet(charactersIn: "\u{200C}\u{200D}")).contains($0) || CharacterSet.newlines.contains($0)) }) else {
                throw Stop(why: "the text has a tab or another control sign, and those are never typed. Only \\n is, for a new line")
            }
            move = .type(new, into: field)
        } else {
            guard var key = (s["key"] as? String).flatMap({ Chord($0) }) else { throw Stop(why: "key is \(Chord.help)") }
            if s["seconds"] != nil { guard seconds <= 10 else { throw Stop(why: "a key is held for 10 seconds at most") }; key.seconds = seconds }
            move = .key(key, times)
        }
        if s["into"] != nil, s["type"] == nil, s["file"] == nil { throw Stop(why: "into belongs to type and file") }
        if s["over"] != nil, s["type"] == nil { throw Stop(why: "over belongs to type") }
        if s["times"] != nil, s["scroll"] == nil, s["key"] == nil, how != .hold { throw Stop(why: "times belongs to scroll, key, and how: hold") }
        if how != nil, s["press"] == nil, s["press_at"] == nil { throw Stop(why: "how belongs to press and press_at") }
        if s["to_app"] != nil, s["drag"] == nil { throw Stop(why: "to_app belongs to drag") }
        if s["to"] != nil, s["drag"] == nil, s["set"] == nil { throw Stop(why: "to belongs to drag and set") }
        let extra = try text("action", s)
        if extra != nil, s["press"] == nil || how != nil { throw Stop(why: "action belongs to press, without how") }
        let effect = try choice("effect", s, Effect.init), over = try choice("over", s, Over.init), when = try text("when", s)
        if effect == .send, when == nil { throw Stop(why: "effect send needs when: a text on the screen that proves where it goes, like the name of the open chat") }
        return Step(move: move, effect: effect, when: when, inside: try text("in", s), over: over, app: try text("app", s), extra: extra)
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
