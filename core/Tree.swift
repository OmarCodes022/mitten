import CoreGraphics
import Foundation

/// A window as it was read once, from the top down. That is also the proof that an element belongs to it.
final class Seen {
    let node: Node, facts: Facts
    private(set) weak var up: Seen?
    private(set) var kids: [Seen] = []
    init(_ node: Node, _ facts: Facts, _ up: Seen?) { self.node = node; self.facts = facts; self.up = up }

    static let most = 8_000, deepest = 80
    static func read(_ top: Node) throws -> Seen? {
        var count = 0
        func walk(_ node: Node, _ up: Seen?, _ depth: Int) throws -> Seen? {
            count += 1
            guard count <= most, depth <= deepest else { throw Stop(why: "the window has too many parts to be sure that a name is there only once") }
            guard let (facts, children) = try node.read() else { return nil }
            let seen = Seen(node, facts, up)
            seen.kids = try children.compactMap { try walk($0, seen, depth + 1) }
            return seen
        }
        return try walk(top, nil, 0)
    }

    var all: [Seen] { [self] + kids.flatMap(\.all) }
    var ups: [Seen] { up.map { [$0] + $0.ups } ?? [] }
    var isWeb: Bool { facts.role == "AXWebArea" || ups.contains { $0.facts.role == "AXWebArea" } }
    var isInList: Bool { ups.contains { Facts.lists.contains($0.facts.role) } }
    var dialog: Seen? { ([self] + ups).first { $0.facts.isDialog } }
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
    var asksPermission: Bool { all.contains { Facts.controls.contains($0.facts.role) && Rules.answersPermission($0.names) && !Rules.isPlainSwitch($0.facts) } }

    /// Where a text can be read, outside of fields, because there it may just have been typed.
    func shows(_ text: String) -> Bool { !places(text).isEmpty }
    func places(_ text: String) -> [Seen] {
        all.filter { s in
            !s.facts.isField && !s.ups.contains { $0.facts.isField }
                && (s.facts.names + [s.facts.role == "AXStaticText" ? s.facts.value ?? "" : ""]).contains { match($0, text) != nil }
        }
    }

    /// The title of the open chat: exactly this name, at the top of the window, over the field for the message. The same name also stands in the
    /// list of chats, as a sender in a group, or in a text, and none of that says where a message goes.
    func isTitled(_ name: String) -> Bool {
        guard let window = node.frame(), let field = all.filter({ $0.facts.isField && !Rules.isSearch($0.facts) }).compactMap({ $0.node.frame() }).max(by: { $0.minY < $1.minY }) else { return false }
        return all.contains { (s: Seen) -> Bool in
            guard !s.facts.isField, s.up != nil, s.facts.names.contains(where: { match($0, name) == 0 }), let box = s.node.frame() else { return false }
            return box.maxY <= field.minY && box.minY - window.minY < Self.top && (field.minX - 10...field.maxX + 10).contains(box.midX)
        }
    }
    private static let top = 110.0

    /// What a field without a name asks for, like "Search songs". That is its name for whoever reads it.
    private var hint: String? { facts.isField ? facts.placeholder : nil }
    var line: String {
        let kind = facts.role.replacingOccurrences(of: "AX", with: "").lowercased(), name = (names.first { $0 != kind } ?? hint).map { " \"\(short($0))\"" } ?? ""
        let value = facts.isSecret || facts.role == "AXStaticText" || facts.text.isEmpty ? "" : " = \"\(short(facts.text, 40))\""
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

    /// What the model gets to see of a window: what can be used first, then what is written there.
    /// in: only what lies there, with the place of what can be used.
    func outline(_ most: Int = 90, in part: CGRect? = nil) -> [String] {
        var had = Set<String>()
        func lines(_ which: (Seen) -> Bool) -> [String] { all.filter { s in which(s) && !(s.names.isEmpty && !s.facts.isField) && (part == nil || s.facts.box.map { part!.contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? false) }.map { s in
            s.line + (part != nil && !["AXStaticText", "AXHeading"].contains(s.facts.role) ? s.facts.box.map { " at \(Int($0.midX)),\(Int($0.midY))" } ?? "" : "")
        }.filter { had.insert($0).inserted } }
        let use = lines { Facts.controls.contains($0.facts.role) || $0.facts.isField }, read = lines { ["AXStaticText", "AXHeading"].contains($0.facts.role) }
        let kept = Array(use.prefix(most * 2 / 3)), rest = Array(read.prefix(most - kept.count))
        let left = use.count + read.count - kept.count - rest.count
        return kept + rest + (left > 0 ? ["and \(left) more"] : [])
    }
}
