import AppKit

do { Rules.closedByHost = try Options.closed(Array(CommandLine.arguments.dropFirst())) } catch {
    fputs("mitten: \((error as? Stop)?.why ?? "\(error)")\n\(Options.usage)\n", stderr)
    exit(2)
}
setvbuf(stdout, nil, _IOLBF, 0)
RealProgram.warmUp()
let calls = Calls(RealMac()) { print($0) }
Thread.detachNewThread {
    while let line = readLine() { calls.take(line) }
    calls.end()
    exit(0)
}
RunLoop.main.run()  // without it, macOS never tells this program which apps run
