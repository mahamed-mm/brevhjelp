/// Invisible help for the system's line breaking. The results are only for drawing: what
/// VoiceOver says, and every value that is compared, keeps the string as it came.
///
/// Left alone, the system breaks "1 180 kroner" after the 1, and a word that is wider than the
/// line between any two characters: "23.01.202" and "7" is another date. In an address it adds a
/// hyphen, which is then read as a part of it.
public enum LineBreaks {
  /// A line may end here (U+200B). It has no width and no hyphen.
  public static let opportunity: Character = "\u{200B}"
  /// No line ends here (U+2060).
  private static let joiner: Character = "\u{2060}"

  /// Digit groups are parted by one of these or by a space.
  private static let separators: Set<Character> = [
    ".", ",", ":", "/", "-", "\u{2013}", "\u{A0}", "\u{202F}",
  ]

  /// `text` with a place to break after every separator inside a number, as "23.01.2027" and
  /// "SAK-2026-TEST-01".
  ///
  /// A digit group that is itself wider than the line, as in a phone number without spaces, still
  /// breaks.
  public static func betweenDigitGroups(_ text: String) -> String {
    broken(text) { before, separator, after in
      separators.contains(separator)
        && (before?.isAlphanumeric == true && after.isNumber
          || before?.isNumber == true && after.isLetter)
    }
  }

  /// `number` on one line, for a line that can hold it.
  public static func onOneLine(_ number: String) -> String {
    number.reduce(into: "") { result, character in
      result.append(character)
      if character.isBreakingSpace { result.append(joiner) }
    }
  }

  /// `text` for a line that can hold every one of `piecesToKeepWhole(in:)`: none is broken.
  static func forAWideLine(_ text: String) -> String {
    let characters = Array(text)
    var joined: Set<Int> = []
    for word in words(in: characters) {
      if word.isJoined { joined.insert(word.range.lowerBound - 1) }
      var end = word.range.lowerBound
      for part in parts(of: String(characters[word.range])).dropLast() {
        end += part.count
        // After these the system does not break.
        if ![".", ",", ":", "\u{A0}", "\u{202F}"].contains(characters[end - 1]) {
          joined.insert(end - 1)
        }
      }
    }
    return characters.indices.reduce(into: "") { result, index in
      result.append(characters[index])
      if joined.contains(index) { result.append(joiner) }
    }
  }

  /// `text` in parts to be drawn under each other, for the system draws nothing at all of one text
  /// that is higher than about 87,000 points. Each is about `limit` lines and never twice as many,
  /// if a line has room for eight characters, as it has at the largest text size. A text that is
  /// not longer is one part.
  ///
  /// The cut is at a line's end, which is not in either part. Where a line is itself that long it
  /// is after a space, and never inside a number or a date.
  static func drawnBlocks(of text: String, lines limit: Int) -> [String] {
    let characters = Array(text)
    let dates = DatePlace.places(in: characters)
    var blocks: [String] = []
    var (start, lines, inLine) = (0, 0, 0)
    func cut(at end: Int, next: Int) {
      blocks.append(String(characters[start..<end]))
      (start, lines, inLine) = (next, 0, 0)
    }
    for (index, character) in characters.enumerated().dropLast() {
      if character.isNewline {
        lines += 1 + inLine / 8
        inLine = 0
        if lines >= limit { cut(at: index, next: index + 1) }
      } else {
        inLine += 1
        if inLine / 8 >= limit, character.isBreakingSpace, !isSpaceInNumber(characters, index),
          !dates.contains(where: { $0.range.contains(index) })
        {
          cut(at: index + 1, next: index + 1)
        }
      }
    }
    return blocks + [String(characters[start...])]
  }

