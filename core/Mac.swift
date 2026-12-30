import CoreGraphics
import Foundation

/// What the tool needs from a Mac. The real one is in mac/, the pretended one in tests/.
protocol Mac: AnyObject {
    func program(_ name: String, opens: Bool) throws -> Program  // opens: when it does not run yet
    /// The windows that can be seen now, the one in front first.
    func screen() throws -> [(app: Program, box: CGRect)]
    /// The names of apps that only have windows elsewhere: on another desktop, or minimized.
    func elsewhere() -> [String]
    func room(at place: CGPoint) -> CGRect?   // of the display there, without the menu bar and the Dock
    func isFile(_ path: String) -> Bool
    func clipboard() -> Any                   // all that is copied
    func restore(_ old: Any)
    func copies() -> Int                      // goes up each time that anybody copies something
    func copy(file: String)
    func icons(everywhere: Bool) throws -> [Icon]  // at the right of the menu bar. everywhere: also on bars that look the same
    /// Another way to bring folded or hidden icons into sight, each time the next one. false when there is none left.
    func unfold(_ icon: Icon, _ attempt: Int) -> Bool
    func fold()                               // the mouse goes back
    func panels() -> [(id: Int, program: Program)]  // what icons have opened, above the windows
    func answers(within seconds: Double)      // how long an app gets for one answer
    var now: Double { get }
    func sleep(_ seconds: Double)
}

protocol Program: AnyObject {
    var id: String { get }        // bundle id
    var name: String { get }
    var isRegular: Bool { get }   // has a place in the Dock
    var isNew: Bool { get }       // was only opened for this job
    var isPanel: Bool { get }     // only what an icon has opened, not the app itself
    func answers() -> Bool        // false while it hangs. One that has quit has nothing to say, and that is an answer
    func windows() throws -> [Node]  // the one with the focus first
    func menuBar() throws -> Node?
    func focused() throws -> Node?   // asked anew each time
    func isFront() -> Bool
    func picture(in box: CGRect) -> Painted?  // of a window, nil when there may be none
    /// The name of a program that runs in one of its terminals, besides the shell that waits for a command. nil when there is none.
    func inTerminal() -> String?
    func bringToFront()
    func key(_ chord: Chord)
    func type(_ text: String)     // as key events, to this program only
    func softReturn()             // a new line that sends nothing
    func menus() -> [Node]        // what a right click has opened
    func at(_ place: CGPoint) -> Node?  // what lies there on the screen, if it belongs to this program
    func rightClick(_ place: CGPoint)
    func click(_ place: CGPoint, _ how: How, _ seconds: Double)  // seconds: how long it is held
    func letGo()                  // the mouse goes back, when hover has left it somewhere
    func draw(_ line: [CGPoint])
    func scroll(_ way: Way, _ place: CGPoint, _ far: Double)  // in points
    func drag(_ from: CGPoint, _ to: CGPoint, slowly: Bool)  // slowly: another app has to notice what comes. With the mouse of the user, which goes back afterwards
}

protocol Node: AnyObject {
    /// nil when it is gone. Throws when the app does not answer.
    func read() throws -> (facts: Facts, children: [Node])?
    func isSame(_ other: Node) -> Bool
    func parent() -> Node?
    func canPress() -> Bool
    func press() -> Pressed
    func showMenu() -> Pressed
    func extras() -> [String]     // what else the app offers for it, in its own words
    func perform(_ extra: String) -> Bool
    func reveal()                 // scrolls it into sight, where the app can do that
    func focus()
    func select(_ range: NSRange) -> Bool  // true when it reads back as asked
    /// Selects all of a draft on a web page, or goes to its end, and looks whether it did. Its text has breaks between paragraphs and signs for
    /// pictures that do not count as places there, so no number can say where that is in Chrome. nil: a number can.
    func mark(end: Bool) -> Bool?
    func insert(_ text: String) -> Bool    // over the selection, without the keyboard
    func write(_ text: String) -> Bool     // instead of all that stands in it, also on a web page behind other apps
    func defaultButton() -> Node?          // of a window
    func ends() -> ClosedRange<Double>?    // of a slider
    func put(_ value: Double) -> Bool
    func date() -> Date?                   // of a field for a date
    func put(_ date: Date) -> Bool
    func nudge(up: Bool) -> Bool           // one step more or less
    func frame() -> CGRect?                // on the screen, from the top
    func place(_ box: CGRect)     // of a window, like all below
    func hide(_ yes: Bool)
    func isHidden() -> Bool
    func full(_ yes: Bool)
    func isFull() -> Bool
    func close() -> Bool
    func raise()
    func letters() -> Int         // how many stand in a field, also in one for a secret. Never which
    func address() -> String?              // of a web page
    func selected() -> String?             // the text that is marked in it
}

enum Pressed: Error { case yes, no, unsure }
enum Way: String, CaseIterable { case up, down, left, right }

struct Facts: Equatable {
    var role = "", subrole = "", names: [String] = [], hints: [String] = []
    var value: String?, placeholder: String?, enabled = true, box: CGRect?

    static let fields: Set = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    static let content: Set = ["AXLink", "AXRow", "AXCell", "AXStaticText", "AXHeading", "AXImage", "AXGroup", "AXOutlineRow"]
    static let controls: Set = ["AXButton", "AXLink", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXMenuItem", "AXTab", "AXDisclosureTriangle", "AXSwitch", "AXToggle", "AXSlider", "AXIncrementor"]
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
    var why: String, near: [String] = [], hits: [Find.Hit] = []
    static let busy = "the app does not answer", wanted = "another call has the hands first"
}
