import AppKit

/// Opens an app that does not run yet. Only by its exact name or id, and only from where apps are installed.
enum Installed {
    private static let folders = ["/Applications", "/System/Applications", "/Applications/Utilities", "/System/Applications/Utilities", NSHomeDirectory() + "/Applications"]

    /// As if somebody had clicked it, in front, and without what this program was started with. Opened behind, macOS does not let it come to the front.
    static func open(_ name: String) -> NSRunningApplication? {
        guard let place = find(name), let id = Bundle(url: place)?.bundleIdentifier else { return nil }
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        open.arguments = [place.path]
        open.environment = ["PATH": "/usr/bin:/bin"]
        guard (try? open.run()) != nil else { return nil }
        open.waitUntilExit()
        for _ in 0..<60 {
            if let app = RealMac.running().first(where: { $0.bundleIdentifier == id }) { return app }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return nil
    }
    private static func find(_ name: String) -> URL? {
        if name.contains("."), let byID = NSWorkspace.shared.urlForApplication(withBundleIdentifier: name) { return byID }
        // macOS knows where the others are, as with "open -a". Not from a disk image or a temporary folder.
        if let path = NSWorkspace.shared.fullPath(forApplication: name), match((path as NSString).lastPathComponent.replacingOccurrences(of: ".app", with: ""), name) == 0,
           !["/Volumes/", "/private/", "/tmp/", "/var/"].contains(where: path.hasPrefix) { return URL(fileURLWithPath: path) }
        let all = folders.flatMap { f in ((try? FileManager.default.contentsOfDirectory(atPath: f)) ?? []).filter { $0.hasSuffix(".app") }.map { URL(fileURLWithPath: f + "/" + $0) } }
        let fit = all.filter { app in [app.deletingPathExtension().lastPathComponent, FileManager.default.displayName(atPath: app.path)].contains { match($0.replacingOccurrences(of: ".app", with: ""), name) == 0 } }
        return fit.count == 1 ? fit[0] : nil
    }
}
