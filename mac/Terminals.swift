import AppKit
import Darwin

/// Which programs run in the terminals of an app, as macOS tells it to everybody.
extension RealProgram {
    private static let shells: Set = ["zsh", "bash", "sh", "fish", "dash", "ksh", "tcsh", "csh", "nu", "pwsh", "login"]

    func inTerminal() -> String? {
        var ask = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0], size = 0
        guard sysctl(&ask, 4, nil, &size, nil, 0) == 0 else { return "something" }
        size += 64 * MemoryLayout<kinfo_proc>.stride  // some may start in between
        var list = [kinfo_proc](repeating: kinfo_proc(), count: size / MemoryLayout<kinfo_proc>.stride)
        guard sysctl(&ask, 4, &list, &size, nil, 0) == 0 else { return "something" }
        list = Array(list.prefix(size / MemoryLayout<kinfo_proc>.stride))
        let up = Dictionary(list.map { ($0.kp_proc.p_pid, $0.kp_eproc.e_ppid) }) { a, _ in a }
        func isBelow(_ pid: pid_t) -> Bool {
            var at = pid
            for _ in 0..<30 { if at == app.processIdentifier { return true }; guard let next = up[at], next > 1 else { return false }; at = next }
            return false
        }
        func name(_ p: kinfo_proc) -> String { withUnsafeBytes(of: p.kp_proc.p_comm) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }.trimmingCharacters(in: CharacterSet(charactersIn: "-")) }
        let names = Dictionary(list.map { ($0.kp_proc.p_pid, name($0)) }) { a, _ in a }
        let line = Dictionary(list.map { ($0.kp_proc.p_pid, $0.kp_eproc.e_tdev) }) { a, _ in a }
        var found = false
        for p in list where p.kp_eproc.e_tdev != -1 && isBelow(p.kp_proc.p_pid) {
            found = true
            // Only the program in front of its terminal gets the keys.
            guard p.kp_eproc.e_pgid == p.kp_eproc.e_tpgid else { continue }
            // A script has the name of its shell too, but it was started by another one, and may be asking something.
            let its = name(p), above = up[p.kp_proc.p_pid], parent = above.flatMap { line[$0] == p.kp_eproc.e_tdev ? names[$0] : nil } ?? ""  // helpers of a prompt have a line of their own
            if !Self.shells.contains(its) || its != "login" && parent != "login" && Self.shells.contains(parent) { return its }
        }
        return found ? nil : "something"  // nothing is known, so it may be anything
    }
}
