import Foundation

/// What VoiceOver says for one element with words in two languages: the app's own, and the
/// letter's, which a Norwegian voice reads (design-system 6.8 to 6.10).
struct SpokenLabel {
  private(set) var text = AttributedString()

  /// Adds words in the app's language. `norwegian` is the one among them that is Norwegian, as
  /// "vedtak" in "a decision (vedtak)" (3.4). Where it is there more than once, the last is meant:
  /// it stands in parentheses after the explanation. A word that is not there changes nothing.
  mutating func app(_ words: String, norwegian: String? = nil) {
    var part = AttributedString(words)
    if let norwegian, let range = words.lastWord(norwegian),
      let attributed = Range(range, in: part)
    {
      part[attributed].languageIdentifier = Self.letterLanguage
    }
    add(part)
  }

  /// Adds words of the letter, exactly as they are.
  mutating func letter(_ words: String) {
    var part = AttributedString(words)
    part.languageIdentifier = Self.letterLanguage
    add(part)
  }

  private static let letterLanguage = "nb"

  private mutating func add(_ part: AttributedString) {
    // A pause between the parts, unless the part before has one.
    if let last = text.characters.last {
      let pause = [".", "!", "?", ":"].contains(last) ? " " : ". "
      text += AttributedString(pause)
    }
    text += part
  }
}

extension String {
  /// Whether it says anything. Spaces, invisible characters and punctuation alone do not.
  var hasWords: Bool { contains { $0.isLetter || $0.isNumber } }

  /// Where `word` stands last as a word of its own, not as a part of a longer one.
  fileprivate func lastWord(_ word: String) -> Range<String.Index>? {
    ranges(of: word).last { range in
      !word.isEmpty && !(self[..<range.lowerBound].last?.isLetter ?? false)
        && !(self[range.upperBound...].first?.isLetter ?? false)
    }
  }
}
