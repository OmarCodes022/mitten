import CoreGraphics
import Foundation

/// Does the steps one after the other, and stops at the first thing it cannot confirm.
final class Act {
    let mac: Mac, stopped: () -> Bool, memory: Memory, hands: Hands
    var app: Program!
    var typedIn: Node?              // the field of the last type step, for a key after it
    private var typed: String?      // what was read there at the end
    var shut: (() -> Void)?         // closes what an icon has opened
    var said: [String] = []         // what has to be told at the end
    var seenPainting = -9.0, sees = false  // whether there was a picture to look at
    var behind = false              // the app must not come to the front, because the user works in another one
    var image: Data?                // of a window that tells nothing
    var roots: [Seen] = []          // keeps what was read alive
    var clickedAt: CGPoint?         // of the last right click, where a menu may lie
    var searched: Left?             // until something of the new page is used
    var typedOn = Left([])          // the page before the last typing. Under open suggestions, some hide all the rest
    private var end = 0.0
    var collected: [String] = []    // what the lists had, for the answer
    var sent = false                // a job that sends is not kept as a way
    var began = false               // the present step has done something already
    var patient = 0                 // how much time the app gets for an answer while this one waits
    var parts = 0                   // so many pieces of a text were sent
    var landed: (app: Program, before: [Seen])?  // where the last step has dragged something to

    var been: Set<String> = [], strange: Set<String> = []  // the apps of this call, and those in which another one did something while this one waited
    var lost: String?               // an old text that is gone from its field
    var mine: Any?                  // what the user had copied, while the job copies and puts in
    var isOverwritten = false       // something else was copied while this one waited
    var pressed: (app: String, page: [Seen])?  // the page before the last press of this call

    private(set) var fits: (app: String, first: Int, all: [Fit]) = ("", 1, [])  // what the call before could not tell apart

    static let hearsOut = 30.0, patience = 4.0, longest = 600.0, pause = 0.12, soon = [0.6, 0.8]
    init(_ mac: Mac, _ memory: Memory = Memory(), _ hands: Hands = Hands(), stopped: @escaping () -> Bool = { false }) { self.mac = mac; self.memory = memory; self.hands = hands; self.stopped = stopped }

