import Foundation

/// Letters and digits only, in small letters and without accents: "Don’t Allow…" is dont allow.
func words(_ text: String) -> [String] {
    // Nor what nobody sees, like the soft hyphens in long German words
    String(String.UnicodeScalarView(text.unicodeScalars.filter { $0.value < 0x80 ? $0 != "'" : !silent.contains($0.value) }))
        .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US"))
        .split { !$0.isLetter && !$0.isNumber }.map(String.init)
}

private let silent = Set<UInt32>([0x2019, 0x02BC, 0xAD, 0xFEFF] + Array(0x200B...0x200F) + Array(0x2060...0x206F) + Array(0x202A...0x202E) + [0x061C, 0x180E])

/// "sendButton" and "send-button" are two words.
/// macOS calls "bring the window to the front" ordering it, which has nothing to do with buying.
func hintWords(_ id: String) -> [String] { words(id.replacingOccurrences(of: "[oO]rder(Front|Out|Back)", with: "show", options: .regularExpression).replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)) }

extension Array where Element == String {
    /// Where these words stand in a row.
    func place(of part: [String]) -> Int? {
        guard !part.isEmpty, part.count <= count else { return nil }
        return (0...(count - part.count)).first { self[$0] == part[0] && (part.count == 1 || self[$0..<($0 + part.count)].elementsEqual(part)) }
    }
}

/// 0 the same, 1 begins with it, 2 has it somewhere. Whole words only.
/// A number like "#2" has to stand there just so. It is never the "2" of something else.
func match(_ name: String, _ asked: String) -> Int? {
    if asked.hasPrefix("#"), Fit.isNumber(asked), !Fit.says(name, asked) { return nil }
    let a = words(name), b = words(asked)
    guard !b.isEmpty else { return name.trimmingCharacters(in: .whitespaces) == asked.trimmingCharacters(in: .whitespaces) ? 0 : nil }
    return a == b ? 0 : a.place(of: b).map { $0 == 0 ? 1 : 2 }
}

/// One line, cut, so that a text on the screen cannot look like an answer of the tool.
func short(_ text: String, _ most: Int = 80) -> String {
    let line = String(text.unicodeScalars.filter { $0.value < 0x80 || $0.properties.generalCategory != .format }.map { CharacterSet.controlCharacters.contains($0) || CharacterSet.newlines.contains($0) ? " " : Character($0) })
        .replacingOccurrences(of: "\"", with: "'")
    return line.count > most ? line.prefix(most) + "..." : line
}
