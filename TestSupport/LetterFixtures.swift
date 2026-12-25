import Foundation

/// The made-up letters, for the app's tests. Compiled into every app test bundle.
enum LetterFixtures {
  static let ids = LetterFile.ids

  /// The text is without the blank lines around it: exactly what the mock proxy's fixture provider
  /// matches (it strips both sides).
  static func load(_ id: String) throws -> (text: String, json: Data) {
    let letter = try LetterFile(id)
    return (letter.text.trimmingCharacters(in: .whitespacesAndNewlines), letter.expected)
  }
}
