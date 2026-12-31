import CoreGraphics
import Foundation

/// A window as it was read once, from the top down. That is also the proof that an element belongs to it.
final class Seen {
    let node: Node, facts: Facts
    /// A part of a field for a secret, which may hold what was typed.
    let isInSecret: Bool
    private(set) weak var up: Seen?
    private(set) var kids: [Seen] = []
    init(_ node: Node, _ facts: Facts, _ up: Seen?) { self.node = node; self.facts = facts; self.up = up; isInSecret = !facts.isField && (up.map { $0.isInSecret || $0.isSecret } ?? false) }

    static let most = 8_000, deepest = 80
    /// unless: whether somebody else should have the hands first.
    static func read(_ top: Node, unless isWanted: () -> Bool = { false }) throws -> Seen? {
        var count = 0
        func walk(_ node: Node, _ up: Seen?, _ depth: Int) throws -> Seen? {
            count += 1
            guard count <= most, depth <= deepest else { throw Stop(why: "the window has too many parts to be sure that a name is there only once") }
            if isWanted() { throw Stop(why: Stop.wanted) }
            guard let (facts, children) = try node.read() else { return nil }
            let seen = Seen(node, facts, up)
            seen.kids = try children.compactMap { try walk($0, seen, depth + 1) }
            return seen
        }
        return try walk(top, nil, 0)
    }

    var all: [Seen] {
        var out: [Seen] = []
        func add(_ s: Seen) { out.append(s); s.kids.forEach(add) }
        add(self)
        return out
    }
    var ups: [Seen] { up.map { [$0] + $0.ups } ?? [] }
    var isSecret: Bool { facts.isField && Rules.isSecret(facts) }
    var isWeb: Bool { facts.role == "AXWebArea" || ups.contains { $0.facts.role == "AXWebArea" } }
    var dialog: Seen? { ([self] + ups).first { $0.facts.isDialog } }
    /// What stands close to it: the largest part around it that is still small.
    var part: Seen? { ups.prefix(12).prefix { $0.count(upTo: 40) < 40 }.last }
    /// A sheet blocks the rest of its window.
    var front: Seen { all.last { $0.facts.role == "AXSheet" } ?? self }

    /// Its own names, or what is written in it.
    var names: [String] {
        if !facts.names.isEmpty { return facts.names }
        if facts.isField { return [facts.role.replacingOccurrences(of: "AX", with: "").lowercased()] }  // like the big one of a notes app
        guard Facts.controls.contains(facts.role) || ["AXRow", "AXCell", "AXGroup"].contains(facts.role) else { return [] }
        var below: [Seen] = [], next = kids
        while let first = next.first, below.count <= 12 { below.append(first); next = first.kids + next.dropFirst() }
        guard facts.role != "AXGroup" || below.count <= 6 else { return [] }
        let inside = below.filter { !$0.facts.isField }.flatMap(\.facts.names)
        return inside.isEmpty ? [] : [inside.joined(separator: " ")]
    }
    var asksPermission: Bool { all.contains(where: \.isAnswer) }
    private var isAnswer: Bool {
        if Facts.controls.contains(facts.role) {
            // "How to allow cookies" is something to read. A button that is made as a link is called "Allow".
            if facts.role == "AXLink", !names.contains(where: { words($0).count <= 2 }) { return false }
            if ["AXCheckBox", "AXSwitch", "AXToggle"].contains(facts.role) || facts.subrole == "AXSwitch" { return false }  // a setting. Who asks has a button
            return Rules.answersPermission(names)
        }
        // Web pages have buttons that do not say that they are one.
        guard facts.role == "AXGroup", let name = names.first, name.count < 40 else { return false }
        return Rules.answersPermission([name]) && node.canPress()
    }

    /// Where a text can be read, outside of fields, because there it may just have been typed.
    /// fits: for somebody who looks again and again, and remembers what did not fit.
    func shows(_ text: String, _ fits: ((String) -> Bool)? = nil) -> Bool { !places(text, fits).isEmpty }
    func places(_ text: String, _ fits: ((String) -> Bool)? = nil) -> [Seen] {
        let fits = fits ?? { match($0, text) != nil }
        return all.filter { s in
            !s.facts.isField && (s.facts.names + [s.facts.role == "AXStaticText" ? s.facts.value ?? "" : ""]).contains(where: fits)
                && !s.ups.contains { $0.facts.isField }
        }
    }

