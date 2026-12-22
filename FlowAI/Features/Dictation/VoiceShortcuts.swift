import Foundation

/// Spoken codes that are replaced by text the user has written, e.g. "code 4".
struct VoiceShortcuts {
    private struct Shortcut {
        let words: [String]
        let pattern: String
        let text: String
    }

    private let shortcuts: [Shortcut]

    static var fileURL: URL {
        URL.applicationSupportDirectory.appending(path: "FlowAI/Voice Shortcuts.txt")
    }

    private static let template = """
        # Voice shortcuts: what you say = what gets typed.
        # One per line. Write \\n for a new line. Lines starting with # are ignored.
        # Remove the # from an example to use it. Do not put passwords here.
        #
        # code 1 = Best regards,\\nYour Name
        # code 4 = Our office is at 12 Example Road.

        """

    private static let numbers = [
        "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
        "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
        "eighteen", "nineteen", "twenty",
    ]

    init(_ source: String = "") {
        shortcuts = source.split(whereSeparator: \.isNewline).compactMap { line in
            let line = line.trimmingCharacters(in: .whitespaces)
            guard !line.hasPrefix("#"), let equals = line.firstIndex(of: "=") else { return nil }
            let words = line[..<equals].lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
            let text = line[line.index(after: equals)...]
                .trimmingCharacters(in: .whitespaces)
                .replacing("\\n", with: "\n")
            guard !words.isEmpty, !text.isEmpty else { return nil }
            return Shortcut(words: words, pattern: words.map(Self.pattern).joined(separator: "[\\s,.:-]*"), text: text)
        }
        // Longest first, so "code 4 short" is not taken for "code 4".
        .sorted { $0.pattern.count > $1.pattern.count }
    }

    /// Matches a number written either way: Whisper may give "4" or "four".
    private static func pattern(_ word: String) -> String {
        let number = Int(word) ?? numbers.firstIndex(of: word)
        if let number, numbers.indices.contains(number) {
            return "(?:\(number)|\(numbers[number]))"
        }
        return NSRegularExpression.escapedPattern(for: word)
    }

    func expand(_ text: String) -> String {
        var result = text
        for shortcut in shortcuts {
            // The full stop Whisper adds is dropped if the text already ends with punctuation.
            let ending = shortcut.text.last.map { ".!?:,".contains($0) } == true ? "[.,!?]?" : ""
            guard let regex = try? NSRegularExpression(
                pattern: "(?<![\\p{L}\\p{N}])\(shortcut.pattern)(?![\\p{L}\\p{N}])\(ending)",
                options: .caseInsensitive
            ) else { continue }
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: NSRegularExpression.escapedTemplate(for: shortcut.text)
            )
        }
        return result
    }

    /// Splits off a last word that may be the start of a code, for speech cut mid-sentence.
    func holdingBack(_ text: String) -> (ready: String, held: String) {
        var words = text.split(separator: " ")
        guard let last = words.last,
              shortcuts.contains(where: { $0.words.count > 1 && $0.words[0] == last.lowercased() })
        else { return (text, "") }
        words.removeLast()
        return (words.joined(separator: " "), String(last))
    }

    /// Read afresh each time, so edits apply to the next dictation.
    static func load(from url: URL = fileURL) -> VoiceShortcuts {
        VoiceShortcuts((try? String(contentsOf: url, encoding: .utf8)) ?? "")
    }

    /// Creates the file with instructions if needed, and returns where it is.
    static func prepareFile(at url: URL = fileURL) -> URL {
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try? template.write(to: url, atomically: true, encoding: .utf8)
        }
        return url
    }
}
