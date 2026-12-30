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

    /// The title of the open chat: exactly this name, at the top of the window, over the field for the message. The same name also stands in the
    /// list of chats, as a sender in a group, or in a text, and none of that says where a message goes.
    func isTitled(_ name: String) -> Bool {
        let fields = all.filter { $0.facts.isField && !Rules.isSearch($0.facts) }.compactMap { $0.node.frame() }
        guard let window = node.frame(), let field = fields.max(by: { $0.minY < $1.minY }) else { return false }
        return all.contains { (s: Seen) -> Bool in
            guard !s.facts.isField, s.up != nil, s.facts.names.contains(where: { match($0, name) == 0 }), let box = s.node.frame(), box.maxY <= field.minY, box.minY - window.minY < Self.top else { return false }
            return (field.minX - 10...field.maxX + 10).contains(box.midX) || s.leads(box, over: fields).map { bar in facts.names.contains { s.isCalled($0, name, bar) } } ?? false
        }
    }
    /// "Anna - Notes" and "Anna (2)" are Anna. "Anna Berg" and "Anna and Bob" are others. Some put only a space before what stands beside the title
    /// in the bar, like the name of the project.
    private func isCalled(_ window: String, _ name: String, _ bar: Seen) -> Bool {
        guard let r = window.range(of: name, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) else { return false }
        let rest = String(window[r.upperBound...])
        // Only for a title that opens a menu, beside a plain text: "Anna" and "Berg" are two texts, or two of the same kind.
        func opens(_ s: Seen) -> Bool { ([s] + s.ups).contains { ["AXPopUpButton", "AXMenuButton"].contains($0.facts.role) } }
        if rest.first?.isWhitespace == true, opens(self), bar.all.contains(where: { $0.facts.role == "AXStaticText" && !opens($0) && $0.facts.names.contains { !words($0).isEmpty && words($0) == words(rest) } }) { return true }
        return rest.range(of: "^(\\s+[-\u{2013}\u{2014}|\u{B7}\u{2022}(\\[]|\\s*$)", options: .regularExpression) != nil
    }
    /// In a wide window the field is narrow and in the middle, and the title stands at the left, beside it. Then it has to be the first text in a bar
    /// that covers all fields, which a list of chats does not. That is not enough by itself: the window has to be called like this, too.
    private func leads(_ box: CGRect, over fields: [CGRect]) -> Seen? {
        ups.first { bar in
            // One of several tabs is no title: the first one stands there whichever is open.
            if let mine = ([self] + ups).first(where: { ["AXButton", "AXLink", "AXRadioButton", "AXTab"].contains($0.facts.role) }), bar.all.contains(where: { o in o !== mine && o.facts.role == mine.facts.role && (["AXRadioButton", "AXTab"].contains(o.facts.role) || o.all.contains { $0.facts.role == "AXStaticText" }) }) { return false }
            guard let b = bar.facts.box, fields.allSatisfy({ b.maxY <= $0.minY && b.minX <= $0.minX && $0.maxX <= b.maxX }) else { return false }
            return !bar.all.contains { ["AXStaticText", "AXHeading"].contains($0.facts.role) && $0.facts.box.map { $0.minX < box.minX - 1 } ?? false }
        }
    }
    private static let top = 110.0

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
