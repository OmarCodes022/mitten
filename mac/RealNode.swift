import ApplicationServices

final class RealNode: Node {
    let it: AXUIElement
    init(_ it: AXUIElement) { self.it = it }

    private static let asked = [kAXRoleAttribute, kAXSubroleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute, kAXPlaceholderValueAttribute,
                                kAXEnabledAttribute, kAXIdentifierAttribute, "AXDOMIdentifier", kAXChildrenAttribute, kAXPositionAttribute, kAXSizeAttribute]

    /// All in one question to the app, because each costs a round trip.
    func read() throws -> (facts: Facts, children: [Node])? {
        var raw: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(it, Self.asked as CFArray, [], &raw)
        if error == .cannotComplete { throw Stop(why: Stop.busy) }
        guard error == .success, let v = raw as? [AnyObject], v.count == Self.asked.count else { return nil }
        func text(_ n: Int) -> String? { (v[n] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        var f = Facts(role: text(0) ?? "", subrole: text(1) ?? "")
        guard !f.role.isEmpty else { return nil }
        f.names = [text(2), text(3)].compactMap { $0 }
        if f.isField, f.names.isEmpty, let label = it.element(kAXTitleUIElementAttribute) { f.names = [label.get(kAXValueAttribute) as? String ?? label.get(kAXTitleAttribute) as? String].compactMap { $0 } }
        if f.names.isEmpty, let help = text(4) { f.names = [help] }
        if !f.isSecret { f.value = v[5] as? String ?? (v[5] as? NSNumber)?.stringValue }
        if ["AXStaticText", "AXHeading"].contains(f.role), f.names.isEmpty, let value = f.value, !value.isEmpty { f.names = [value] }
        f.placeholder = text(6)
        f.enabled = v[7] as? Bool ?? true
        f.hints = [text(8), text(9)].compactMap { $0 }
        f.box = Self.box(v[11], v[12])
        return (f, (v[10] as? [AnyObject] ?? []).compactMap(AXUIElement.from).map(RealNode.init))
    }

    func isSame(_ other: Node) -> Bool { (other as? RealNode).map { CFEqual(it, $0.it) } ?? false }
    func parent() -> Node? { it.element(kAXParentAttribute).map(RealNode.init) }
    func frame() -> CGRect? {
        guard let a = it.get(kAXPositionAttribute), let b = it.get(kAXSizeAttribute) else { return nil }
        return Self.box(a, b)
    }
    private static func box(_ a: AnyObject, _ b: AnyObject) -> CGRect? {
        var at = CGPoint.zero, size = CGSize.zero
        guard CFGetTypeID(a) == AXValueGetTypeID(), CFGetTypeID(b) == AXValueGetTypeID(),
              AXValueGetValue(a as! AXValue, .cgPoint, &at), AXValueGetValue(b as! AXValue, .cgSize, &size), size.width > 0, size.height > 0,
              [at.x, at.y, size.width, size.height].allSatisfy({ $0.isFinite && abs($0) < 1_000_000 }) else { return nil }
        return CGRect(origin: at, size: size)
    }
    func place(_ box: CGRect) {
        var at = box.origin, size = box.size
        guard let p = AXValueCreate(.cgPoint, &at), let s = AXValueCreate(.cgSize, &size) else { return }
        // In the mode for screen readers, which reading its pages turns on, Chrome only goes half of the way.
        var pid: pid_t = 0
        AXUIElementGetPid(it, &pid)
        let app = AXUIElementCreateApplication(pid), mode = "AXEnhancedUserInterface", isOn = app.get(mode) as? Bool ?? false
        if isOn { AXUIElementSetAttributeValue(app, mode as CFString, kCFBooleanFalse) }
        defer { if isOn { for _ in 0..<2 where AXUIElementSetAttributeValue(app, mode as CFString, kCFBooleanTrue) != .success { usleep(200_000) } } }
        for (name, value) in [(kAXSizeAttribute, s), (kAXPositionAttribute, p), (kAXSizeAttribute, s)] { AXUIElementSetAttributeValue(it, name as CFString, value) }  // twice, because a size that hangs over the edge is cut
    }
    private func flag(_ name: String, _ yes: Bool) { AXUIElementSetAttributeValue(it, name as CFString, yes ? kCFBooleanTrue : kCFBooleanFalse) }
    func hide(_ yes: Bool) { flag(kAXMinimizedAttribute, yes) }
    func isHidden() -> Bool { it.get(kAXMinimizedAttribute) as? Bool ?? false }
    func full(_ yes: Bool) { flag("AXFullScreen", yes) }
    func isFull() -> Bool { it.get("AXFullScreen") as? Bool ?? false }
    func close() -> Bool { it.element(kAXCloseButtonAttribute).map { AXUIElementPerformAction($0, kAXPressAction as CFString) != .attributeUnsupported } ?? false }
    func raise() { AXUIElementPerformAction(it, kAXRaiseAction as CFString) }
    func letters() -> Int { (it.get(kAXValueAttribute) as? String)?.count ?? (it.get(kAXNumberOfCharactersAttribute) as? Int) ?? 0 }
    func address() -> String? { (it.get(kAXURLAttribute) as? URL)?.absoluteString ?? it.get(kAXDocumentAttribute) as? String }
    func selected() -> String? {
        if let text = it.get(kAXSelectedTextAttribute) as? String, !text.isEmpty { return text }
        guard let range = it.get("AXSelectedTextMarkerRange") else { return nil }  // web pages have their own way
        var out: AnyObject?
        return AXUIElementCopyParameterizedAttributeValue(it, "AXStringForTextMarkerRange" as CFString, range, &out) == .success ? out as? String : nil
    }
    func defaultButton() -> Node? { it.element(kAXDefaultButtonAttribute).map(RealNode.init) }

    func ends() -> ClosedRange<Double>? {
        guard let a = (it.get(kAXMinValueAttribute) as? NSNumber)?.doubleValue, let b = (it.get(kAXMaxValueAttribute) as? NSNumber)?.doubleValue, a < b else { return nil }
        return a...b
    }
    func put(_ value: Double) -> Bool { canSet(kAXValueAttribute) && AXUIElementSetAttributeValue(it, kAXValueAttribute as CFString, value as CFNumber) == .success }
    func date() -> Date? { it.get(kAXValueAttribute) as? Date }
    func put(_ date: Date) -> Bool { canSet(kAXValueAttribute) && AXUIElementSetAttributeValue(it, kAXValueAttribute as CFString, date as CFDate) == .success }
    func nudge(up: Bool) -> Bool { AXUIElementPerformAction(it, (up ? kAXIncrementAction : kAXDecrementAction) as CFString) == .success }

    private var actions: [String] { var a: CFArray?; return AXUIElementCopyActionNames(it, &a) == .success ? a as? [String] ?? [] : [] }
    private func canSet(_ name: String) -> Bool { var yes = DarwinBoolean(false); return AXUIElementIsAttributeSettable(it, name as CFString, &yes) == .success && yes.boolValue }
    func canPress() -> Bool { actions.contains(kAXPressAction) || (it.get(kAXRoleAttribute) as? String == "AXRow" && canSet(kAXSelectedAttribute)) }
    func press() -> Pressed {
        let error = actions.contains(kAXPressAction) ? AXUIElementPerformAction(it, kAXPressAction as CFString) : AXUIElementSetAttributeValue(it, kAXSelectedAttribute as CFString, kCFBooleanTrue)
        // An app that opens a window in answer to it often answers too late.
        return error == .success ? .yes : [.cannotComplete, .failure].contains(error) ? .unsure : .no
    }

    func showMenu() -> Pressed {
        guard actions.contains(kAXShowMenuAction) else { return .no }
        return AXUIElementPerformAction(it, kAXShowMenuAction as CFString) == .success ? .yes : .unsure
    }
    /// Written "Name:Close\nTarget:0x0\nSelector:(null)". The usual ones begin with AX.
    private var custom: [(raw: String, name: String)] {
        actions.filter { $0.hasPrefix("Name:") }.compactMap { raw in
            var text: CFString?
            return AXUIElementCopyActionDescription(it, raw as CFString, &text) == .success ? (raw, text as String? ?? "") : nil
        }.filter { !$0.name.isEmpty }
    }
    func extras() -> [String] { custom.map(\.name) }
    func perform(_ extra: String) -> Bool { custom.first { $0.name == extra }.map { AXUIElementPerformAction(it, $0.raw as CFString) == .success } ?? false }
    func reveal() { AXUIElementPerformAction(it, "AXScrollToVisible" as CFString) }

    func focus() { AXUIElementSetAttributeValue(it, kAXFocusedAttribute as CFString, kCFBooleanTrue) }
    func select(_ range: NSRange) -> Bool {
        var new = CFRange(location: range.location, length: range.length), now = CFRange()
        guard let value = AXValueCreate(.cfRange, &new) else { return false }
        AXUIElementSetAttributeValue(it, kAXSelectedTextRangeAttribute as CFString, value)
        guard let back = it.get(kAXSelectedTextRangeAttribute), CFGetTypeID(back) == AXValueGetTypeID(), AXValueGetValue(back as! AXValue, .cfRange, &now) else { return false }
        return now.location == new.location && now.length == new.length
    }
    func mark(end: Bool) -> Bool? {
        func ask(_ name: String, _ about: AnyObject) -> AnyObject? { var out: AnyObject?; return AXUIElementCopyParameterizedAttributeValue(it, name as CFString, about, &out) == .success ? out : nil }
        func text(_ a: AXTextMarker, _ b: AXTextMarker) -> String? { ask("AXStringForTextMarkerRange", AXTextMarkerRangeCreate(nil, a, b)) as? String }
        func ends(_ any: AnyObject?) -> (AXTextMarker, AXTextMarker)? { any.flatMap { CFGetTypeID($0) == AXTextMarkerRangeGetTypeID() ? (AXTextMarkerRangeCopyStartMarker($0 as! AXTextMarkerRange), AXTextMarkerRangeCopyEndMarker($0 as! AXTextMarkerRange)) : nil } }
        let selected = "AXSelectedTextMarkerRange"
        // Only Chrome and what is made with it. In the web view of macOS the numbers are right, and its marks are not.
        guard it.get("ChromeAXNodeId") != nil, canSet(selected), let (first, last) = ends(ask("AXTextMarkerRangeForUIElement", it)), let all = text(first, last) else { return nil }
        // A plain box whose text ends with a break has marks behind its end, which nothing can select. There the numbers are right.
        let value = it.get(kAXValueAttribute) as? String ?? ""
        if value.hasSuffix("\n"), all == value + "\n" { return nil }
        // Of a plain box, only the first 10,000 letters are told. Then nobody could see what comes behind them, or bring it back.
        if value.utf16.count < all.utf16.count { return false }
        AXUIElementSetAttributeValue(it, selected as CFString, AXTextMarkerRangeCreate(nil, end ? last : first, last))
        guard let (from, to) = ends(it.get(selected)) else { return false }
        return text(first, from) == (end ? all : "") && text(from, to) == (end ? "" : all) && text(to, last) == ""
    }
    func write(_ text: String) -> Bool { canSet(kAXValueAttribute) && AXUIElementSetAttributeValue(it, kAXValueAttribute as CFString, text as CFString) == .success }
    func insert(_ text: String) -> Bool {
        canSet(kAXSelectedTextAttribute) && AXUIElementSetAttributeValue(it, kAXSelectedTextAttribute as CFString, text as CFString) != .attributeUnsupported
    }
}

extension AXUIElement {
    static func from(_ any: AnyObject) -> AXUIElement? { CFGetTypeID(any) == AXUIElementGetTypeID() ? (any as! AXUIElement) : nil }
    func get(_ name: String) -> AnyObject? { var v: AnyObject?; return AXUIElementCopyAttributeValue(self, name as CFString, &v) == .success ? v : nil }
    func element(_ name: String) -> AXUIElement? { get(name).flatMap(Self.from) }
    func elements(_ name: String) -> [AXUIElement] { (get(name) as? [AnyObject] ?? []).compactMap(Self.from) }
}
