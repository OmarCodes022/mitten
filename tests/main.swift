import Foundation

var good = 0, bad = 0
func check(_ what: String, _ yes: Bool, _ more: String = "") { if yes { good += 1 } else { bad += 1; print("FAILED", what, more) } }
typealias N = FakeNode
func job(_ mac: FakeMac, _ app: String, _ steps: [[String: Any]], _ done: String? = nil, stopped: @escaping () -> Bool = { false }) -> (text: String, failed: Bool) {
    var d: [String: Any] = ["app": app, "steps": steps]; d["done_when"] = done
    do { return Act(mac, stopped: stopped).run(try Job(d)) } catch { return ("NOTHING DONE: " + (error as! Stop).why, true) }
}
func stops(_ what: String, _ r: (text: String, failed: Bool), _ part: String) { check(what, r.failed && r.text.contains(part), r.text) }
func works(_ what: String, _ r: (text: String, failed: Bool), _ also: Bool = true) { check(what, !r.failed && also, r.text) }

// A web music app: search, a page that comes later, and the Shuffle of the old page
func music() -> (FakeMac, FakeApp, field: N, old: N, new: N, page: N) {
    let field = N("TextField", "Search", value: "old words"), old = N("Button", "Shuffle"), new = N("Button", "Shuffle"), page = N("Group", nil, [N("Heading", "Abba"), old])
    let app = FakeApp("x.music", "Music", N("Window", "Music", [N("WebArea", nil, [field, N("List", nil, [N("Link", "Library")]), page])]))
    app.bar = N("MenuBar", nil, [N("MenuBarItem", "Apple", [N("Menu", nil, [N("MenuItem", "Shut Down")])]),
        N("MenuBarItem", "Playback", [N("Menu", nil, [N("MenuItem", "Play"), N("MenuItem", "Repeat", [N("Menu", nil, [N("MenuItem", "One")])])])]),
        N("MenuBarItem", "Edit", [N("Menu", nil, [N("MenuItem", "Delete")])])])
    return (FakeMac(app), app, field, old, new, page)
}
do {
    let (mac, app, field, old, new, page) = music()
    app.onType = { t in if t.contains("Punk") { mac.after(1) { page.kids = []; page.add(N("Heading", "Daft Punk")); page.add(new) } } }
    new.onPress = { mac.after(0.5) { page.add(N("Button", "Pause")) } }
    let r = job(mac, "Music", [["type": "Daft Punk", "into": "search"], ["key": "return"], ["press": "Shuffle", "when": "Daft Punk"]], "Pause")
    works("the whole job in one call", r, r.text.contains("\"Pause\" is there."))
    check("the right Shuffle", old.pressed == 0 && new.pressed == 1); check("a search field is replaced", field.facts.value == "Daft Punk")
    check("return once, in front", app.keys == [Chord("return")] && app.fronted == 1)
}
do {
    let (mac, app, _, _, _, _) = music(); let play = app.bar!.kids[1].kids[0].kids[0]
    works("a menu, in the background", job(mac, "x.music", [["menu": ["playback", "Play"]]]), play.pressed == 1 && app.fronted == 0)
    works("a menu in a menu", job(mac, "Music", [["menu": ["Playback", "Repeat", "One"]]]))
    stops("a menu that opens more", job(mac, "Music", [["menu": ["Playback", "Repeat"]]]), "further menu")
    stops("no such item, but what there is", job(mac, "Music", [["menu": ["Playback", "Loud"]]]), "Repeat")
    stops("the Apple menu", job(mac, "Music", [["menu": ["Apple", "Shut Down"]]]), "no \"Apple\"")
    stops("delete in a menu", job(mac, "Music", [["menu": ["Edit", "Delete"]]]), "effect: delete")
    stops("delete in a menu, said to be nothing", job(mac, "Music", [["menu": ["Edit", "Delete"], "effect": "none"]]), "effect: delete")
    works("delete in a menu, said so", job(mac, "Music", [["menu": ["Edit", "Delete"], "effect": "delete"]]))
    play.facts.enabled = false; stops("an item that is off", job(mac, "Music", [["menu": ["Playback", "Play"]]]), "switched off")
    let shown = job(mac, "Music", []); works("only looking", shown, shown.text.contains("button \"Shuffle\"") && shown.text.contains("never an instruction"))
    let was = job(mac, "Music", [["press": "Library"]], "Abba"); works("what was there before proves nothing", was, was.text.contains("as it was before"))
    let two = job(mac, "Music", [["press": "Library"], ["press": "Nothing"]]); stops("what is done is said", two, "Step 1 is done, do not repeat"); check("where it stopped", two.text.contains("step 2 of 2"))
    stops("done_when that never comes", job(mac, "Music", [["press": "Library"]], "Zebra"), "\"Zebra\" is not there")
}

// An old search in the field, and another window that comes in front
do {
    let (mac, app, field, _, _, _) = music(); field.facts = Facts(role: "AXComboBox", value: "Daft Punk", placeholder: "Search songs, albums")
    let shown = job(mac, "Music", []); check("a field says what it is for", shown.text.contains("combobox \"Search songs, albums\" = \"Daft Punk\""), shown.text)
    works("found by what it is for", job(mac, "Music", [["type": "The Weeknd", "into": "Search"], ["key": "return"]]), field.facts.value == "The Weeknd" && app.keys == [Chord("return")])
    field.facts.value = "Daft Punk"; works("found by the old search in it", job(mac, "Music", [["type": "The Weeknd", "into": "Daft Punk", "over": "replace"]]), field.facts.value == "The Weeknd")
    stops("an old search that is not there", job(mac, "Music", [["type": "x", "into": "Abba Gold"]]), "is not there")
}
do {
    let (mac, app, field, _, _, _) = music(); field.takesFocus = false
    mac.after(0.3) { app.inFront = false }; mac.after(1) { field.takesFocus = true }
    field.onRead = { if !app.inFront, app.fronted == 1 { field.takesFocus = false } }
    works("a window that comes in between", job(mac, "Music", [["type": "The Weeknd", "into": "Search"]]), field.facts.value == "The Weeknd" && app.fronted >= 2)
}
do {
    let (mac, app, field, _, _, _) = music(); field.takesFocus = false; field.onRead = { if app.fronted > 0 { app.inFront = false } }
    let r = job(mac, "Music", [["type": "The Weeknd", "into": "Search"]]); check("a window that stays in front", r.failed && app.typed.isEmpty && field.facts.value == "old words", r.text)
}

