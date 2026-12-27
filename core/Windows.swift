import CoreGraphics
import Foundation

/// Where a window goes. A window is only moved, never closed with something unsaved: the app itself asks for that.
enum Spot: String, CaseIterable { case left, right, top, bottom, fill, center, full_screen, minimize, restore, close, front }

extension Act {
    func window(_ spot: Spot, _ step: Job.Step) throws {
        var all = try app.windows()
        if all.isEmpty { try open(); all = try app.windows() }
        let named = try step.inside.map { name in try all.filter { try $0.read()?.facts.names.contains { match($0, name) != nil } ?? false } } ?? Array(all.prefix(1))
        guard named.count == 1, let node = named.first else { throw Stop(why: named.isEmpty ? "it has no window \"\(short(step.inside ?? ""))\"" : "\(named.count) windows fit \"\(short(step.inside ?? ""))\"") }
        if try Seen.read(node)?.asksPermission == true { throw Stop(why: Self.permission) }
        try goOn()
        began = true
        func done(_ isSo: () throws -> Bool) throws { guard try until(most: 3, isSo) else { throw Stop(why: "the window does not go there. Some have a fixed size or place") } }
        switch spot {
        case .front: try front(); node.raise(); try done { try self.app.windows().first?.isSame(node) ?? false }
        case .minimize: node.hide(true); try done { node.isHidden() }
        case .restore: node.hide(false); node.full(false); try done { !node.isHidden() && !node.isFull() }
        case .full_screen:
            try front()
            // While another animation runs, macOS does not hear it.
            for _ in 0..<3 { node.full(true); if try until(most: 2.5, { node.isFull() }) { return } }
            throw Stop(why: "the window does not go to full screen")
        case .close:
            guard node.close() else { throw Stop(why: "this window has no button to close it") }
            // It may ask whether to save. Then that question is what the window shows.
            guard try until(most: 2, { try !self.app.windows().contains { $0.isSame(node) } }) else { throw Stop(why: "the window is still there, it may ask something first") }
        default:
            if node.isHidden() { node.hide(false) }
            if node.isFull() { for _ in 0..<3 where node.isFull() { node.full(false); _ = try until(most: 2.5) { !node.isFull() } }; mac.sleep(0.8) }  // it is still on its way
            // On its way out of full screen, it says nothing about its place for a moment.
            var place: CGRect?
            _ = try until(most: 3) { place = node.frame(); return place != nil }
            guard let now = place, let room = mac.room(at: CGPoint(x: now.midX, y: now.midY)) else { throw Stop(why: "it does not say where it is") }
            let w = room.width, h = room.height
            let goal: CGRect = switch spot {
            case .left: CGRect(x: room.minX, y: room.minY, width: w / 2, height: h)
            case .right: CGRect(x: room.midX, y: room.minY, width: w / 2, height: h)
            case .top: CGRect(x: room.minX, y: room.minY, width: w, height: h / 2)
            case .bottom: CGRect(x: room.minX, y: room.midY, width: w, height: h / 2)
            case .center: CGRect(x: room.midX - now.width / 2, y: room.midY - now.height / 2, width: now.width, height: now.height)
            default: room
            }
            node.place(goal)
            // Many have a smallest size. It is in its place when its corner is, and nothing hangs over the edge that does not have to.
            try done { node.frame().map { abs($0.minX - goal.minX) < 12 && abs($0.minY - goal.minY) < 12 || abs($0.maxX - goal.maxX) < 12 && abs($0.maxY - goal.maxY) < 12 } ?? false }
        }
    }
}
