import AppKit

// Lines come in on one thread and jobs run on another, so that "stop" is heard in the middle of a job.
let lock = NSLock(), jobs = DispatchQueue(label: "jobs")
var gone = false, called = Set<String>()
func isOff(_ id: String) -> Bool { lock.withLock { gone || called.contains(id) } }

do { Rules.closedByHost = try Options.closed(Array(CommandLine.arguments.dropFirst())) } catch {
    fputs("mitten: \((error as? Stop)?.why ?? "\(error)")\n\(Options.usage)\n", stderr)
    exit(2)
}
setvbuf(stdout, nil, _IOLBF, 0)
let mac = RealMac()
RealProgram.warmUp()
Thread.detachNewThread {
    while let line = readLine() {
        let ask = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any]
        if ask?["method"] as? String == "notifications/cancelled" {
            if let id = (ask?["params"] as? [String: Any])?["requestId"] { lock.withLock { _ = called.insert("\(id)") } }
            continue
        }
        let id = ask?["id"].map { "\($0)" } ?? ""
        jobs.async { if let answer = Server.answer(line, mac, stopped: { isOff(id) }), !isOff(id) { print(answer) } }
    }
    lock.withLock { gone = true }  // the client has ended
    jobs.async { exit(0) }
}
RunLoop.main.run()  // without it, macOS never tells this program which apps run