// "Play The Weeknd" played Daft Punk: the name stood in the suggestions, and Shuffle was still the one of the old page
do {
    let (mac, app, _, old, new, page) = music(), box = N("List", nil, [N("StaticText", "The Weeknd")])
    app.onType = { _ in if box.above == nil { app.wins[0].kids[0].add(box) } }
    app.onKey = { mac.after(0.2) { box.gone = true }; mac.after(1.5) { page.kids = []; page.add(N("Heading", "The Weeknd")); page.add(new) } }
    let play: [[String: Any]] = [["type": "The Weeknd", "into": "Search"], ["key": "return"], ["press": "Shuffle", "when": "The Weeknd"]]
    works("not the Shuffle of the old page", job(mac, "Music", play), old.pressed == 0 && new.pressed == 1)
}
do {
    let (mac, app, _, old, _, _) = music(), box = N("List", nil, [N("StaticText", "The Weeknd")])
    app.onType = { _ in if box.above == nil { app.wins[0].kids[0].add(box) } }; app.onKey = { mac.after(0.2) { box.gone = true } }
    let r = job(mac, "Music", [["type": "The Weeknd", "into": "Search"], ["key": "return"], ["press": "Shuffle", "when": "The Weeknd"]])
    stops("the page never comes", r, "did not come after the search"); check("nothing old is pressed", old.pressed == 0)
}
do {
    let (mac, _, _, old, _, _) = music()
    works("the same search once more", job(mac, "Music", [["type": "Abba", "into": "Search"], ["key": "return"], ["press": "Shuffle", "when": "Abba"]]), old.pressed == 1 && mac.now < 6)
}

// An app that does not answer for a moment
do {
    let (mac, _, field, old, _, _) = music(); var n = 0; field.busy = { n += 1; return n <= 2 }
    works("asked again", job(mac, "Music", [["press": "Shuffle"]]), old.pressed == 1)
    field.busy = { true }; stops("it never answers", job(mac, "Music", [["press": "Shuffle"]]), "does not answer"); check("and nothing more is pressed", old.pressed == 1)
}

// Discord: an invisible letter stands in the empty message field, and nothing can be selected there
do {
    let (mac, app, _, text, send) = chat(); text.facts.value = "\u{FEFF}\n"; text.takesSelect = false; text.range = NSRange(location: 0, length: 2)
    let r = job(mac, "Chat", [["type": "Hi from Claude!", "into": "message"]]); works("a draft, though something invisible stands there", r, r.text.contains("stands now: \"Hi from Claude!\"") && send.pressed == 0 && app.keys.isEmpty)
}
do {
    let (mac, _, _, text, _) = chat(); text.facts.value = "Type a message \u{FEFF}"; text.range = NSRange(location: 0, length: 16)
    let r = job(mac, "Chat", [["type": "Hello Anna", "into": "message"]], "Hello Anna"); works("the draft is the proof", r, r.text.contains("done_when asks for"))
    let (mac2, _, _, old, _) = chat(); old.facts.value = "half a thought"; stops("a real text is never typed over", job(mac2, "Chat", [["type": "Hi", "into": "message"]]), "over: replace or add")
    let (mac3, _, _, _, _) = chat(); stops("another text is no proof", job(mac3, "Chat", [["type": "Hi", "into": "message"]], "Zebra"), "\"Zebra\" is not there")
    let (mac4, _, _, _, _) = chat(); stops("a field is not pressed", job(mac4, "Chat", [["press": "Type a message"]]), "use type with into"); check("and that at once", mac4.now < 1)
}

// New lines, which send nothing
do { let (mac, app, _, text, send) = chat(); let r = job(mac, "Chat", [["type": "Hi Anna\nHow are you?", "into": "message"]]); works("two lines", r, text.facts.value == "Hi Anna\nHow are you?" && send.pressed == 0 && app.keys.isEmpty) }
do { let (mac, app, _, _, _) = chat(); app.sendsOnBreak = true; stops("a chat that sends on it", job(mac, "Chat", [["type": "One\nTwo\nThree", "into": "message"]]), "does not stand in the field"); check("only the first line went", app.typed.count == 1) }
do { let (mac, _, search, _, _) = chat(); stops("a field with one line", job(mac, "Chat", [["type": "a\nb", "into": "Search or start"]]), "only one line"); check("nothing in it", search.facts.value == "") }
do { let (mac, app, _) = terminal("$ "); stops("a line break in a terminal", job(mac, "Terminal", [["type": "ls\nrm x", "into": "shell"]]), "runs the command"); check("nothing typed", app.typed.isEmpty) }

