import Carbon

/// Where a letter lies on the keyboard of this user. On a French one, A is where others have Q.
enum Layout {
    static func key(for letter: String) -> (code: CGKeyCode, shift: Bool)? {
        DispatchQueue.main.sync {  // macOS only answers this on the main thread
            guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(), let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
            let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
            return data.withUnsafeBytes { bytes in
                guard let layout = bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return nil }
                for shift in [false, true] {
                    for code in 0..<UInt16(51) {
                        var dead: UInt32 = 0, count = 0, out = [UniChar](repeating: 0, count: 4)
                        guard UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), shift ? 2 : 0, UInt32(LMGetKbdType()), OptionBits(1 << kUCKeyTranslateNoDeadKeysBit), &dead, 4, &count, &out) == noErr, count > 0 else { continue }
                        if String(utf16CodeUnits: out, count: count) == letter { return (code, shift) }
                    }
                }
                return nil
            }
        }
    }
}
