import Foundation

/// Files into a field, and what was copied. What the user had copied comes back afterwards.
extension Act {
    func file(_ path: String, _ field: String, _ step: Job.Step) throws {
        guard mac.isFile(path) else { throw Stop(why: "there is no file \(short(path, 200))") }
        let (h, tree) = try hit("a field \"\(short(field))\"", step) { try Find.field(field, in: $0, inside: step.inside) }
        let facts = h.target.facts, node = h.target.node
        if Rules.isSecret(facts) || Rules.isTerminal(app, facts) { throw Stop(why: "no file goes to \(short(h.target.line))") }
        if tree.asksPermission { throw Stop(why: "the window asks for a permission. Only the user answers that") }
        typedIn = node
        try front(); try focus(node)
        let before = Set(try trees().flatMap(\.all).map(\.line)), old = mac.clipboard(), stem = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        try goOn()
        guard app.isFront(), try hasFocus(node) else { throw Stop(why: "the focus went away before the file was put in") }
        began = true
        mac.copy(file: path)
        let count = mac.copies()
        defer { mac.sleep(0.3); if mac.copies() == count { mac.restore(old) } }  // some read it a moment after the key
        app.key(Chord("v", [.cmd]))
        let came = try until(most: 6) { 
            // A clock that goes on is no proof: its name, or something new that is no text.
            try self.trees().flatMap(\.all).contains { s in !before.contains(s.line) && (!["AXStaticText", "AXHeading"].contains(s.facts.role) || s.names.contains { $0.contains(stem) }) }
        }
        guard came else { throw Stop(why: "nothing changed after the file was put in, so this field may not take files") }
    }
    /// Some apps copy a moment later. Whoever puts it in before that puts in something old.
    func copied(since count: Int, by names: [String] = ["copy"]) throws {
        guard Rules.copies(names) else { return }
        let isPlain = names.contains { words($0).count == 1 }  // "Copy Style" keeps it for itself
        guard try !isPlain && !until(most: 1, { self.mac.copies() != count }) || until(most: 1.5, { self.mac.copies() != count }) else { throw Stop(why: "nothing was copied. Is something selected?") }
    }
    /// Copied and put in again within one job, it was only a way, and the user keeps their own. From the first to the last of these steps.
    func copyAndPaste(_ job: Job) -> (first: Int, last: Int)? {
        func uses(_ s: Job.Step, _ key: Set<String>, _ named: ([String]) -> Bool) -> Bool {
            switch s.move {
            case .key(let c, _): return key.contains(c.key) && c.held.contains(.cmd)
            case .menu(let path): return named([path.last ?? ""])
            case .press(let name, _, _): return named([name])
            case .branch(_, let yes, let no): return (yes + no).contains { uses($0, key, named) }
            default: return false
            }
        }
        guard let first = job.steps.firstIndex(where: { uses($0, ["c", "x"], Rules.copies) }), let last = job.steps.lastIndex(where: { uses($0, ["v"], Rules.pastes) }), last >= first,
              !job.steps[(last + 1)...].contains(where: { uses($0, ["c", "x"], Rules.copies) }) else { return nil }
        return (first, last)
    }
}