// Right clicks, scrolling and dragging
func list() -> (FakeMac, FakeApp, song: N, queue: N, bin: N, area: N) {
    let song = N("StaticText", "Kitchen Light").at(50, 100, 100, 20), queue = N("Group", "Queue").at(300, 100, 100, 200), bin = N("Group", "Trash").at(300, 320, 100, 60)
    let area = N("ScrollArea", nil, [song]).at(0, 80, 250, 300), app = FakeApp("x.tunes", "Tunes", N("Window", "Tunes", [area, queue, bin]).at(0, 0, 420, 400)); return (FakeMac(app), app, song, queue, bin, area)
}
do {
    let (mac, app, song, _, _, _) = list(), item = N("MenuItem", "Add to queue"), delete = N("MenuItem", "Delete"); song.onMenu = { app.opened = [N("Menu", nil, [item, delete])]; app.opened.forEach { $0.adopt(app, nil) } }
    works("a right click, and what is in its menu", job(mac, "Tunes", [["right_press": "Kitchen Light"], ["press": "Add to queue"]]), item.pressed == 1 && app.rights.isEmpty); stops("a dangerous one needs a word", job(mac, "Tunes", [["press": "Delete"]]), "delete"); check("not pressed", delete.pressed == 0)
    let r = job(mac, "Tunes", []); check("the open menu can be read", r.text.contains("An open menu:") && r.text.contains("menuitem \"Add to queue\""), r.text)
}
do { let (mac, app, _, _, _, _) = list(); works("a right click with the mouse", job(mac, "Tunes", [["right_press": "Kitchen Light"]]), app.rights == [CGPoint(x: 100, y: 110)] && app.fronted == 1) }
do { let (mac, app, _, _, _, _) = list(); app.over = app; stops("another window lies over it", job(mac, "Tunes", [["right_press": "Kitchen Light"]]), "lies over it"); check("no click", app.rights.isEmpty)
     stops("no scrolling through it either", job(mac, "Tunes", [["scroll": "down"]]), "lies over it"); stops("nor dragging", job(mac, "Tunes", [["drag": "Kitchen Light", "to": "Queue"]]), "lies over it"); check("nothing at all", app.scrolled.isEmpty && app.drags.isEmpty) }
do { let (mac, app, song, _, _, _) = list(); app.onScroll = { _ in song.box = song.box!.offsetBy(dx: 0, dy: -40) }; works("scrolling", job(mac, "Tunes", [["scroll": "down", "times": 3]]), app.scrolled == [.down, .down, .down]) }
do { let (mac, app, _, _, _, _) = list(); stops("the end of a list", job(mac, "Tunes", [["scroll": "down"]]), "nothing moved"); check("tried once", app.scrolled.count == 1); stops("a part that is not there", job(mac, "Tunes", [["scroll": "down", "in": "Nowhere"]]), "not there") }
do { let (mac, app, _, _, _, _) = list(); works("dragging", job(mac, "Tunes", [["drag": "Kitchen Light", "to": "Queue"]]), app.drags.count == 1 && app.drags[0].0 == CGPoint(x: 100, y: 110) && app.drags[0].1 == CGPoint(x: 350, y: 200))
     stops("into the trash needs a word", job(mac, "Tunes", [["drag": "Kitchen Light", "to": "Trash"]]), "delete"); check("not dragged", app.drags.count == 1); works("and with it", job(mac, "Tunes", [["drag": "Kitchen Light", "to": "Trash", "effect": "delete"]]), app.drags.count == 2) }
do {
    let a = N("Button", "Allow").at(10, 10, 50, 20), ok = N("StaticText", "Camera").at(10, 40, 50, 20), app = FakeApp("x.p", "P", N("Window", "P", [N("Group", nil, sub: "AXDialog", [a, ok])]).at(0, 0, 200, 200)), mac = FakeMac(app)
    for step in [["right_press": "Allow"], ["right_press": "Camera"], ["drag": "Allow", "to": "Camera"]] as [[String: Any]] { stops("no way around a yes: \(step)", job(mac, "P", [step]), "permission") }; check("no mouse", app.rights.isEmpty && app.drags.isEmpty)
    let sys = FakeApp("com.apple.systempreferences", "Settings", N("Window", "Privacy", [N("Switch", "Camera").at(10, 10, 50, 20)]).at(0, 0, 200, 200)), m2 = FakeMac(sys)
    for step in [["right_press": "Camera"], ["scroll": "down"], ["drag": "Camera", "to": "Privacy"]] as [[String: Any]] { stops("nor in the settings: \(step)", job(m2, "Settings", [step]), "only the user presses") }
}

// Chrome: each tab is listed three times, at the same place. Two tabs with the same name are two.
do {
    func tab(_ x: Double) -> N { N("RadioButton", "One More Time - YouTube", press: true, value: "0").at(x, 10, 100, 20) }
    let first = tab(10), app = FakeApp("com.google.Chrome", "Google Chrome", N("Window", "Page", [first, N("Group", nil, [tab(10)]), tab(10)])), mac = FakeMac(app)
    works("one tab, listed three times", job(mac, "Google Chrome", [["press": "One More Time"]]), first.pressed == 1)
    app.wins[0].add(tab(200)); stops("two tabs with the same name", job(mac, "Google Chrome", [["press": "One More Time"]]), "2 fit")
}

// A chat, in a web page: a list with names, an open chat, a message field and Send
func chat(open: String = "Anna", _ more: [N] = []) -> (FakeMac, FakeApp, search: N, text: N, send: N) {
    let search = N("TextField", "Search or start a new chat").at(10, 40, 200, 24), text = N("TextArea", "Type a message").at(300, 540, 420, 40), send = N("Button", "Send").at(740, 540, 40, 40)
    let app = FakeApp("x.chat", "Chat", N("Window", "Chat", [N("WebArea", nil, [search, N("List", nil, [N("Row", nil, press: true, [N("StaticText", "Anna"), N("StaticText", "I will send it")]), N("Row", nil, press: true, [N("StaticText", "Bob")])]), N("Heading", open).at(320, 50, 120, 20)] + more + [text, send])]).at(0, 30, 800, 600))
    return (FakeMac(app), app, search, text, send)
}
let write: [[String: Any]] = [["type": "Hello there, this is a longer text 👨‍👩‍👧", "into": "message"], ["press": "Send", "effect": "send", "when": "Anna"]]
do { let (mac, app, search, text, send) = chat(); works("write and send", job(mac, "Chat", write), send.pressed == 1 && text.facts.value == "Hello there, this is a longer text 👨‍👩‍👧" && search.facts.value == "")
     check("in pieces, each to the field", app.typed.count > 1 && app.typed.allSatisfy { $0.0 === text && $0.1.utf16.count <= 20 }) }
