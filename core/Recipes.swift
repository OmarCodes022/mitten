import CryptoKit
import Foundation

/// Jobs that have worked, kept by themselves, so that the same thing needs one call the next time instead of a search. Nothing is known in advance:
/// everybody has other apps. It costs no turn of the model, and only the moment it takes to write a small file. Only with --learn, in a file that the host names.
final class Recipes {
    /// job is empty until it has worked twice. Before that only a fingerprint is kept, since a name in it may be nobody's business, and what is done
    /// once is no habit.
    struct Recipe: Codable, Equatable { var app: String, name: String, job: String, mark: String, worked: Int, failed: Int, last: Double }
    private let file: URL
    private(set) var all: [Recipe] = []
    static let perApp = 6, most = 60

    init(_ path: String) {
        file = URL(fileURLWithPath: path)
        load()
    }
    private func load() { if let data = try? Data(contentsOf: file), let old = try? JSONDecoder().decode([Recipe].self, from: data) { all = old.filter { $0.job.isEmpty || Self.isWhole($0.job) } } }
    private static func isWhole(_ job: String) -> Bool {
        guard var input = (try? JSONSerialization.jsonObject(with: Data(job.utf8))) as? [String: Any] else { return false }
        input["app"] = ""
        return shape(input) != nil
    }

    /// input: what the model has sent. The app: which one it was in the end.
    func note(_ input: [String: Any], _ app: (id: String, name: String), failed: Bool, now: Double = Date.now.timeIntervalSince1970) {
        guard let job = Self.shape(input) else { return }
        load()  // the host may have taken something out
        let mark = SHA256.hash(data: Data((app.id + job).utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        if let i = all.firstIndex(where: { $0.app == app.id && $0.mark == mark }) {
            if failed { all[i].failed += 1; if all[i].failed >= 2 { all.remove(at: i) } }  // the app looks different now
            else { all[i].worked += 1; all[i].job = job; all[i].failed = 0; all[i].last = now }
        } else if failed { return } else { all.append(Recipe(app: app.id, name: app.name, job: "", mark: mark, worked: 1, failed: 0, last: now)) }
        // The ones used most and last stay.
        let better: (Recipe, Recipe) -> Bool = { ($0.worked, $0.last) > ($1.worked, $1.last) }, newest = all.max { $0.last < $1.last }
        for id in Set(all.map(\.app)) {
            let own = all.filter { $0.app == id }.sorted(by: better)
            if own.count > Self.perApp { let gone = own.dropFirst(Self.perApp - 1).filter { $0 != newest }; all.removeAll { gone.contains($0) } }
        }
        if all.count > Self.most { all = Array(all.sorted(by: better).prefix(Self.most)) }
        guard let data = try? JSONEncoder().encode(all) else { return }
        try? data.write(to: file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    /// For somebody who looks at an app: what has worked in it.
    func known(_ app: String) -> [String] { all.filter { $0.app == app && !$0.job.isEmpty }.sorted { ($0.worked, $0.last) > ($1.worked, $1.last) }.prefix(3).map(\.job) }

    /// The job without what was only said this time. nil when it is not worth keeping, or nobody's business.
    static func shape(_ input: [String: Any]) -> String? {
        guard let steps = input["steps"] as? [[String: Any]], let last = steps.last, steps.count <= 12, input["app"] != nil else { return nil }
        // One step is worth it when it took a search to find where. One that ends with waiting has not done anything yet.
        guard input["done_when"] != nil ? steps.count > 1 || last["in"] != nil : steps.count > 1 && last["wait"] == nil else { return nil }
        let known: Set = ["press", "menu", "set", "to", "type", "into", "key", "in", "when", "over", "scroll", "times", "wait", "gone", "seconds", "how", "effect", "icon", "action", "right_press", "window", "collect"]
        var texts: [String] = []
        for s in steps {
            guard !s.values.contains(where: { ($0 as? String).map(Fit.isNumber) ?? false }) else { return nil }  // a number of one answer means nothing later
            guard s.keys.allSatisfy(known.contains), s["effect"] == nil || s["effect"] as? String == "none" else { return nil }  // no sending, buying, deleting, files or places
            if let into = s["into"] as? String, words(into).contains(where: Rules.message.contains) { return nil }  // what somebody writes to others
            if let t = s["type"] as? String, !texts.contains(t) { texts.append(t) }
        }
        let names = texts.indices.map { $0 == 0 ? "$text" : "$text\($0 + 1)" }
        func clean(_ any: Any) -> Any {
            if let t = any as? String {
                if let i = texts.firstIndex(of: t) { return names[i] }
                // The words may stand in a longer name, like a song.
                for (i, x) in texts.enumerated() where x.count > 2 && match(t, x) != nil { return names[i] }
                return t
            }
            return (any as? [Any])?.map(clean) ?? any
        }
        var out: [String: Any] = ["steps": steps.map { $0.mapValues(clean) }]
        if let done = input["done_when"] { out["done_when"] = clean(done) }
        guard let data = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys, .withoutEscapingSlashes]), data.count < 1_200 else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}