    func run(_ job: Job) -> (text: String, failed: Bool) {
        var at = 0
        end = mac.now + Self.longest; behind = job.behind
        fits = memory.fits; memory.fits = ("", 1, [])  // only for this call
        let copying = copyAndPaste(job)
        func giveBack(_ since: Int) { if let old = mine { mac.sleep(0.6); if mac.copies() == since { mac.restore(old) }; mine = nil } }
        // Left open only when opening it was all that was asked for.
        defer { app?.letGo(); giveBack(mac.copies()); if !job.isOnlyIcon { shut?() } }
        do {
            if job.app == nil, case .icon(let name)? = job.steps.first?.move { app = try pick(name, mac.icons(everywhere: false)).program } else {
                guard let name = job.app ?? job.steps.first?.app else { return (try screen(job.view), false) }
                app = try mac.program(name, opens: !job.steps.isEmpty && !behind)
            }
            if !job.steps.isEmpty, !job.beginsWithIcon, let no = lock() { throw Stop(why: no) }
            if job.steps.isEmpty, job.done == nil { return (look("\(app.name) shows", job.view), false) }
            // A page takes text only in front, and behind other apps it may need seconds for each answer. So it comes before the first question.
            if !behind, job.types, memory.pages.contains(app.id) { mac.answers(within: Self.soon[0]); if !app.isFront() { app.bringToFront() } }  // one that is there already would need 0.4 s for nothing
            var old = job.done == nil || job.beginsWithIcon ? [] : try trees(), before = job.done.map { done in old.contains { shows($0, done) } } ?? false
            let first = app.id
            for (n, step) in job.steps.enumerated() {
                at = n + 1; began = false; landed = nil
                try goOn()
                if n > 0, step.app == nil, let no = lock() { throw Stop(why: no) }  // the step before may have led to another page
                if isOverwritten, Self.pastes(step) { throw Stop(why: "something else was copied while this one waited, so nothing is put in") }
                if Self.copies(step) { isOverwritten = false }
                if copying?.first == n { mine = mac.clipboard() }
                let copies = mac.copies()
                try one(step)
                if copying?.last == n { giveBack({ if case .branch = step.move { return mac.copies() }; return copies }()) }  // what the user copies after that is theirs
            }
            at = job.steps.count + 1; began = false
            if let landed { app = landed.app; old = landed.before; before = job.done.map { done in old.contains { shows($0, done) } } ?? false } else if app.id != first { (old, before) = ([], false) }  // the proof stands where it went, or in the app where the job ends
            let did = (job.steps.isEmpty ? "" : "Done: \(job.steps.count) \(job.steps.count == 1 ? "step" : "steps"). ") + drafted(job) + said.map { $0 + " " }.joined() + (collected.isEmpty ? "" : "\n" + collected.joined(separator: "\n") + "\n")
            func after() -> String {
                if !job.steps.isEmpty, let find = job.view.find { _ = try? until(most: 1.5) { let now = try self.menus() + self.trees(); return now.allSatisfy(\.isBlind) || now.contains { $0.all.contains { $0.holds(find) } } } }  // what was just done may need a moment
                return job.view == View() ? "" : "\n" + look("\(app.name) shows now", job.view)
            }
            guard let done = job.done else { return (did + (job.view == View() ? "Not checked, because there was no done_when." : after()), false) }
            if !drafted(job).isEmpty, let text = typed, match(text, done) != nil { return (did + "That is what done_when asks for." + after(), false) }
            guard try before && searched == nil && !job.steps.isEmpty && stays(done, old) || proven(done, old, most: job.steps.isEmpty ? Self.patience : Self.forProof) else {
                if job.steps.isEmpty { throw Stop(why: "\"\(short(done))\" is not there") }
                // Whoever begins anew here starts another song over the one that is loading.
                throw Stop(why: "all steps are done and confirmed, but \"\(short(done))\" is not there after \(Int(Self.forProof)) seconds. It may only need longer, so the next call is one look: {\"app\": \"\(app.name)\", \"steps\": [{\"wait\": \"\(short(done))\"}], \"find\": \"\(short(done))\"}")
            }
            return (did + "\"\(short(done))\" is there" + (before && !job.steps.isEmpty ? ", as it was before the job. Each step was confirmed by itself, so there is no need to look again." : ".") + after(), false)
        } catch {
            let stop = error as? Stop ?? Stop(why: "\(error)")
            if stopped() { return ("STOPPED: \(stop.why).", true) }  // nobody hears it, and others want the hands
            var text = "STOPPED"
            if at > 0, at <= job.steps.count { text += " at step \(at) of \(job.steps.count) (\(job.steps[at - 1].words))" }
            text += ": \(stop.why)."
            if at > 1 { text += at == 2 ? " Step 1 is done, do not repeat it." : " Steps 1 to \(min(at - 1, job.steps.count)) are done, do not repeat them." }
            if began, at <= job.steps.count { text += " This step may have done something already: look before you try again." }
            if !stop.near.isEmpty { text += "\n" + listed(stop) }
            if app != nil, stop.near.isEmpty { text += "\n" + look("The window shows") }
            return (text, true)
        }
    }

    /// What a command has answered stands in the field of the terminal, below the line that was typed.
    func shows(_ tree: Seen, _ text: String, _ fits: ((String) -> Bool)? = nil) -> Bool {
        if app.id.lowercased() == Self.filler { return false }
        return tree.shows(text, fits) || tree.all.contains { s in
            s.facts.isField && Rules.isTerminal(app, s.facts) && s.facts.text.split(whereSeparator: \.isNewline).suffix(60).contains { match(String($0), text) == 0 }
        }
    }

    /// A job that ends with typing is a draft. What stands in the field now is the proof, so nobody has to look at the screen.
    private func drafted(_ job: Job) -> String {
        guard case .type(_, let field)? = job.steps.last?.move, let typedIn, let facts = try? typedIn.read()?.facts, !Rules.isSecret(facts), !facts.text.isEmpty else { return "" }
        typed = facts.text
        return "In \"\(short(field))\" stands now: \"\(short(facts.text, 200))\". "
    }

    // Reading