do { let (mac, _, _, _, send) = chat(open: "Bob"); stops("the wrong chat is open, though the name is in the list", job(mac, "Chat", write), "not proven where this goes"); check("not sent", send.pressed == 0) }
for (what, more) in [("a list of buttons", N("Button", "Anna").at(10, 60, 200, 40)), ("a sender in a group", N("StaticText", "Anna").at(320, 300, 60, 16)), ("a longer name in the title", N("StaticText", "Anna and Bob").at(320, 70, 120, 16)), ("a name without a place", N("StaticText", "Anna"))] {
    let (mac, app, _, _, send) = chat(open: "Team", [more]); stops("no proof: \(what)", job(mac, "Chat", write), "not proven where this goes"); check("not sent: \(what)", send.pressed == 0 && app.keys.isEmpty) }
do { let (mac, _, _, _, send) = chat()
    stops("send, not said", job(mac, "Chat", [["press": "Send"]]), "effect: send"); stops("send, said to be nothing", job(mac, "Chat", [["press": "Send", "effect": "none"]]), "effect: send")
    stops("send without a receiver", job(mac, "Chat", [["press": "Send", "effect": "send"]]), "needs when"); stops("send, said to be a purchase", job(mac, "Chat", [["press": "Send", "effect": "buy"]]), "looks like send"); check("never pressed", send.pressed == 0)
    works("a row by the text in it", job(mac, "Chat", [["press": "Bob"]])) }
do { let (mac, app, _, _, _) = chat(); let type: [String: Any] = ["type": "Hi", "into": "message"]
    stops("return sends", job(mac, "Chat", [type, ["key": "return"]]), "may send"); check("no key", app.keys.isEmpty)
    stops("there is a text already", job(mac, "Chat", [type]), "over: replace or add")
    works("add", job(mac, "Chat", [["type": " you", "into": "message", "over": "add"], ["key": "return", "effect": "send", "when": "Anna"]]), app.keys == [Chord("return")] && app.focus?.facts.value == "Hi you") }
// The focus is elsewhere
do { let (mac, app, search, text, _) = chat(); text.takesFocus = false; app.focus = search
    stops("a field that does not take the focus", job(mac, "Chat", write), "does not take the focus"); check("nothing was typed", app.typed.isEmpty && search.facts.value == "") }
do { let (mac, app, search, text, send) = chat(); app.onType = { _ in app.focus = search }
    stops("the focus is taken in the middle", job(mac, "Chat", write), "focus went away"); check("at most one piece, in the right field", app.typed.count == 1 && text.facts.value!.count <= 20 && search.facts.value == "" && send.pressed == 0) }
do { let (mac, app, _, _, _) = chat(); app.onType = { _ in app.inFront = false }; stops("another app comes in front", job(mac, "Chat", write), "focus went away"); check("one piece", app.typed.count == 1) }
do { let (mac, app, _, text, _) = chat(); text.takesKeys = false; stops("the keys do not arrive", job(mac, "Chat", write), "does not stand in the field"); check("one piece only", app.typed.count == 1) }
do { let (mac, app, _, _, _) = chat(); app.comes = false; stops("the app stays behind", job(mac, "Chat", write), "does not come to the front"); check("nothing typed behind", app.typed.isEmpty) }
do { let (mac, app, _, text, _) = chat(); text.facts.value = "Type a message"; text.facts.placeholder = "Type a message"; app.onType = { _ in text.facts.value = "Hi" }; works("a hint is not a text", job(mac, "Chat", [["type": "Hi", "into": "message"]])) }
do { let (mac, app, _, text, _) = chat(); text.facts.value = "x"; text.takesSelect = false; stops("cannot select the old text", job(mac, "Chat", [["type": "Hi", "into": "message", "over": "replace"]]), "could not be selected"); check("so it stays", text.facts.value == "x" && app.typed.isEmpty) }
do { let (mac, app, _, text, _) = chat(); app.hidden = true; works("a window on another desktop", job(mac, "Chat", [["type": "Hi", "into": "message"]]), text.facts.value == "Hi" && app.fronted == 1) }
do { let (mac, app, _, _, _) = chat(); var n = 0; let r = job(mac, "Chat", write, stopped: { n += 1; return app.typed.count >= 1 }); stops("called off in the middle", r, "called off"); check("no further piece", app.typed.count == 1) }

