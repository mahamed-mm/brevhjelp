/// Invisible help for the system's line breaking. The results are only for drawing: what
/// VoiceOver says, and every value that is compared, keeps the string as it came.
///
/// Left alone, the system breaks "1 180 kroner" after the 1, and a word that is wider than the
/// line between any two characters: "23.01.202" and "7" is another date.
public enum LineBreaks {
  /// A line may end here (U+200B). It has no width and no hyphen.
  public static let opportunity: Character = "\u{200B}"
  /// No line ends here (U+2060).
  private static let joiner: Character = "\u{2060}"

  /// Digit groups are parted by one of these or by a space.
  private static let separators: Set<Character> = [
    ".", ",", ":", "/", "-", "\u{2013}", "\u{A0}", "\u{202F}",
  ]

  /// `text` with a place to break after every separator inside a number, as "23.01.2027".
  ///
  /// A digit group that is itself wider than the line, as in a phone number without spaces, still
  /// breaks.
  public static func betweenDigitGroups(_ text: String) -> String {
    let characters = Array(text)
    var result = ""
    for (index, character) in characters.enumerated() {
      result.append(character)
      guard separators.contains(character), index > 0, index + 1 < characters.count else {
        continue
      }
      let before = characters[index - 1]
      if (before.isNumber || before.isLetter) && characters[index + 1].isNumber {
        result.append(opportunity)
      }
    }
    return result
  }

  /// For a line that can hold every one of `piecesToKeepWhole(in:)`: no number is broken.
  static func forAWideLine(_ text: String) -> String {
    let characters = Array(text)
    return characters.indices.reduce(into: "") { result, index in
      result.append(characters[index])
      if isSpaceInNumber(characters, index) { result.append(joiner) }
    }
  }

  /// For a line that cannot: numbers break between their digit groups, and the marks at the end,
  /// as in "brevet.»", take the last letter with them.
  static func forANarrowLine(_ text: String) -> String {
    let marks = text.reversed().prefix(while: \.isPunctuation).count
    let words = text.dropLast(marks)
    guard marks > 0, let last = words.last,
      !(last.isNumber && words.dropLast().last?.isNumber == true)
    else { return betweenDigitGroups(text) }
    return betweenDigitGroups(String(words.dropLast())) + String(opportunity) + String(last)
      + text.suffix(marks)
  }

  /// The numbers with more than one digit group, and the last word when marks follow it.
  static func piecesToKeepWhole(in text: String) -> [String] {
    let characters = Array(text)
    let pieces = characters.indices.split { index in
      characters[index].isBreakingSpace && !isSpaceInNumber(characters, index)
    }.map { String(characters[$0]) }
    var kept = pieces.filter { piece in
      piece.contains(where: \.isBreakingSpace) || betweenDigitGroups(piece) != piece
    }
    if let last = pieces.last, last.last?.isPunctuation == true { kept.append(last) }
    return kept
  }

  /// Whether there is a space at `index` with a digit on both sides.
  static func isSpaceInNumber(_ characters: [Character], _ index: Int) -> Bool {
    characters[index].isBreakingSpace && !characters[index].isNewline
      && index > 0 && index + 1 < characters.count
      && characters[index - 1].isNumber && characters[index + 1].isNumber
  }
}

extension Character {
  /// White space where a line may end.
  var isBreakingSpace: Bool { isWhitespace && self != "\u{A0}" && self != "\u{202F}" }
}