    /// Claude's apps build their window like a page, so one that tells nothing yet gets a moment.
    func lock() -> String? {
        let last = mac.now + 1.5
        while true {
            let no = Rules.locks(app)
            guard let no, no.hasSuffix(Rules.unread), mac.now < last else { return no }
            mac.sleep(0.2)
        }
    }
    /// The page may have changed while something was looked for. So where that decides what may be pressed, it is asked again right before.
    func stillFree() throws {
        try goOn()
        if Rules.changes(app), let no = lock() { throw Stop(why: no) }
    }
    /// What cannot be taken back does not happen while the user says something: it may be about just that.
    private func hold(_ step: Job.Step) throws {
        guard let effect = step.effect, effect != .none else { return }  // most steps say nothing about it
        try hearOut()
    }
    /// Sending says it by itself: it is known by the name of the button, or because return is pressed in a message.
    func sends(_ names: [String]) throws { if Rules.sends(names) { sent = true; try hearOut() } }
    func hearOut() throws {
        let last = mac.now + Self.hearsOut
        while Options.isTalkedTo(), mac.now < last { try goOn(); mac.sleep(0.1) }
        try goOn()
    }
    func goOn() throws {
        if stopped() { throw Stop(why: "it was called off") }
        if mac.now > end { throw Stop(why: "it took longer than \(Int(Self.longest)) seconds") }
    }
    /// Every window anew, the one with the focus first. Of a window with a sheet only the sheet.
    /// An app that builds a page may not answer for a moment. Reading changes nothing, so it is asked again.
    func trees() throws -> [Seen] {
        let first = memory.slow[app.id].map { mac.now - $0.at < 60 ? $0.from : 0 } ?? 0
        for again in first... {
            // While a page is built, single questions are lost. Asked again soon, they are answered at once. A slow app gets its time after that.
            mac.answers(within: again < Self.soon.count ? Self.soon[again] : Self.usual)
            defer { mac.answers(within: Self.usual) }
            do {
                roots = try app.windows().compactMap { try Seen.read($0) }
                if again > first { memory.slow[app.id] = (min(again, Self.soon.count), mac.now) }  // not from the beginning at each look
                break
            } catch let stop as Stop where stop.why == Stop.busy && again < (app.isNew ? 10 : 5) {  // one that has just started needs longer
                try goOn()
                mac.sleep(again < Self.soon.count ? 0.05 : 0.4)
            }
        }
        return roots.map(\.front)
    }
    /// rests: others may have the hands between the looks.
    func until(most: Double = Act.patience, rests: Bool = false, _ isSo: () throws -> Bool) throws -> Bool {
        let from = mac.now, until = from + most
        // An app that builds a page may need seconds for one answer. That alone must not use up the time, so there are three looks at least.
        for look in 1... {
            try goOn()
            let began = mac.now
            if try isSo() { return true }
            if mac.now >= until, look >= 3 || mac.now >= until + 3 * most { return false }
            if rests { try pause(since: from, looked: mac.now - began, quick: Self.pause, until: until) } else { mac.sleep(Self.pause) }
        }
        return false
    }
    func hit(_ what: String, _ name: String, _ step: Job.Step, _ look: (Seen, String?) throws -> Find.Hit?) throws -> (Find.Hit, Seen) {
        let fit = fit(name)
        func find() throws -> (Find.Hit, Seen) {
            var found: (Find.Hit, Seen)?
            // Send often comes only once something is written. Until then another window may have one, or something may only begin like it.
            let from = mac.now, isSend: Bool = { if case .press = step.move { return typedIn != nil && Rules.sends([name]) }; return false }()
            _ = try until(most: fit == nil ? Self.patience : 1) {
                let all = try self.trees(), waits = isSend && self.mac.now - from < 2
                let own = waits ? all.filter { $0.all.contains { $0.node.isSame(self.typedIn!) } } : []
                for tree in own.isEmpty ? all : own {
                    guard let h = try fit != nil ? self.numbered(fit!, name, tree) : look(tree, step.inside), !waits || h.exact else { continue }
                    found = (h, tree); return true
                }
                return false
            }
            if let found { return found }
            if fit != nil { throw Stop(why: "what was \"\(name)\" has changed or is gone") }
            if let inside = step.inside, searched == nil { try elsewhere(what, inside, look) }
            throw Stop(why: "\(what) is not there" + (Fit.isNumber(name) ? ". A number only counts in the call right after the answer that gave it" : ""))
        }
        let found = try notOld(try find(), step.when, find)
        guard found.0.target.facts.enabled else { throw Stop(why: "\(what) is there, but switched off") }
        return found
    }
    /// By its name, or by a number. That may also be one of a button, and whoever wants to type would press it.
    func field(_ name: String, _ step: Job.Step) throws -> (Find.Hit, Seen) {
        let found = try hit("a field \"\(short(name))\"", name, step) { try Find.field(name, in: $0, inside: $1) }
        guard found.0.target.facts.isField else { throw Stop(why: "\"\(short(name))\" is no field, but \(short(found.0.target.line))") }
        return found
    }