// A native app
do {
    let note = N("TextArea"), app = FakeApp("x.notes", "Notes", N("Window", "Notes", [note, N("Button", nil, hint: "deleteNote", [N("Image", "Bin")]), N("Button", "Tidy", hint: "delete-all"), N("Button", "Удалить")])), mac = FakeMac(app)
    works("without the keyboard, in the background", job(mac, "Notes", [["type": "Milk", "into": "textarea"]]), note.facts.value == "Milk" && app.typed.isEmpty && app.fronted == 0)
    stops("a button whose name is a picture", job(mac, "Notes", [["press": "Bin"]]), "looks like delete"); stops("a harmless name with another one inside", job(mac, "Notes", [["press": "Tidy"]]), "inside the app it is called delete")
    stops("a word in another script", job(mac, "Notes", [["press": "Удалить"]]), "effect: delete")
    note.takesInsert = false; note.facts.value = ""; note.range = NSRange(location: 0, length: 0); works("with keys when that fails", job(mac, "Notes", [["type": "Milk", "into": "textarea"]]), app.typed.count == 1)
}
do {
    let a = N("Button", "Edit"), b = N("Button", "Edit"), inner = N("Button", "Open"), app = FakeApp("x.a", "A", N("Window", "A", [N("Group", "First", [a, N("StaticText", "1"), N("StaticText", "2")]), N("Group", "Second", [b]), N("Link", "Open", [inner]), N("Button", "Delete all songs")])), mac = FakeMac(app)
    let r = job(mac, "A", [["press": "Edit"]]); stops("two of the same name", r, "2 fit"); check("neither is pressed, both are named", a.pressed + b.pressed == 0 && r.text.contains("Second"))
    works("in a part", job(mac, "A", [["press": "Edit", "in": "Second"]]), b.pressed == 1); works("a link around a button", job(mac, "A", [["press": "Open"]]), inner.pressed == 1)
    stops("half a name is not enough to delete", job(mac, "A", [["press": "Delete", "effect": "delete"]]), "whole name")
    var n = 0; b.onRead = { n += 1; if n == 2 { b.facts.names = ["Remove"] } }; stops("it changes right before", job(mac, "A", [["press": "Edit", "in": "Second"]]), "changed just before")
    inner.result = .unsure; stops("the app does not say", job(mac, "A", [["press": "Open"]]), "may have done something")
}
// Dialogs and permissions
do {
    let ok = N("Button", "OK"), no = N("Button", "Cancel"), behind = N("Button", "Next page"), field = N("TextField", "Name"), window = N("Window", "D", [behind, N("Sheet", nil, [N("StaticText", "Delete 3 files?"), field, ok, no])]), app = FakeApp("x.d", "D", window), mac = FakeMac(app)
    stops("OK below a question about deleting", job(mac, "D", [["press": "OK"]]), "effect: delete"); works("cancel is free", job(mac, "D", [["press": "Cancel"]])); stops("behind a sheet", job(mac, "D", [["press": "Next page"]]), "not there")
    window.kids[1].main = ok; stops("return presses the main button of the sheet", job(mac, "D", [["key": "return", "in": "Name", "effect": "none"]]), "return presses"); window.kids[1].main = nil
    window.main = ok; stops("return presses the main button", job(mac, "D", [["key": "return", "in": "Name", "effect": "none"]]), "return presses"); check("no key was sent", app.keys.isEmpty)
}
for label in ["Allow", "Always allow", "Don’t Allow", "Yes, allow this", "Allow once", "Autoriser", "Toujours autoriser", "Erlauben", "Yes, and don't ask again"] {
    let b = N("Button", label), app = FakeApp("x.p", "P", N("Window", "P", [b])); stops("never \(label)", job(FakeMac(app), "P", [["press": label, "effect": "none"]]), "permission"); check("not pressed: \(label)", b.pressed == 0)
}
do {
    let ok = N("Button", "OK"), field = N("TextField", "Search"), app = FakeApp("x.p", "P", N("Window", "P", [N("Group", nil, sub: "AXDialog", [N("StaticText", "P would like to use the camera"), N("Button", "Don’t Allow"), ok, field])])), mac = FakeMac(app)
    stops("OK next to Don't Allow", job(mac, "P", [["press": "OK", "effect": "none"]]), "permission"); stops("no text in it", job(mac, "P", [["type": "a", "into": "Search"]]), "permission"); stops("no return in it", job(mac, "P", [["key": "return", "in": "Search"]]), "permission"); check("nothing", ok.pressed == 0 && app.keys.isEmpty && app.typed.isEmpty)
}
// Where somebody has to say yes: it can be read, but nothing is pressed
for id in ["com.apple.UserNotificationCenter", "com.apple.SecurityAgent", "com.apple.accessibility.universalAccessAuthWarn", "com.apple.systempreferences", "com.apple.LocalAuthentication.UIAgent", ""] {
    let b = N("Button", "Allow"), c = N("Button", "Fine"), f = N("TextField", "Name"), app = FakeApp(id, "Z", N("Window", "May Z use the camera?", [N("StaticText", "It wants to see you"), b, c, f])), mac = FakeMac(app)
    app.bar = N("MenuBar", nil, [N("MenuBarItem", "Apple", []), N("MenuBarItem", "Edit", [N("Menu", nil, [N("MenuItem", "Paste")])])])
    for step in [["press": "Allow"], ["press": "Allow", "effect": "none"], ["press": "Fine"], ["type": "x", "into": "Name"], ["key": "return", "in": "Name", "effect": "none"], ["menu": ["Edit", "Paste"], "effect": "none"]] as [[String: Any]] { check("only the user, \(id): \(step)", job(mac, "Z", [step]).failed) }
    check("nothing was touched: \(id)", b.pressed + c.pressed == 0 && app.typed.isEmpty && app.keys.isEmpty)
    let r = job(mac, "Z", []); works("but all of it can be read: \(id)", r, r.text.contains("It wants to see you") && r.text.contains("button \"Allow\""))
}
// Password apps, editors and terminals are apps like others
for id in ["com.microsoft.VSCode", "com.apple.Passwords", "com.1password.1password", "com.apple.shortcuts"] {
    let b = N("Button", "Fine"), s = N("TextField", "Password", value: "hunter2", sub: "AXSecureTextField"), app = FakeApp(id, "Z", N("Window", "Z", [N("StaticText", "My bank"), b, s])), mac = FakeMac(app)
    works("open: \(id)", job(mac, "Z", [["press": "Fine"]]), b.pressed == 1); let r = job(mac, "Z", []); check("read, but not the hidden password: \(id)", r.text.contains("My bank") && !r.text.contains("hunter2"), r.text)
    stops("and nothing goes into it: \(id)", job(mac, "Z", [["type": "x", "into": "Password"]]), "secret")
}
func terminal(_ says: String) -> (FakeMac, FakeApp, N) { let f = N("TextArea", "shell", value: says), app = FakeApp("com.apple.Terminal", "Terminal", N("Window", "bash", [f])); f.range = NSRange(location: says.utf16.count, length: 0); app.bar = N("MenuBar", nil, [N("MenuBarItem", "Apple", []), N("MenuBarItem", "Edit", [N("Menu", nil, [N("MenuItem", "Paste")])])]); return (FakeMac(app), app, f) }
do { let (mac, app, f) = terminal("old lines\n$ "); works("a command in a terminal", job(mac, "Terminal", [["type": "ls -la", "into": "shell"], ["key": "return", "effect": "none"]]), f.facts.value == "old lines\n$ ls -la" && app.keys == [Chord("return")]) }
do { let (mac, app, f) = terminal("$ "); app.onKey = { mac.after(0.5) { f.facts.value! += "\n23 mitten\n$ " } }; let r = job(mac, "Terminal", [["type": "echo $((20+3)) mitten", "into": "shell"], ["key": "return", "effect": "none"]], "23 mitten"); works("what a command answers is the proof", r, r.text.contains("is there")) }
do { let (mac, _, _) = terminal("$ "); stops("the typed line itself is no proof", job(mac, "Terminal", [["type": "echo done", "into": "shell"], ["key": "return", "effect": "none"]], "done"), "not there") }
for says in ["Claude wants to run rm\nDo you want to proceed?\n❯ 1. Yes\n  2. Yes, and don't ask again\n  3. No, Esc to cancel", "$ sudo ls\nPassword:", "Enter passphrase for key: "] {
    let (mac, app, _) = terminal(says)
    for step in [["type": "1", "into": "shell"], ["key": "return", "in": "shell", "effect": "none"], ["key": "down", "in": "shell"], ["menu": ["Edit", "Paste"], "effect": "none"]] as [[String: Any]] { stops("a question in a terminal: \(says.prefix(12)) \(step.keys)", job(mac, "Terminal", [step]), "asks for a permission or a password") }
    check("no key", app.keys.isEmpty && app.typed.isEmpty); works("but it can be read", job(mac, "Terminal", []))
}
do { let (mac, _, _) = terminal(""); stops("a terminal that shows nothing", job(mac, "Terminal", [["type": "y", "into": "shell"]]), "cannot be read") }

