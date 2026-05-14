import Foundation

extension String {
    func normalizedAliasPhrase() -> String {
        let apostropheNormalized = replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "`", with: "'")
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: "Ё", with: "е")
        let folded = apostropheNormalized.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let allowedScalars = CharacterSet.letters
            .union(.decimalDigits)
            .union(.whitespacesAndNewlines)
            .union(CharacterSet(charactersIn: "/&+"))
        let replacementScalar = UnicodeScalar(32)!
        var sanitizedScalars = String.UnicodeScalarView()

        for scalar in folded.unicodeScalars {
            sanitizedScalars.append(allowedScalars.contains(scalar) ? scalar : replacementScalar)
        }

        return String(sanitizedScalars)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { $0.isEmpty == false }
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
