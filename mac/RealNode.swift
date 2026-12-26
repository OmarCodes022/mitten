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
              AXValueGetValue(a as! AXValue, .cgPoint, &at), AXValueGetValue(b as! AXValue, .cgSize, &size), size.width > 0, size.height > 0 else { return nil }
        return CGRect(origin: at, size: size)
    }
    func defaultButton() -> Node? { it.element(kAXDefaultButtonAttribute).map(RealNode.init) }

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
    func reveal() { AXUIElementPerformAction(it, "AXScrollToVisible" as CFString) }

    func focus() { AXUIElementSetAttributeValue(it, kAXFocusedAttribute as CFString, kCFBooleanTrue) }
    func select(_ range: NSRange) -> Bool {
        var new = CFRange(location: range.location, length: range.length), now = CFRange()
        guard let value = AXValueCreate(.cfRange, &new) else { return false }
        AXUIElementSetAttributeValue(it, kAXSelectedTextRangeAttribute as CFString, value)
        guard let back = it.get(kAXSelectedTextRangeAttribute), CFGetTypeID(back) == AXValueGetTypeID(), AXValueGetValue(back as! AXValue, .cfRange, &now) else { return false }
        return now.location == new.location && now.length == new.length
    }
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