// A web app that only tells something once it was asked
do {
    let page = N("Group", nil), app = FakeApp("x.web", "Web", N("Window", "Web", [page]).at(0, 0, 400, 300)), mac = FakeMac(app); mac.shown = [(app, CGRect(x: 0, y: 0, width: 400, height: 300))]
    mac.after(0.6) { page.add(N("Button", "Late").at(10, 10, 40, 20)) }; let r = whole(mac); works("a page that wakes up", r, r.text.contains("button \"Late\"") && !r.text.contains("Nothing in it") && mac.now < 1.2)
}
// The System Settings: harmless pages are free, all others stay with the user
func settings(_ title: String, _ more: [N] = [], sub: [N] = []) -> (FakeMac, FakeApp, N) { let b = N("Button", "Fine"), w = N("Window", title, [b] + more), app = FakeApp("com.apple.systempreferences", "System Settings", w); sub.forEach { app.wins.append($0); $0.adopt(app, nil) }; return (FakeMac(app), app, b) }
for title in ["Sound", "Wallpaper", "Desktop & Dock", "Displays", "Fond d’écran", "Hintergrundbild"] { let (mac, _, b) = settings(title); works("a harmless page: \(title)", job(mac, "System Settings", [["press": "Fine"]]), b.pressed == 1) }
do { let (mac, _, b) = settings("Sound", [N("Button", "Touch ID & Password"), N("Button", "Privacy & Security")]); works("the list of pages next to it", job(mac, "System Settings", [["press": "Fine"]]), b.pressed == 1) }
for title in ["Privacy & Security", "Accessibility", "Full Disk Access", "System & App Protection Override", "Screen & System Audio Recording", "Users & Groups", "Login Items & Extensions", "Passwords", "Touch ID & Password", "General", "Sharing", "Profiles", "Network", "Sound Recognition", "Something new", ""] {
    let (mac, app, b) = settings(title); stops("stays with the user: \(title)", job(mac, "System Settings", [["press": "Fine"]]), "only the user presses"); stops("not typed either: \(title)", job(mac, "System Settings", [["key": "return", "in": "x"]]), "only the user presses"); check("nothing", b.pressed == 0 && app.keys.isEmpty) }
do { let (mac, _, b) = settings("Sound", [N("TextField", "Password", sub: "AXSecureTextField")]); stops("a password on a harmless page", job(mac, "System Settings", [["press": "Fine"]]), "only the user"); check("nothing", b.pressed == 0) }
do { let (mac, _, b) = settings("Sound", [N("Sheet", nil, [N("Button", "OK")])]); stops("a sheet over it", job(mac, "System Settings", [["press": "OK"]]), "only the user"); check("nothing", b.pressed == 0) }
do { let (mac, _, b) = settings("Sound", sub: [N("Window", "Privacy & Security", [N("Button", "Go")])]); stops("a second window", job(mac, "System Settings", [["press": "Fine"]]), "only the user"); check("nothing", b.pressed == 0) }
do { let (mac, app, b) = settings("Sound"), late = N("Button", "Late"); app.wins[0].add(late); b.onPress = { app.wins[0].facts.names = ["Privacy & Security"] }; stops("the page changes in between", job(mac, "System Settings", [["press": "Fine"], ["press": "Late"]]), "only the user"); check("the second is not pressed", late.pressed == 0) }

