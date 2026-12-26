import Foundation

/// An app that starts this tool closes itself to it.
func hostTests() {
    func press(_ id: String) -> (failed: Bool, text: String, pressed: Int) {
        let b = N("Button", "Fine"), app = FakeApp(id, "Z", N("Window", "secret words", [b])), r = job(FakeMac(app), "Z", [["press": "Fine"]])
        return (r.failed, r.text, b.pressed)
    }
    check("open without the argument", press("com.example.host").pressed == 1)
    Rules.closedByHost = (try? Options.closed(["--closed", "com.example.Host", "--closed", "org.example.other"])) ?? []
    for id in ["com.example.host", "com.example.host.helper", "COM.EXAMPLE.HOST", "org.example.other"] {
        let r = press(id); check("closed by the host: \(id)", r.failed && r.pressed == 0 && !r.text.contains("secret words"), r.text)
    }
    check("other apps stay open", press("com.example.another").pressed == 1)
    check("the list of its own stays closed", press("com.apple.SecurityAgent").pressed == 0 && press("com.apple.Terminal").pressed == 1 && press("com.anthropic.claudefordesktop").pressed == 0)
    Rules.closedByHost = []

    check("no arguments", (try? Options.closed([])) == [])
    for (what, arguments) in [("no id", ["--closed"]), ("an empty id", ["--closed", ""]), ("another option for an id", ["--closed", "--closed"]), ("an unknown option", ["--open", "com.apple.Terminal"]), ("a loose word", ["com.example.host"])] {
        check("not started with \(what)", (try? Options.closed(arguments)) == nil)
    }
}
