import Foundation

/// What VoiceOver says for one element with words in two languages: the app's own, and the
/// letter's, which a Norwegian voice reads (design-system 6.8 to 6.10).
struct SpokenLabel {
  private(set) var text = AttributedString()

  /// Adds words in the app's language.
  mutating func app(_ words: String) { add(words, in: nil) }

  /// Adds words of the letter, exactly as they are.
  mutating func letter(_ words: String) { add(words, in: "nb") }

  private mutating func add(_ words: String, in language: String?) {
    // A pause between the parts, unless the part before has one.
    if let last = text.characters.last {
      let pause = [".", "!", "?", ":"].contains(last) ? " " : ". "
      text += AttributedString(pause)
    }
    var part = AttributedString(words)
    part.languageIdentifier = language
    text += part
  }
}

extension String {
  /// Whether it says anything. Spaces, invisible characters and punctuation alone do not.
  var hasWords: Bool { contains { $0.isLetter || $0.isNumber } }
}