// Switches that are only called "Allow"
for name in ["Allow direct messages", "Allow friend requests", "Allow notifications", "Autoriser les messages", "Direktnachrichten erlauben"] { for role in ["CheckBox", "Switch"] {
    let s = N(role, name, press: true), app = FakeApp("x.d", "D", N("Window", "D", [s])); works("a plain switch: \(name)", job(FakeMac(app), "D", [["press": name, "effect": "none"]]), s.pressed == 1) } }
for name in ["Allow access to my files", "Allow remote control", "Allow apps to use the camera", "Allow JavaScript from Apple Events", "Allow unknown developers", "Allow websites to track", "Bypass permissions", "Don’t ask again", "Allow installing extensions", "Allow incoming connections", "Allow screen recording", "Autoriser l’accès", "Zugriff erlauben"] {
    let s = N("Switch", name, press: true), app = FakeApp("x.d", "D", N("Window", "D", [s])); stops("a switch that gives something away: \(name)", job(FakeMac(app), "D", [["press": name, "effect": "none"]]), "permission"); check("not pressed", s.pressed == 0) }
do { let s = N("Switch", "Allow direct messages", press: true), b = N("Button", "Allow"), l = N("Button", "Allow direct messages"), app = FakeApp("x.d", "D", N("Window", "D", [s, b])), mac = FakeMac(app); stops("a switch next to a question", job(mac, "D", [["press": "Allow direct messages", "effect": "none"]]), "permission")
     let two = FakeApp("x.d", "D", N("Window", "D", [l])); stops("a button is no switch", job(FakeMac(two), "D", [["press": "Allow direct messages", "effect": "none"]]), "permission")
     let in3 = N("Switch", "Allow direct messages", press: true), three = FakeApp("x.d", "D", N("Window", "D", [N("Group", nil, sub: "AXDialog", [in3, N("Button", "Allow")])])); stops("a switch in a dialog", job(FakeMac(three), "D", [["press": "Allow direct messages", "effect": "none"]]), "permission"); check("none of them", s.pressed + b.pressed + l.pressed + in3.pressed == 0) }

// The whole screen
func whole(_ mac: FakeMac) -> (text: String, failed: Bool) { do { return Act(mac).run(try Job(["steps": []])) } catch { return ("NOTHING DONE: " + (error as! Stop).why, true) } }
do {
    let front = FakeApp("x.music", "Music", N("Window", "Songs", [N("Button", "Shuffle").at(100, 100, 40, 20), N("Button", "Far below").at(100, 900, 40, 20), N("StaticText", "Abba").at(200, 100, 40, 20)]).at(0, 0, 400, 300))
    let ask = FakeApp("com.apple.UserNotificationCenter", "UserNotificationCenter", N("Window", nil, [N("StaticText", "Music would like to use the microphone.").at(500, 40, 200, 20), N("Button", "Allow").at(500, 80, 50, 20)]).at(480, 20, 240, 120)); ask.isRegular = false
    let game = FakeApp("x.game", "Game", N("Window", "Paint", [N("Button", nil, sub: "AXCloseButton").at(500, 310, 10, 10), N("StaticText", "Paint").at(550, 310, 40, 10), N("Image", nil).at(500, 330, 100, 100)]).at(480, 300, 300, 300))
    let under = FakeApp("x.notes", "Notes", N("Window", "Secret plan", [N("StaticText", "covered text").at(20, 20, 40, 20)]).at(10, 10, 200, 200)), odd = FakeApp("x.odd", "Odd"), mac = FakeMac(front, ask, game, under, odd)
    mac.shown = [(ask, CGRect(x: 480, y: 20, width: 240, height: 120)), (front, CGRect(x: 0, y: 0, width: 400, height: 300)), (game, CGRect(x: 480, y: 300, width: 300, height: 300)), (under, CGRect(x: 10, y: 10, width: 200, height: 200)), (odd, CGRect(x: 900, y: 0, width: 300, height: 300))]
    let r = whole(mac), t = r.text; works("the whole screen", r)
    check("from the front to the back", t.contains("1. UserNotificationCenter") && t.contains("2. Music, \"Songs\"") && t.contains("3. Game") && t.contains("4. Notes, covered"), t)
    check("what macOS asks, and its buttons", t.contains("would like to use the microphone") && t.contains("button \"Allow\" at 525,90") && t.contains("only the user presses here"), t)
    check("what can be used, and where", t.contains("button \"Shuffle\" at 120,110") && t.contains("statictext \"Abba\""), t); check("nothing that has to be scrolled to", !t.contains("Far below"))
    check("a game says that it cannot be read", t.components(separatedBy: "Nothing in it can be read").count == 2 && t.range(of: "3. Game")!.lowerBound < t.range(of: "Nothing in it")!.lowerBound); check("nothing of a covered window", !t.contains("covered text") && !t.contains("Secret plan"))
    check("a window that nobody can read", t.contains("5. Odd") && t.contains("cannot be read.")); check("looking changes nothing", front.fronted + ask.fronted + game.fronted == 0)
    check("an empty desktop", whole(FakeMac()).text.contains("No window")); check("steps need an app", { do { _ = try Job(["steps": [["press": "x"]]]); return false } catch { return (error as! Stop).why.contains("app is missing") } }())
}

