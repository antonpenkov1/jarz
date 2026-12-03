import Foundation

/// Tags live inside the note as #words ("Lunch #cafe"), so they need no
/// storage changes, sync for free and are found by the history search.
enum Tags {
    private static let regex = try! NSRegularExpression(pattern: "#[\\p{L}\\p{N}_-]+")

    /// Lowercased tags in order of appearance, without duplicates: "#Cafe #cafe" → ["#cafe"].
    static func extract(_ note: String) -> [String] {
        let range = NSRange(note.startIndex..., in: note)
        var seen = Set<String>()
        return regex.matches(in: note, range: range).compactMap { match in
            guard let r = Range(match.range, in: note) else { return nil }
            let tag = note[r].lowercased()
            return seen.insert(tag).inserted ? tag : nil
        }
    }

    /// "cafe", "#cafe", " #Cafe " → "#cafe"; nil when nothing usable is left.
    static func normalize(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            .replacingOccurrences(of: " ", with: "_")
        let tag = "#" + trimmed.lowercased()
        return extract(tag).first == tag ? tag : nil
    }

    /// Adds the tag to the note, or removes it when it's already there.
    static func toggle(_ tag: String, in note: String) -> String {
        if extract(note).contains(tag) {
            let pattern = "\\s*" + NSRegularExpression.escapedPattern(for: tag) + "(?![\\p{L}\\p{N}_-])"
            let cleaned = note.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
            return cleaned.trimmingCharacters(in: .whitespaces)
        }
        let base = note.trimmingCharacters(in: .whitespaces)
        return base.isEmpty ? tag : base + " " + tag
    }

    /// Most used tags first, ties broken by the most recent use.
    static func popular(in transactions: [MoneyTransaction], limit: Int = 8) -> [String] {
        var count: [String: Int] = [:]
        var last: [String: Date] = [:]
        for t in transactions {
            for tag in extract(t.note) {
                count[tag, default: 0] += 1
                last[tag] = max(last[tag] ?? .distantPast, t.date)
            }
        }
        return count.keys.sorted {
            (count[$0]!, last[$0]!) > (count[$1]!, last[$1]!)
        }
        .prefix(limit).map { $0 }
    }
}