    // The steps

    private func one(_ step: Job.Step) throws {
        try hold(step)
        if let name = step.app {
            let new = try mac.program(name, opens: !behind)
            if new.id != app.id { app.letGo(); (app, typedIn, searched, typedOn) = (new, nil, nil, Left([])) }
            if let no = lock() { throw Stop(why: no) }
        }
        been.insert(app.id)
        var isUse = true
        switch step.move { case .wait, .branch: isUse = false; default: break }
        if isUse, strange.contains(app.id) { throw Stop(why: Self.stranger(app)) }
        defer { if isUse { hands.used[app.id, default: 0] += 1 } }
        switch step.move { case .menu where step.when == nil, .window, .icon: break; default: try open() }
        try passesTerminal(step.move)
        var isProven = false
        if let when = step.when, !step.goesElsewhere, let old = searched {
            isProven = try arrived(when, old)
            guard isProven else { throw Stop(why: "the page with \"\(short(when))\" did not come after the search") }
        }
        // Until something is used, everything is about the page that comes.
        defer { switch step.move { case .press, .pressAt, .set, .right, .drag, .type: searched = nil; default: break } }
        // Where something is dragged into another app, that one has to say where it goes.
        if let when = step.when, !isProven, !step.goesElsewhere, !(try until { try self.trees().contains { $0.shows(when) } }) {
            throw Stop(why: "\"\(short(when))\" is not on the screen")
        }
        switch step.move {
        case .menu(let path): try menu(path, step)
        case .icon(let name): try icon(name, step)
        case .fill(let name, let most):
            let (h, tree) = try field(name, step)
            if tree.asksPermission { throw Stop(why: Self.permission) }
            try fill(h.target, most)
        case .press(let name, let how, let times): try press(name, how, times, step)
        case .type(let text, let name):
            let (h, tree) = try field(name, step)
            try type(text, h.target, tree, step.over)
        case .key(let key, let times): try self.key(key, times, step)
        case .pressAt(let place, let how, let times): try pressAt(place, how, times, step)
        case .set(let name, let goal): try set(name, goal, step)
        case .window(let spot): try window(spot, step)
        case .draw(let line): try draw(line, step)
        case .collect(let name): try collect(name, step)
        case .branch(let text, let yes, let no):
            for inner in (try searched.map { try arrived(text, $0) } ?? until(most: 1.5) { try self.trees().contains { self.shows($0, text) } }) ? yes : no {
                try goOn()
                if inner.app == nil, let why = lock() { throw Stop(why: why) }
                do { try one(inner) } catch let e as Stop { throw Stop(why: "\(inner.words): \(e.why)", near: e.near, hits: e.hits) }
            }
        case .file(let path, let field): try file(path, field, step)
        case .right(let name): try rightPress(name, step)
        case .wait(let text, let gone, let most): try wait(text, gone, most)
        case .scroll(let way, let times): try scroll(way, times, step)
        case .drag(let name, let to, nil): try drag(name, to, step)
        case .drag(let name, let to, let other?): try drag(name, to, of: other, step)
        }
        // Something else may have the focus now, so the next key asks the app for it.
        switch step.move { case .type, .key, .file, .wait, .scroll, .branch: break; default: typedIn = nil }
    }
    /// macOS does not tell of windows on another desktop until the app is in front.
    func open() throws {
        guard try app.windows().isEmpty else { return }
        try front()
        guard try until(most: app.isNew ? 15 : 2, { try !self.app.windows().isEmpty }) else { throw Stop(why: "the app has no window") }
    }