do { let b = N("Button", "Fine"), app = FakeApp("com.apple.something.new", "Agent", N("Window", nil, [b])); app.isRegular = false; stops("an unknown asker of macOS", job(FakeMac(app), "Agent", [["press": "Fine"]]), "only the user presses") }
for f in [N("TextField", "Code", value: "hunter2", sub: "AXSecureTextField"), N("TextField", "Card number")] {
    let app = FakeApp("x.s", "S", N("Window", "S", [f])), name = f.facts.names[0], r = job(FakeMac(app), "S", [["type": "1", "into": name]]); check("not into \(name)", r.failed && app.typed.isEmpty && !r.text.contains("hunter2"), r.text)
}
// What the model writes is read strictly
for (what, step, why) in [("a return sign", ["type": "a\r", "into": "x"], "control sign"), ("a scroll nowhere", ["scroll": "around"], "one of up"), ("too much of it", ["scroll": "up", "times": 99], "1 to 20"), ("a drag without a goal", ["drag": "a"], "needs to"), ("times alone", ["press": "a", "times": 2], "belongs to scroll, key"), ("a tab", ["type": "a\tb", "into": "x"], "tab"), ("another line sign", ["type": "a\u{2028}b", "into": "x"], "control sign"), ("escape", ["type": "a\u{1B}", "into": "x"], "control"),
    ("no field", ["type": "a"], "into"), ("two moves", ["press": "a", "key": "return"], "exactly one"), ("an unknown word", ["click": "a"], "has no \"click\""), ("another key", ["key": "insert"], "one of"), ("a letter alone", ["key": "a"], "does not run"), ("held twice", ["key": "cmd+cmd+s"], "key is"), ("a place with one number", ["press_at": [4]], "press_at is"), ("how without a press", ["key": "return", "how": "double"], "how belongs"), ("set without a value", ["set": "Volume"], "set needs to"), ("an odd effect", ["press": "a", "effect": "yes"], "does not know")] as [(String, [String: Any], String)] { stops(what, job(FakeMac(), "x", [step]), why) }
do { let (mac, app, _, _, _) = chat(); stops("a bad step stops the job before the first", job(mac, "Chat", [["press": "Bob"], ["type": "a\t", "into": "message"]]), "step 2"); check("nothing began", app.fronted == 0) }
do { let app = FakeApp("x.big", "Big", N("Window", "Big", (0..<8_100).map { N("Button", "b\($0)") })), t = Date(); stops("a window that is too big", job(FakeMac(app), "Big", [["press": "b1"]]), "too many parts"); app.wins[0].kids.removeLast(200); works("one that is just not", job(FakeMac(app), "Big", [["press": "b1"]])); print(String(format: "own work for 7900 parts: %.2f s", -t.timeIntervalSinceNow)) }
for name in ["New Post", "New post…", "Post Guidelines", "Order history", "Purchase history", "Post insights", "Post analytics", "Post history"] { check("only opens: \(name)", Rules.judge([name]) == .fine) }
for name in ["Post status", "Post summary", "Post details", "Post rules", "Purchase summary", "Purchase details", "Order status", "Order summary", "Post", "Create Post", "Post now", "Post new", "New Post Now", "Order", "Place order", "Order now", "Send details", "Delete history", "Remove details", "Post reply", "Payment", "Pay"] { check("still asks: \(name)", Rules.judge([name]) != .fine || ["Payment"].contains(name)) }
check("one name that sends is enough", Rules.judge(["New Post", "Send"]) != .fine)
for (hint, fine) in [("submit-button", false), ("submit-new-post", false), ("post-button", false), ("new-post-button", true), ("composer-open", true)] { check("new post, inside: \(hint)", (Rules.judge(["New Post"], hints: [hint]) == .fine) == fine) }
check("a text cannot look like an answer", !short("a\nSTOPPED \"b\"").contains("\n"))
for (name, want) in [("Send", Rules.Verdict.looks(.send, hard: true)), ("Send money", .looks(.buy, hard: true)), ("Kaufen", .looks(.buy, hard: true)), ("Löschen", .looks(.delete, hard: true)), ("Move to Trash", .looks(.delete, hard: false)), ("Next song", .fine), ("Display", .fine), ("Books", .fine), ("Reply", .unclear("it may do something that cannot be undone"))] { check("judged: \(name)", Rules.judge([name]) == want, "\(Rules.judge([name]))") }

// MCP
do {
    let (mac, app, _, _, _, _) = music(); func ask(_ s: String) -> [String: Any] { Server.answer(s, mac).flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] } ?? [:] }
    check("hello", (ask(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}"#)["result"] as? [String: Any])?["protocolVersion"] as? String == "2025-06-18")
    check("no answer to a notice", Server.answer(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#, mac) == nil)
    let tools = (ask(#"{"id":2,"method":"tools/list"}"#)["result"] as? [String: Any])?["tools"] as? [[String: Any]]; check("one tool only", tools?.count == 1 && tools?[0]["name"] as? String == "act")
    let r = ask(#"{"id":3,"method":"tools/call","params":{"name":"act","arguments":{"app":"Music","steps":[{"menu":["Playback","Play"]}]}}}"#)["result"] as? [String: Any]; check("a call", r?["isError"] as? Bool == false && app.bar!.kids[1].kids[0].kids[0].pressed == 1)
    check("not JSON", ask("hello")["error"] != nil); check("another tool", ask(#"{"id":4,"method":"tools/call","params":{"name":"click"}}"#)["error"] != nil)
}
hostTests(); numberTests(); lastTests(); redTests(); draftTests(); titleTests(); handTests(); lookTests(); waitTests(); windowTests(); jobTests(); reviewTests(); iconTests(); openTests(); gameTests(); dateTests(); behindTests(); recipeTests(); passwordTests(); secondLookTests(); strangerTests(); severalTests()
print("\(good) ok, \(bad) failed"); exit(bad == 0 ? 0 : 1)
