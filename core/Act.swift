import CoreGraphics
import Foundation

/// Does the steps one after the other, and stops at the first thing it cannot confirm.
final class Act {
    let mac: Mac, stopped: () -> Bool, memory: Memory
    var app: Program!
    var typedIn: Node?              // the field of the last type step, for a key after it
    private var typed: String?      // what was read there at the end
    var shut: (() -> Void)?         // closes what an icon has opened
    var said: [String] = []         // what has to be told at the end
    var seenPainting = -9.0
    var behind = false              // the app must not come to the front, because the user works in another one
    var image: Data?                // of a window that tells nothing
    private var roots: [Seen] = []  // keeps what was read alive
    var clickedAt: CGPoint?         // of the last right click, where a menu may lie
    var searched: Left?             // until something of the new page is used
    private var end = 0.0
    var collected: [String] = []    // what the lists had, for the answer
    var began = false               // the present step has done something already

    static let patience = 4.0, longest = 600.0, pause = 0.12
    init(_ mac: Mac, _ memory: Memory = Memory(), stopped: @escaping () -> Bool = { false }) { self.mac = mac; self.memory = memory; self.stopped = stopped }

    func run(_ job: Job) -> (text: String, failed: Bool) {
        var at = 0
        end = mac.now + Self.longest; behind = job.behind
        let copying = copyAndPaste(job)
        var mine: Any?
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
            let old = job.done == nil || job.beginsWithIcon ? [] : try trees(), before = job.done.map { done in old.contains { shows($0, done) } } ?? false
            for (n, step) in job.steps.enumerated() {
                at = n + 1; began = false
                try goOn()
                if n > 0, step.app == nil, let no = lock() { throw Stop(why: no) }  // the step before may have led to another page
                if copying?.first == n { mine = mac.clipboard() }
                let copies = mac.copies()
                try one(step)
                if copying?.last == n { giveBack({ if case .branch = step.move { return mac.copies() }; return copies }()) }  // what the user copies after that is theirs
            }
            at = job.steps.count + 1; began = false
            let did = (job.steps.isEmpty ? "" : "Done: \(job.steps.count) \(job.steps.count == 1 ? "step" : "steps"). ") + drafted(job) + said.map { $0 + " " }.joined() + (collected.isEmpty ? "" : "\n" + collected.joined(separator: "\n") + "\n")
            func after() -> String { job.view == View() ? "" : "\n" + look("\(app.name) shows now", job.view) }
            guard let done = job.done else { return (did + (job.view == View() ? "Not checked, because there was no done_when." : after()), false) }
            if !drafted(job).isEmpty, let text = typed, match(text, done) != nil { return (did + "That is what done_when asks for." + after(), false) }
            guard try before && searched == nil && !job.steps.isEmpty && stays(done) || proven(done, old) else { throw Stop(why: "all steps are done, but \"\(short(done))\" is not there") }
            return (did + "\"\(short(done))\" is there" + (before && !job.steps.isEmpty ? ", as it was before the job. Each step was confirmed by itself, so there is no need to look again." : ".") + after(), false)
        } catch {
            let stop = error as? Stop ?? Stop(why: "\(error)")
            var text = "STOPPED"
            if at > 0, at <= job.steps.count { text += " at step \(at) of \(job.steps.count) (\(job.steps[at - 1].words))" }
            text += ": \(stop.why)."
            if at > 1 { text += at == 2 ? " Step 1 is done, do not repeat it." : " Steps 1 to \(min(at - 1, job.steps.count)) are done, do not repeat them." }
            if began, at <= job.steps.count { text += " This step may have done something already: look before you try again." }
            if !stop.near.isEmpty { text += "\nThese fit:\n" + stop.near.joined(separator: "\n") }
            if app != nil, stop.near.isEmpty { text += "\n" + look("The window shows") }
            return (text, true)
        }
    }

    /// What a command has answered stands in the field of the terminal, below the line that was typed.
    func shows(_ tree: Seen, _ text: String) -> Bool {
        if app.id.lowercased() == Self.filler { return false }
        return tree.shows(text) || tree.all.contains { s in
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
    func goOn() throws {
        if stopped() { throw Stop(why: "it was called off") }
        if mac.now > end { throw Stop(why: "it took longer than \(Int(Self.longest)) seconds") }
    }
    /// Every window anew, the one with the focus first. Of a window with a sheet only the sheet.
    /// An app that builds a page may not answer for a moment. Reading changes nothing, so it is asked again.
    func trees() throws -> [Seen] {
        for again in 0... {
            do { roots = try app.windows().compactMap { try Seen.read($0) }; break } catch let stop as Stop where stop.why == Stop.busy && again < (app.isNew ? 8 : 3) {  // one that has just started needs longer
                try goOn()
                mac.sleep(0.4)
            }
        }
        return roots.map(\.front)
    }
    func until(most: Double = Act.patience, _ isSo: () throws -> Bool) throws -> Bool {
        let until = mac.now + most
        // An app that builds a page may need seconds for one answer. That alone must not use up the time, so there are three looks at least.
        for look in 1... {
            try goOn()
            if try isSo() { return true }
            if mac.now >= until, look >= 3 || mac.now >= until + 3 * most { return false }
            mac.sleep(Self.pause)
        }
        return false
    }
    func hit(_ what: String, _ step: Job.Step, _ look: (Seen) throws -> Find.Hit?) throws -> (Find.Hit, Seen) {
        func find() throws -> (Find.Hit, Seen) {
            var found: (Find.Hit, Seen)?
            let only = step.effect == .send ? 1 : Int.max  // the window in which it was proven where it goes
            _ = try until { for tree in try self.trees().prefix(only) { if let h = try look(tree) { found = (h, tree); return true } }; return false }
            guard let found else { throw Stop(why: "\(what) is not there") }
            return found
        }
        let found = try notOld(try find(), find)
        guard found.0.target.facts.enabled else { throw Stop(why: "\(what) is there, but switched off") }
        return found
    }

    // The steps

    private func one(_ step: Job.Step) throws {
        if let name = step.app {
            let new = try mac.program(name, opens: !behind)
            if new.id != app.id { app.letGo(); (app, typedIn, searched) = (new, nil, nil) }
            if let no = lock() { throw Stop(why: no) }
        }
        switch step.move { case .menu where step.when == nil, .window, .icon: break; default: try open() }
        try passesTerminal(step.move)
        if let when = step.when, step.effect != .send, let old = searched {
            guard try arrived(when, old) else { throw Stop(why: "the page with \"\(short(when))\" did not come after the search") }
        }
        // Until something is used, everything is about the page that comes.
        defer { switch step.move { case .press, .pressAt, .set, .right, .drag, .type: searched = nil; default: break } }
        if let when = step.when, !(try until { try self.proves(when, step.effect) }) {
            throw Stop(why: "\"\(short(when))\" is not on the screen" + (step.effect == .send ? " as the title of the open chat, so it is not proven where this goes" : ""))
        }
        switch step.move {
        case .menu(let path): try menu(path, step)
        case .icon(let name): try icon(name, step)
        case .fill(let name, let most):
            let (h, tree) = try hit("a field \"\(short(name))\"", step) { try Find.field(name, in: $0, inside: step.inside) }
            if tree.asksPermission { throw Stop(why: Self.permission) }
            try fill(h.target, most)
        case .press(let name, let how, let times): try press(name, how, times, step)
        case .type(let text, let field):
            let (h, tree) = try hit("a field \"\(short(field))\"", step) { try Find.field(field, in: $0, inside: step.inside) }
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
                do { try one(inner) } catch let e as Stop { throw Stop(why: "\(inner.words): \(e.why)", near: e.near) }
            }
        case .file(let path, let field): try file(path, field, step)
        case .right(let name): try rightPress(name, step)
        case .wait(let text, let gone, let most): try wait(text, gone, most)
        case .scroll(let way, let times): try scroll(way, times, step)
        case .drag(let name, let to): try drag(name, to, step)
        }
        // Something else may have the focus now, so the next key asks the app for it.
        switch step.move { case .type, .key, .file, .wait, .scroll, .branch: break; default: typedIn = nil }
    }
    /// For minutes, if need be. It looks once in a second, which costs nothing.
    private func wait(_ text: String, _ gone: Bool, _ most: Double) throws {
        if !gone, let old = searched {
            guard try arrived(text, old, most) else { throw Stop(why: "the page with \"\(short(text))\" did not come after the search") }
            return
        }
        let last = mac.now + most
        while try trees().contains(where: { shows($0, text) }) == gone {
            guard mac.now < last else { throw Stop(why: "after \(Int(most)) seconds \"\(short(text))\" is \(gone ? "still" : "not") there. With seconds it waits longer") }
            for _ in 0..<4 { try goOn(); mac.sleep(mac.now > last - most + 5 ? 0.25 : 0.05) }
        }
    }
    /// macOS does not tell of windows on another desktop until the app is in front.
    func open() throws {
        guard try app.windows().isEmpty else { return }
        try front()
        guard try until(most: app.isNew ? 15 : 2, { try !self.app.windows().isEmpty }) else { throw Stop(why: "the app has no window") }
    }
    private func proves(_ when: String, _ effect: Effect?) throws -> Bool {
        effect == .send ? try trees().first?.isTitled(when) ?? false : try trees().contains { $0.shows(when) }
    }

    private func press(_ name: String, _ how: How?, _ times: Int, _ step: Job.Step) throws {
        let from = mac.now
        let found: (Find.Hit, Seen)
        do { found = try hit("\"\(short(name))\"", step) {
            // Only in a window that goes on telling nothing. Others are just waking up.
            if $0.isBlind, !Rules.isClaude(self.app), step.extra == nil, self.mac.now - from >= (self.memory.waited[self.app.id].map { self.mac.now - $0 < 60 } ?? false ? 0 : 1) {
                self.memory.waited[self.app.id] = self.mac.now
                if try self.pressPainted(name, $0, how, times, step) { throw Pressed.yes }
            }
            for menu in try self.menus() { if let h = try Find.pressable(name, in: menu, inside: nil) { return h } }  // it lies above the window
            if let h = try Find.pressable(name, in: $0, inside: step.inside) { return h }
            if let field = try Find.field(name, in: $0, inside: step.inside), field.exact { throw Stop(why: "\"\(short(name))\" is a field. Do not press it, use type with into") }
            return how == nil ? nil : try Find.thing(name, in: $0, inside: step.inside)  // with the mouse, anything can be clicked
        } } catch Pressed.yes { return }
        let (h, tree) = found
        if let extra = step.extra {
            if Rules.answersPermission(h.target.names) || tree.asksPermission { throw Stop(why: Self.permission) }
            return try act(extra, on: h.target, tree, step)
        }
        try allow(h.target, tree, step, named: h.named.names, exact: h.exact)
        let count = mac.copies()
        if let how { try click(h.target, how, times, step) } else { try push(h.target.node, h.target.facts) }
        try copied(since: count, by: h.target.names)
    }
    /// What each press, click and change has to pass.
    func allow(_ target: Seen, _ tree: Seen, _ step: Job.Step, named: [String] = [], exact: Bool) throws {
        if Rules.pastes(target.names) { try mayPaste(step) }
        let names = target.names + named, dialog = target.dialog, name = names.first ?? target.line
        // A plain switch counts as one only where nothing around it asks: not in a dialog, and not next to a button that answers.
        if Rules.refuses(names), tree.asksPermission { throw Stop(why: Self.permission) }
        // A menu with one of these in it is the menu for it, whatever the others are called.
        if Rules.setsMode(app, names, target.facts.role) || isAmongModes(target) { throw Stop(why: Rules.mode) }
        if Rules.opensAccess(app, names) { throw Stop(why: Self.permission) }
        let isPlain = Rules.isPlainSwitch(target.facts) && !Rules.isClaude(app) && dialog == nil && !tree.facts.isDialog && !tree.asksPermission
        if Rules.answersPermission(names) && !isPlain || (dialog ?? (tree.facts.isDialog ? tree : nil))?.asksPermission == true { throw Stop(why: Self.permission) }
        let verdict = Rules.judge(names, hints: target.facts.hints, content: Facts.content.contains(target.facts.role) && !(target.facts.role == "AXGroup" && words(name).count == 1), dialog: dialog?.all.flatMap(\.facts.names) ?? [])
        if let no = Rules.objection(verdict, step.effect) { throw Stop(why: "\"\(short(name))\": \(no)") }
        if verdict != .fine || (step.effect ?? .none) != .none, !exact { throw Stop(why: "for something like this, the whole name is needed: \"\(short(name))\"") }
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
            if let no = Rules.objection(Rules.judge(facts.names, hints: facts.hints), step.effect) { throw Stop(why: "\"\(short(name))\": \(no)") }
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
