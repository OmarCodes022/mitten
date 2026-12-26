import CoreGraphics
import Foundation

/// What the tool needs from a Mac. The real one is in mac/, the pretended one in tests/.
protocol Mac: AnyObject {
    func program(_ name: String) throws -> Program
    /// The windows that can be seen now, the one in front first.
    func screen() throws -> [(app: Program, box: CGRect)]
    var now: Double { get }
    func sleep(_ seconds: Double)
}

protocol Program: AnyObject {
    var id: String { get }        // bundle id
    var name: String { get }
    var isRegular: Bool { get }   // has a place in the Dock
    func windows() throws -> [Node]  // the one with the focus first
    func menuBar() throws -> Node?
    func focused() throws -> Node?   // asked anew each time
    func isFront() -> Bool
    func bringToFront()
    func key(_ key: Key)
    func type(_ text: String)     // as key events, to this program only
    func softReturn()             // a new line that sends nothing
    func menus() -> [Node]        // what a right click has opened
    func at(_ place: CGPoint) -> Node?  // what lies there on the screen, if it belongs to this program
    func rightClick(_ place: CGPoint)
    func scroll(_ way: Way, _ place: CGPoint)     // about half a page
    func drag(_ from: CGPoint, _ to: CGPoint)     // with the mouse of the user, which goes back afterwards
}

protocol Node: AnyObject {
    /// nil when it is gone. Throws when the app does not answer.
    func read() throws -> (facts: Facts, children: [Node])?
    func isSame(_ other: Node) -> Bool
    func parent() -> Node?
    func canPress() -> Bool
    func press() -> Pressed
    func showMenu() -> Pressed
    func reveal()                 // scrolls it into sight, where the app can do that
    func focus()
    func select(_ range: NSRange) -> Bool  // true when it reads back as asked
    func insert(_ text: String) -> Bool    // over the selection, without the keyboard
    func defaultButton() -> Node?          // of a window
    func frame() -> CGRect?                // on the screen, from the top
}

enum Pressed { case yes, no, unsure }
enum Way: String, CaseIterable { case up, down, left, right }
enum Key: String, CaseIterable { case enter = "return", escape, up, down, left, right }

struct Facts: Equatable {
    var role = "", subrole = "", names: [String] = [], hints: [String] = []
    var value: String?, placeholder: String?, enabled = true, box: CGRect?

    static let fields: Set = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    static let content: Set = ["AXLink", "AXRow", "AXCell", "AXStaticText", "AXHeading", "AXImage", "AXGroup", "AXOutlineRow"]
    static let lists: Set = ["AXList", "AXTable", "AXOutline", "AXRow", "AXCell", "AXGrid", "AXBrowser"]
    static let controls: Set = ["AXButton", "AXLink", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXMenuItem", "AXTab", "AXDisclosureTriangle", "AXSwitch", "AXToggle"]
    static let dialogs: Set = ["AXSheet", "AXDialog", "AXSystemDialog", "AXApplicationDialog", "AXApplicationAlertDialog", "AXApplicationAlert"]

    var isField: Bool { Self.fields.contains(role) }
    var isSecret: Bool { subrole == "AXSecureTextField" || role == "AXSecureTextField" }
    var isDialog: Bool { Self.dialogs.contains(role) || Self.dialogs.contains(subrole) }
    /// What stands in a field. Some web fields give their hint as their value, and editors like the one of Discord keep an invisible letter
    /// in an empty field.
    var text: String {
        guard let value else { return "" }
        let seen = Self.visible(value)
        return seen.trimmingCharacters(in: .whitespaces).isEmpty || ([placeholder].compactMap { $0 } + names).contains { Self.visible($0) == seen.trimmingCharacters(in: .whitespaces) } ? "" : seen
    }
    private static func visible(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter { !["\u{FEFF}", "\u{200B}", "\u{2060}"].contains($0) })).trimmingCharacters(in: .newlines)
    }
}

/// Why it stopped, in words for the model.
struct Stop: Error {
    var why: String, near: [String] = []
    static let busy = "the app does not answer"
}
