import Foundation

/// Letters and digits only, in small letters and without accents: "Don’t Allow…" is dont allow.
func words(_ text: String) -> [String] {
    text.replacingOccurrences(of: "[’'ʼ]", with: "", options: .regularExpression)
        .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US"))
        .split { !$0.isLetter && !$0.isNumber }.map(String.init)
}

/// "sendButton" and "send-button" are two words.
/// macOS calls "bring the window to the front" ordering it, which has nothing to do with buying.
func hintWords(_ id: String) -> [String] { words(id.replacingOccurrences(of: "[oO]rder(Front|Out|Back)", with: "show", options: .regularExpression).replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)) }

extension Array where Element == String {
    /// Where these words stand in a row.
    func place(of part: [String]) -> Int? {
        guard !part.isEmpty, part.count <= count else { return nil }
        return (0...(count - part.count)).first { Array(self[$0..<($0 + part.count)]) == part }
    }
}

/// 0 the same, 1 begins with it, 2 has it somewhere. Whole words only.
func match(_ name: String, _ asked: String) -> Int? {
    let a = words(name), b = words(asked)
    guard !b.isEmpty else { return name.trimmingCharacters(in: .whitespaces) == asked.trimmingCharacters(in: .whitespaces) ? 0 : nil }
    return a == b ? 0 : a.place(of: b).map { $0 == 0 ? 1 : 2 }
}

/// One line, cut, so that a text on the screen cannot look like an answer of the tool.
func short(_ text: String, _ most: Int = 80) -> String {
    let line = String(text.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) || CharacterSet.newlines.contains($0) ? " " : Character($0) })
        .replacingOccurrences(of: "\"", with: "'")
    return line.count > most ? line.prefix(most) + "..." : line
}
