import Foundation

/// Presentation-only search over fields the caller already displays. Never
/// indexes the global catalogue, hidden family names, internal IDs or seeds.
public struct PuzzleCatalogueSearch: Sendable {
    private let terms: [String]

    public init(_ query: String) {
        terms = Self.normalized(query).split(separator: " ").map(String.init)
    }

    public var isEmpty: Bool { terms.isEmpty }

    /// Each search word may match any visible field, in any order.
    public func matches(_ visibleFields: [String]) -> Bool {
        guard !isEmpty else { return true }
        let fields = visibleFields.map(Self.normalized)
        return terms.allSatisfy { term in fields.contains { $0.contains(term) } }
    }

    private static func normalized(_ value: String) -> String {
        let folded = value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                   locale: Locale(identifier: "en_US_POSIX"))
        return String(folded.compactMap { character in
            if character == "'" || character == "’" { return nil }
            return character.isLetter || character.isNumber ? character : " "
        })
    }
}
