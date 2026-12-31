import Foundation

private func one(_ kids: [N], id: String = "x.z", name: String = "Z") -> (FakeMac, FakeApp) { let a = FakeApp(id, name, N("Window", name, kids).at(0, 0, 500, 500)); return (FakeMac(a), a) }
/// Calls that follow each other in the same tool, which remembers.
private func call(_ mac: FakeMac, _ memory: Memory, _ step: [String: Any], app: String = "Z") -> (text: String, failed: Bool) {
    do { return Act(mac, memory).run(try Job(["app": app, "steps": [step]])) } catch { return ("NOTHING DONE: " + (error as! Stop).why, true) }
}
private let song = "Play Crying in the Club - Camila Cabello"
/// A page of results with the same song twice, and six links with its name.
private func page() -> (FakeMac, one: N, two: N) {
    let a = N("Button", song), b = N("Button", song), links = (0..<5).map { _ in N("Link", "Crying in the Club", [N("StaticText", "Crying in the Club")]) }
    let (m, _) = one([N("RadioButton", "Songs"), N("Link", "Crying in the Club", [a]), N("Group", "\(song) \(song) Crying in the Club Song Camila Cabello", [b, N("StaticText", "Song")])] + links)
    return (m, a, b)
}

func numberTests() {
    // What really stopped on 27 and 28 December
    do { let (m, a, b) = page(), k = Memory(), r = call(m, k, ["press": song]); stops("a song that is there twice", r, "#2 button"); check("nothing yet", a.pressed + b.pressed == 0)
        works("the second one", call(m, k, ["press": "#2"]), a.pressed == 0 && b.pressed == 1); stops("only once", call(m, k, ["press": "#2"]), "only counts in the call right after"); check("still once", b.pressed == 1) }
    do { let (m, a, b) = page(), k = Memory(); _ = call(m, k, ["press": song, "how": "click"]); works("the first one", call(m, k, ["press": "#1"]), a.pressed == 1 && b.pressed == 0) }
    do { let name = "Friends (group), 4 Members", a = N("Button", name), b = N("Link", name), (m, _) = one([N("Group", name + " Friends", [a]), N("Group", name + " Friends 4", [b])]), k = Memory()
        stops("a chat as button and as link", call(m, k, ["press": name]), "#1 button"); works("its button", call(m, k, ["press": "#1"]), a.pressed == 1 && b.pressed == 0) }
    for place in ["link \"Crying in the Club\"", "Crying in the Club"] { let (m, a, b) = page(); works("of six places, the one that has it: \(place)", call(m, Memory(), ["press": song, "in": place]), a.pressed == 1 && b.pressed == 0) }
    for place in ["group \"\(song) Play Crying in the Club - Camila Cabell...\""] { let (m, a, b) = page(); works("its part, cut as the answers cut it", call(m, Memory(), ["press": song, "in": place]), a.pressed == 0 && b.pressed == 1) }
    do { let (m, a, b) = page(), k = Memory(); stops("not in there, but elsewhere", call(m, k, ["press": song, "in": "Songs"]), "is not in \"Songs\"."); works("then by number", call(m, k, ["press": "#2"]), a.pressed == 0 && b.pressed == 1) }

    // A number never means the neighbour
    func rows() -> (FakeMac, FakeApp, [N], N) { let all = ["Abba", "Queen", "Toto"].map { N("Row", nil, [N("StaticText", $0), N("Button", "Play")]) }, list = N("List", nil, all), (m, a) = one([list]); return (m, a, all, list) }
    func pressed(_ all: [N]) -> [Int] { all.map { $0.kids[1].pressed } }
    do { let (m, _, all, _) = rows(), k = Memory(); stops("three rows", call(m, k, ["press": "Play"]), "#3 button"); works("the row it stood in", call(m, k, ["press": "#2"]), pressed(all) == [0, 1, 0]) }
    do { let (m, _, all, _) = rows(), k = Memory(); _ = call(m, k, ["press": "Play"]); for (r, name) in zip(all, ["Queen", "Toto", "Abba"]) { r.kids[0].facts.names = [name] }  // the same rows, used again for other songs
        stops("sorted anew, the rows are used again", call(m, k, ["press": "#2"]), "has changed or is gone"); check("no neighbour", pressed(all) == [0, 0, 0]) }
    do { let (m, _, all, list) = rows(), k = Memory(); _ = call(m, k, ["press": "Play"]); list.kids.swapAt(0, 1); stops("sorted anew, the rows have moved", call(m, k, ["press": "#1"]), "has changed or is gone"); check("no neighbour either", pressed(all) == [0, 0, 0]) }
    do { let (m, a, all, _) = rows(), k = Memory(); _ = call(m, k, ["press": "Play"]); let (_, _, new, list) = rows(); a.wins[0].kids = []; a.wins[0].add(list); stops("a new page that looks the same", call(m, k, ["press": "#2"]), "has changed or is gone"); check("nor there", pressed(all + new) == [0, 0, 0, 0, 0, 0]) }
    do { let (m, _, all, _) = rows(), k = Memory(); _ = call(m, k, ["press": "Play"]); all[1].kids[1].facts.names = ["Delete"]; stops("it is called otherwise now", call(m, k, ["press": "#2"]), "has changed or is gone"); check("not that", pressed(all) == [0, 0, 0]) }
    do { let (m, _, all, _) = rows(), k = Memory(); _ = call(m, k, ["press": "Play"]); _ = Act(m, k).run(try! Job(["app": "Z", "steps": [[String: Any]]()])); stops("not after another call", call(m, k, ["press": "#2"]), "only counts in the call right after"); check("none", pressed(all) == [0, 0, 0]) }
    do { let (m, _, all, _) = rows(), k = Memory(), b = N("Button", "Other"); m.apps.append(FakeApp("x.y", "Y", N("Window", "Y", [b]))); _ = call(m, k, ["press": "Play"]); stops("not in another app", call(m, k, ["press": "#1"], app: "Y"), "only counts in the call right after"); check("none there", b.pressed == 0 && pressed(all) == [0, 0, 0]) }
    do { let two = N("Button", "2"), (m, _) = one([two, N("Button", "Play")]); stops("the tool was started anew: never the button 2", call(m, Memory(), ["press": "#2"]), "only counts in the call right after"); check("2 is not pressed", two.pressed == 0); works("a 2 by its name", call(m, Memory(), ["press": "2"]), two.pressed == 1) }
    do { let (m, _) = one([N("Button", "Play"), N("Button", "Play")]), r = call(m, Memory(), ["press": "Play"]); check("nothing around them tells which is which: no numbers", r.failed && r.text.contains("These fit:\nbutton"), r.text) }

    // Something that is really called so
    do { let real = N("Button", "#2"), (m, _) = one([real, N("Button", "3")]); works("a button #2", call(m, Memory(), ["press": "#2"]), real.pressed == 1) }
    do { let (m, a, all, _) = rows(), real = N("Button", "#2"), k = Memory(); a.wins[0].add(real); let r = call(m, k, ["press": "Play"]); check("then the answer gives no numbers", r.failed && r.text.contains("These fit:\nbutton"), r.text); works("and #2 is that button", call(m, k, ["press": "#2"]), real.pressed == 1 && pressed(all) == [0, 0, 0]) }
    do { let (m, a, all, _) = rows(), real = N("Button", "#2"), k = Memory(); _ = call(m, k, ["press": "Play"]); a.wins[0].add(real); stops("it came in between: both could be meant", call(m, k, ["press": "#2"]), "also in the name"); check("neither", real.pressed == 0 && pressed(all) == [0, 0, 0]); works("in the call after that, its name counts", call(m, k, ["press": "#2"]), real.pressed == 1) }

    // Names with a number in them, as on GitHub
    do { let a = N("Link", "Fix login #123"), b = N("Button", "123"), (m, _) = one([a]); works("a part of a name", call(m, Memory(), ["press": "#123"]), a.pressed == 1); let (n, _) = one([b]); stops("but not a plain 123", call(n, Memory(), ["press": "#123"]), "\"#123\""); check("123 is not pressed", b.pressed == 0) }
    do { let a = N("Link", "#12"), b = N("Link", "#12"), (m, _) = one([N("Group", "Open", [a]), N("Group", "Closed", [b])]); works("in counts for it too", call(m, Memory(), ["press": "#12", "in": "Closed"]), a.pressed == 0 && b.pressed == 1) }
    do { let a = N("Link", "#12"), (m, w) = one([]); m.after(2.5) { w.wins[0].add(a) }; works("and it gets the usual time", call(m, Memory(), ["press": "#12"]), a.pressed == 1) }
    do { let (m, a, all, _) = rows(), k = Memory(); a.wins[0].add(N("Link", "Fix login #2")); let r = call(m, k, ["press": "Play"]); check("a name with one of the numbers in it: no numbers", r.failed && !r.text.contains("#1 button"), r.text); _ = all }
    // In Finder the name is the text of a field
    do { let bin = N("TextField", nil, value: "Trash").at(10, 60, 50, 20), file = N("TextField", nil, value: "one.txt").at(10, 20, 50, 20), (m, a) = one([N("List", "Files", [file, bin])]), k = Memory(); let r = call(m, k, ["press": "Trash", "in": "Desktop"]); check("a label that sounds like deleting gets no number", r.failed && !r.text.contains("#1 "), r.text); let d = call(m, k, ["drag": "one.txt", "to": "#1"]); check("and nothing is dropped there", d.failed && a.drags.isEmpty, d.text) }

    // Buying and deleting: a number is never enough, with the effect or without
    for (name, effect) in [("Delete", "delete"), ("Buy now", "buy")] {
        for with in [true, false] {
            let all = ["Abba", "Queen"].map { N("Row", nil, [N("StaticText", $0), N("Button", name)]) }, (m, _) = one([N("Heading", "Queen")] + all), k = Memory()
            var step: [String: Any] = ["press": name]; if with { step["effect"] = effect }
            let first = call(m, k, step); check("\(name) gets no numbers", first.failed && !first.text.contains("#1"), first.text)
            step["press"] = "#2"; let r = call(m, k, step); check("\(name) by number, effect \(with)", r.failed && pressed(all) == [0, 0], r.text)
        }
    }
    do { let all = ["Abba", "Queen"].map { N("Row", nil, [N("StaticText", $0), N("Button", "Send")]) }, (m, _) = one([N("Heading", "Queen")] + all), k = Memory(); _ = call(m, k, ["press": "Send"]); works("one of two Send, by number", call(m, k, ["press": "#2"]), pressed(all) == [0, 1]) }
    do { let (m, _, all, _) = rows(), k = Memory(); _ = call(m, k, ["press": "Play"]); let r = call(m, k, ["press": "#2", "effect": "delete"]); check("nor with an effect that comes later", r.failed && pressed(all) == [0, 0, 0], r.text) }
    do { let name = "Book Club, 4 Members", a = N("Button", name), b = N("Link", name), (m, _) = one([N("Group", name + " Book", [a]), N("Group", name + " Book 4", [b])]), k = Memory(), r = call(m, k, ["press": name, "effect": "none"])
        check("sounds like buying: no numbers either", r.failed && !r.text.contains("#1"), r.text); works("but its name and place", call(m, k, ["press": name, "in": name + " Book 4", "effect": "none"]), b.pressed == 1 && a.pressed == 0) }
    do { let all = (0..<2).map { _ in N("Group", "Song", [N("Button", "Delete")]) }; all[0].kids = []; all[0].kids = [N("StaticText", "x")]; let b = all[1].kids[0], (m, _) = one(all); stops("deleting needs one place", call(m, Memory(), ["press": "Delete", "in": "Song", "effect": "delete"]), "the whole name is needed"); check("not deleted", b.pressed == 0) }
    do { let b = N("Button", "Delete"), (m, _) = one([N("Group", "Old songs of Abba", [b])]); stops("and the right place", call(m, Memory(), ["press": "Delete", "in": "Old songs", "effect": "delete"]), "is not in"); check("not deleted either", b.pressed == 0) }
    do { let all = ["A", "B"].map { N("Row", nil, [N("StaticText", $0), N("Button", "Allow")]) }, (m, _) = one([N("StaticText", "Z would like to use the camera")] + all), k = Memory(); _ = call(m, k, ["press": "Allow"]); let r = call(m, k, ["press": "#1", "effect": "none"]); check("never a permission", r.failed && pressed(all) == [0, 0], r.text) }

    // in: what worked before finds the same as before
    do { let near = N("Button", "Play"), right = N("Button", "Play"), (m, a) = one([N("Group", "Daft Punk Radio", [near])]); m.after(1) { a.wins[0].add(N("Group", "Daft Punk", [right])) }; works("the whole name is still coming", call(m, Memory(), ["press": "Play", "in": "Daft Punk"]), near.pressed == 0 && right.pressed == 1) }
    do { let a = N("Button", "Play"), b = N("Button", "Play"), (m, _) = one([N("Group", "Daft Punk Radio", [a]), N("Group", "Daft Punk Live", [b])]); stops("a beginning that leaves two", call(m, Memory(), ["press": "Play", "in": "Daft Punk"]), "is not in \"Daft Punk\""); check("neither of them", a.pressed + b.pressed == 0) }
    do { let a = N("Button", "Play"), (m, _) = one([N("Group", "Daft Punk Radio", [a])]), k = Memory(); stops("a longer name is another place", call(m, k, ["press": "Play", "in": "Daft Punk"]), "is not in \"Daft Punk\""); check("the neighbour is not pressed", a.pressed == 0); works("but it can be meant, with its number", call(m, k, ["press": "#1"]), a.pressed == 1) }
    do { let a = N("Button", "Play"), (m, _) = one([N("Group", "Daft Punk Radio", [a])]); stops("one word neither", call(m, Memory(), ["press": "Play", "in": "Daft"]), "is not in"); check("not pressed", a.pressed == 0) }
    check("no number is learned", Recipes.shape(["app": "Z", "steps": [["press": "#2"], ["press": "Shuffle"]], "done_when": "Pause"]) == nil)
}