    private func press(_ name: String, _ how: How?, _ times: Int, _ step: Job.Step) throws {
        let from = mac.now
        let found: (Find.Hit, Seen)
        do { found = try hit("\"\(short(name))\"", name, step) { window, part in
            // Only in a window that goes on telling nothing. Others are just waking up.
            if window.isBlind, !Rules.isClaude(self.app), step.extra == nil, self.mac.now - from >= (self.memory.waited[self.app.id].map { self.mac.now - $0 < 60 } ?? false ? 0 : 1) {
                self.memory.waited[self.app.id] = self.mac.now
                if try self.pressPainted(name, window, how, times, step) { throw Pressed.yes }
            }
            for menu in try self.menus() { if let h = try Find.pressable(name, in: menu, inside: nil) { return h } }  // it lies above the window
            // A file "box" is meant sooner than a button "Open box folder".
            let button = Result { try Find.pressable(name, in: window, inside: part) }
            if case .success(let h?) = button, h.exact { return h }
            if case .failure(let e) = button, (e as? Stop)?.hits.first?.exact != false { throw e }
            if let file = try Find.label(name, in: window, inside: part) { return file }
            if let h = try button.get() { return h }
            if let field = try Find.field(name, in: window, inside: part), field.exact { throw Stop(why: "\"\(short(name))\" is a field. Do not press it, use type with into") }
            return try how == nil ? nil : Find.thing(name, in: window, inside: part)  // with the mouse, anything can be clicked
        } } catch Pressed.yes { return }
        let (h, tree) = found
        if let extra = step.extra {
            if Rules.answersPermission(h.target.names) || tree.asksPermission { throw Stop(why: Self.permission) }
            return try act(extra, on: h.target, tree, step)
        }
        let isLabel = h.target.facts.isField
        try allow(h.target, tree, step, named: h.named.names + (isLabel ? [name] : []), exact: h.exact)
        let count = mac.copies()
        pressed = (app.id, [tree]); memory.pressed = pressed
        if let how = how ?? (isLabel ? .click : nil) { try click(h.target, how, times, step) } else { try push(h.target.node, h.target.facts) }
        try copied(since: count, by: h.target.names)
    }
    /// What each press, click and change has to pass.
    func allow(_ target: Seen, _ tree: Seen, _ step: Job.Step, named: [String] = [], exact: Bool) throws {
        if Rules.pastes(target.names) { try mayPaste(step) }
        let names = target.names + named, dialog = target.dialog, name = names.first ?? target.line
        // A plain switch counts as one only where nothing around it asks: not in a dialog, and not next to a button that answers.
        if Rules.refuses(names), tree.asksPermission { throw Stop(why: Self.permission) }
        // A menu with one of these in it is the menu for it, whatever the others are called.
        if Rules.raises(names) || Rules.setsMode(app, names, target.facts.role) || isAmongModes(target) { throw Stop(why: Rules.mode) }
        if Rules.opensAccess(app, names) { throw Stop(why: Self.permission) }
        let isPlain = Rules.isPlainSwitch(target.facts) && !Rules.isClaude(app) && dialog == nil && !tree.facts.isDialog && !tree.asksPermission
        if Rules.answersPermission(names) && !isPlain || (dialog ?? (tree.facts.isDialog ? tree : nil))?.asksPermission == true { throw Stop(why: Self.permission) }
        // Many windows and pages do not say that they are a dialog. So what stands close to an OK counts.
        if Rules.saysYes(names), let part = dialog ?? target.part, part.asksPermission, !part.all.flatMap(\.facts.names).contains(where: { $0.lowercased().contains("cookie") }) { throw Stop(why: Self.permission) }
        let verdict = Self.verdict(target, names)
        if let no = Rules.objection(verdict, step.effect) { throw Stop(why: "\"\(short(name))\": \(no)") }
        if verdict != .fine || step.effect == .buy || step.effect == .delete, !exact { throw Stop(why: "for something like this, the whole name is needed: \"\(short(name))\"") }
        try sends(names)
    }
    static func verdict(_ target: Seen, _ names: [String]) -> Rules.Verdict {
        // The name of a file is a field, and content.
        Rules.judge(names, hints: target.facts.hints, content: target.facts.isField || Facts.content.contains(target.facts.role) && !(target.facts.role == "AXGroup" && words(names.first ?? target.line).count == 1), dialog: target.dialog?.all.flatMap(\.facts.names) ?? [], asked: (target.dialog ?? target.part)?.all.flatMap(\.facts.names).filter(Rules.isQuestion) ?? [])
    }
    private func isAmongModes(_ target: Seen) -> Bool {
        guard Rules.isClaude(app), ["AXMenuItem", "AXRadioButton", "AXButton"].contains(target.facts.role), let menu = target.ups.first(where: { ["AXMenu", "AXRadioGroup", "AXList"].contains($0.facts.role) }) else { return false }
        return menu.all.contains { ["AXMenuItem", "AXRadioButton"].contains($0.facts.role) && Rules.setsMode(app, $0.names) }
    }
    static let permission = "this answers a question for a permission. Only the user does that, by hand"

