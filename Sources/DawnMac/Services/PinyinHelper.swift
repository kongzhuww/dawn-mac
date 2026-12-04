import Foundation

enum PinyinHelper {
    struct IndexedText: Sendable {
        let lowercased: String
        let pinyinFull: String
        let pinyinInitials: String
    }

    static func index(_ text: String) -> IndexedText {
        let lower = text.lowercased()
        let mutable = NSMutableString(string: text) as CFMutableString
        CFStringTransform(mutable, nil, kCFStringTransformToLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let latin = (mutable as String).lowercased()

        let words = latin
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        let full = words.joined()
        let initials = words.compactMap { $0.first }.map(String.init).joined()

        return IndexedText(
            lowercased: lower,
            pinyinFull: full,
            pinyinInitials: initials
        )
    }

    static func matches(query: String, candidates: [String]) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return true }

        let compactQuery = trimmed.replacingOccurrences(of: " ", with: "")
        for text in candidates where !text.isEmpty {
            let indexed = index(text)
            if indexed.lowercased.contains(trimmed) { return true }
            if !compactQuery.isEmpty {
                if indexed.pinyinFull.contains(compactQuery) { return true }
                if indexed.pinyinInitials.contains(compactQuery) { return true }
            }
        }
        return false
    }
}