    /// Some editors keep an invisible letter in an empty field and write their hint right before or behind it, as if it were text. A line that
    /// begins or ends with a mention looks the same, so this alone proves nothing.
    var mayBeHint: Bool {
        let texts = all.filter { $0.facts.role == "AXStaticText" }.map { $0.facts.value == "\u{FEFF}" }
        return kids.count == 1 && texts.count > 1 && texts.filter { $0 }.count == 1 && (texts[0] || texts.last!) && facts.text.utf16.count < 200
    }

    /// What a field without a name asks for, like "Search songs". That is its name for whoever reads it.
    private var hint: String? { facts.isField ? facts.placeholder : nil }
    var line: String { line(40) }
    func line(_ most: Int) -> String {
        let kind = facts.role.replacingOccurrences(of: "AX", with: "").lowercased(), name = (names.first { $0 != kind } ?? hint).map { " \"\(short($0, max(80, most)))\"" } ?? ""
        let value = isSecret || facts.role == "AXStaticText" || facts.text.isEmpty ? "" : " = \"\(short(facts.text, most))\""
        return kind + name + value + (facts.enabled ? "" : " (off)")
    }
    /// Nothing but its frame: a game, a drawing, or an app that tells nothing.
    var isBlind: Bool {
        let title = Set(facts.names)
        return !all.contains { s in
            s !== self && !Self.frameButtons.contains(s.facts.subrole) && (Facts.controls.contains(s.facts.role) || s.facts.isField || ["AXStaticText", "AXHeading"].contains(s.facts.role))
                && (s.facts.isField || !s.names.isEmpty && !s.names.allSatisfy(title.contains))
        }
    }
    private static let frameButtons: Set = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]

    /// All of it, from the top to the bottom as it stands there, with whole texts. Only when it is asked for.
    func whole(in part: CGRect? = nil) -> [String] {
        var out: [String] = [], left = 40_000, last = ""
        let seen = all.filter { s in (Facts.controls.contains(s.facts.role) || s.facts.isField || ["AXStaticText", "AXHeading"].contains(s.facts.role)) && !s.isInSecret && !(s.names.isEmpty && !s.facts.isField) && (part == nil || s.facts.box.map { part!.intersects($0) } ?? false) }
        var had: [Seen] = []  // rows that were told as a whole
        for (n, s) in seen.enumerated() {
            if let top = s.ups.first(where: { $0.facts.role == "AXRow" }), !top.all.contains(where: { $0 !== top && (Facts.controls.contains($0.facts.role) || $0.facts.isField) }), let text = top.row {
                if !had.contains(where: { $0 === top }) { had.append(top); left -= text.count; if left > 0 { out.append("row \(text)") } }
                last = ""; continue
            }
            // The word on a button is not told again after the button.
            if ["AXStaticText", "AXHeading"].contains(s.facts.role), let on = s.ups.first(where: { Facts.controls.contains($0.facts.role) }), on.names.contains(where: { match($0, s.names[0]) != nil }) { continue }
            let line = s.line(4_000) + (["AXStaticText", "AXHeading"].contains(s.facts.role) ? "" : s.facts.box.map { " at \(Int($0.midX)),\(Int($0.midY))" } ?? "")
            if line == last { continue }
            last = line; left -= line.count
            guard left > 0 else { return out + ["and \(seen.count - n) more. Use find for what you look for"] }
            out.append(line)
        }
        return out
    }

    /// What the model gets to see of a window: what can be used first, then what is written there.
    /// in: only what lies there, with the place of what can be used.
    func outline(_ most: Int = 90, in part: CGRect? = nil) -> [String] {
        var had = Set<String>()
        func lines(_ which: (Seen) -> Bool) -> [String] { all.filter { s in which(s) && !s.isInSecret && !(s.names.isEmpty && !s.facts.isField) && (part == nil || s.facts.box.map { part!.contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? false) }.map { s in
            s.line + (part != nil && !["AXStaticText", "AXHeading"].contains(s.facts.role) ? s.facts.box.map { " at \(Int($0.midX)),\(Int($0.midY))" } ?? "" : "")
        }.filter { had.insert($0).inserted } }
        let use = lines { Facts.controls.contains($0.facts.role) || $0.facts.isField }, read = lines { ["AXStaticText", "AXHeading"].contains($0.facts.role) }
        let kept = Array(use.prefix(most * 2 / 3)), rest = Array(read.prefix(most - kept.count))
        let left = use.count + read.count - kept.count - rest.count
        return kept + rest + (left > 0 ? ["and \(left) more"] : [])
    }
}