    /// Lists use their parts again for other things, so it is read once more right before.
    func push(_ node: Node, _ facts: Facts) throws {
        guard let now = try node.read()?.facts, now.names == facts.names, now.role == facts.role, now.enabled else { throw Stop(why: "it changed just before it was pressed") }
        try stillFree()
        began = true
        switch node.press() {
        case .yes: return
        case .no: began = false; throw Stop(why: "the app does not let it be pressed this way")
        case .unsure: throw Stop(why: "the app did not say whether it was pressed")
        }
    }

    private func menu(_ path: [String], _ step: Job.Step) throws {
        var found = try app.menuBar()
        if found == nil, app.isNew { _ = try until(most: 10) { found = try self.app.menuBar(); return found != nil } }  // it has just started
        guard let bar = found else { throw Stop(why: "the app has no menu bar") }
        // An editor may have a terminal in it, and its menu can answer there.
        if try trees().contains(where: { $0.all.contains { $0.facts.isField && Rules.isTerminal(app, $0.facts) && Rules.asksInTerminal($0.facts.text) } }) { throw Stop(why: Self.asked) }
        if Rules.pastes(path) { try mayPaste(step) }
        var level = Array(try items(bar).dropFirst())  // without the Apple menu, which belongs to the Mac
        for (n, name) in path.enumerated() {
            let fit = level.filter { $0.1.names.contains { match($0, name) == 0 } }
            guard fit.count == 1 else { throw Stop(why: fit.isEmpty ? "the menu has no \"\(short(name))\"" : "the menu has \"\(short(name))\" \(fit.count) times", near: level.flatMap(\.1.names).map { short($0) }) }
            let (node, facts) = fit[0]
            guard facts.enabled else { throw Stop(why: "\"\(short(name))\" is switched off") }
            if n < path.count - 1 { level = try items(node); continue }
            guard try items(node).isEmpty else { throw Stop(why: "\"\(short(name))\" opens a further menu, so name what is in it") }
            if Rules.answersPermission(facts.names) { throw Stop(why: Self.permission) }
            if n > 0, level.contains(where: { Rules.setsMode(app, $0.1.names) }) { throw Stop(why: Rules.mode) }
            var verdict = Rules.judge(facts.names, hints: facts.hints)
            // "Hidden Layers" below "Delete" deletes them.
            if verdict == .fine, n > 1, case .looks(let effect, _)? = path[1..<n].map({ Rules.judge([$0]) }).first(where: { if case .looks(let e, _) = $0 { return e != .buy }; return false }) { verdict = .looks(effect, hard: false) }
            if let no = Rules.objection(verdict, step.effect) { throw Stop(why: "\"\(short(name))\": \(no)") }
            try sends(facts.names)
            let count = mac.copies()
            try push(node, facts)
            try copied(since: count, by: [name])
        }
    }
    /// The items below, through the menu that lies between.
    private func items(_ node: Node) throws -> [(Node, Facts)] {
        try (node.read()?.children ?? []).flatMap { child -> [(Node, Facts)] in
            guard let facts = try child.read()?.facts else { return [] }
            return facts.role == "AXMenu" ? try items(child) : facts.names.isEmpty ? [] : [(child, facts)]
        }
    }
}
