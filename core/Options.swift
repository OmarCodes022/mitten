import Foundation

/// What the program was started with. What is not understood ends it, so that a slip in a closed app does not go unnoticed.
enum Options {
    static let usage = "usage: mitten [--pictures] [--learn <file>] [--hold-while <file>] [--closed <bundle id>] ..."
    /// The host says that the user has agreed to pictures of windows, so macOS does not ask.
    nonisolated(unsafe) static var pictures = false
    /// Where jobs that worked are kept.
    nonisolated(unsafe) static var recipes: Recipes?

    /// The user is saying something to the host, maybe "no, wait". As long as its file is there, and not older than a minute: a host that is gone holds nothing up.
    nonisolated(unsafe) static var isTalkedTo: () -> Bool = { false }

    /// The ids of the apps that the host wants closed as well. It can only add to the list, never take from it.
    static func closed(_ arguments: [String]) throws -> [String] {
        var ids: [String] = [], rest = arguments[...]
        while let word = rest.popFirst() {
            if word == "--pictures" { pictures = true; continue }
            if word == "--learn" { guard let path = rest.popFirst(), path.hasPrefix("/") else { throw Stop(why: "--learn needs a whole path") }; recipes = Recipes(path); continue }
            if word == "--hold-while" {
                guard let path = rest.popFirst(), path.hasPrefix("/") else { throw Stop(why: "--hold-while needs a whole path") }
                isTalkedTo = { ((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date).map { -$0.timeIntervalSinceNow < 60 } ?? false }
                continue
            }
            guard word == "--closed" else { throw Stop(why: "\"\(short(word))\" is not known") }
            guard let id = rest.popFirst(), id.range(of: "^[A-Za-z0-9][A-Za-z0-9.-]*$", options: .regularExpression) != nil else { throw Stop(why: "--closed needs a bundle id") }
            ids.append(id.lowercased())
        }
        return ids
    }
}