  /// The pieces of `text` that break in the wrong place when a line cannot hold them: dates,
  /// numbers of several groups, addresses, and the last word when marks follow it.
  static func piecesToKeepWhole(in text: String) -> [String] {
    let characters = Array(text)
    var pieces: [Range<Int>] = []
    for word in words(in: characters) {
      if word.isJoined, let last = pieces.last {
        pieces[pieces.count - 1] = last.lowerBound..<word.range.upperBound
      } else {
        pieces.append(word.range)
      }
    }
    let last = pieces.last
    return pieces.filter { range in
      let piece = characters[range]
      return range == last && piece.last?.isPunctuation == true
        || piece.contains(where: \.isBreakingSpace) || parts(of: String(piece)).count > 1
    }.map { String(characters[$0]) }
  }

  /// A word that is wider than the line breaks between these. One of them breaks only when it is
  /// wider than the line by itself.
  public static func parts(of word: String) -> [String] {
    parts(of: word, isAddress: isAddress(word))
  }

  /// The parts, ready for a line that may be too narrow for one of them: an address breaks
  /// without a hyphen. The marks at the end of the last word of a text, as in "brevet.»", take the
  /// last letter with them, or they could stand alone on the last line. After any other word they
  /// go on alone, for a word is easier to read whole (P218).
  public static func drawnParts(of word: String, isLast: Bool = true) -> [String] {
    let isAddress = isAddress(word)
    return parts(of: word, isAddress: isAddress).map { part in
      if isAddress {
        return broken(part) { _, character, after in
          character.isAlphanumeric && after.isAlphanumeric
        }
      }
      let marks = part.reversed().prefix(while: \.isPunctuation).count
      let letters = part.dropLast(marks)
      // Two digits are never parted for this.
      guard marks > 0, letters.count > 1, letters.last?.isLetter == true else { return part }
      // Without the joiner the system would look for the hyphens of "Fødselsnumme".
      let moved = isLast ? marks + 1 : marks
      return part.dropLast(moved) + String([joiner, opportunity]) + part.suffix(moved)
    }
  }

  private static func parts(of word: String, isAddress: Bool) -> [String] {
    let broken =
      isAddress
      ? broken(word) { before, separator, after in
        !separator.isAlphanumeric && before?.isAlphanumeric == true && after.isAlphanumeric
      } : betweenDigitGroups(word)
    return broken.split(separator: opportunity).map(String.init)
  }

  /// The words of the text, and whether the space before each is one inside a number or a date.
  private static func words(in characters: [Character]) -> [(range: Range<Int>, isJoined: Bool)] {
    var dates = DatePlace.places(in: characters)[...]
    return characters.indices.split { characters[$0].isBreakingSpace }.map { word in
      let space = word.lowerBound - 1
      dates = dates.drop { $0.range.upperBound <= space }
      let isInDate = dates.first?.range.contains(space) == true
      return (word, isInDate || isSpaceInNumber(characters, space))
    }
  }

  /// Whether there is a space at `index` with a digit on both sides.
  static func isSpaceInNumber(_ characters: [Character], _ index: Int) -> Bool {
    index > 0 && index + 1 < characters.count
      && characters[index].isBreakingSpace && !characters[index].isNewline
      && characters[index - 1].isNumber && characters[index + 1].isNumber
  }

  /// "nav.no", "https://…" and "post@…".
  private static func isAddress(_ word: String) -> Bool {
    if word.contains("@") || word.contains("://") { return true }
    guard word.contains(".") else { return false }
    let characters = Array(word)
    return characters.indices.dropFirst().dropLast(2).contains { index in
      characters[index] == "." && characters[index - 1].isAlphanumeric
        && characters[index + 1].isLetter && characters[index + 2].isLetter
    }
  }

  /// `text` with an opportunity after each character for which `mayBreak` says so. It gets the
  /// characters on both sides as well.
  private static func broken(
    _ text: String, where mayBreak: (Character?, Character, Character) -> Bool
  ) -> String {
    var result = ""
    var before: Character?
    for (character, after) in zip(text, text.dropFirst()) {
      result.append(character)
      if mayBreak(before, character, after) { result.append(opportunity) }
      before = character
    }
    return result + text.suffix(1)
  }
}

extension Character {
  /// White space where a line may end.
  var isBreakingSpace: Bool { isWhitespace && self != "\u{A0}" && self != "\u{202F}" }

  var isAlphanumeric: Bool { isLetter || isNumber }
}
