import DocumentText

/// A run of digit-like characters that could be a Norwegian national ID number.
/// Holds letter content: not Codable, description is counts only.
struct Candidate: Equatable, CustomStringConvertible, CustomDebugStringConvertible {
  let range: Range<String.Index>
  let digits: [Int]
  /// Characters `0`-`9` only; confusable letters are not counted.
  let trueDigitCount: Int
  /// Read as a number printed in two boxes: a line, or a sign that separates only there, stands
  /// between its first 6 and last 5 digits.
  var isInTwoBoxes = false
  /// Read as such a number with a sign of `isMiddleSign`, not a line.
  var isAroundASign = false

  var description: String { "Candidate(digits: \(digits.count), true: \(trueDigitCount))" }
  var debugDescription: String { description }
}

/// OCR-tolerant scan for ID-number candidates (docs/ai-pipeline.md 2.2).
/// Finds candidates only; it never validates them.
enum CandidateScanner {
  private static let maxSeparators = 6

  /// What stands between two digits, counted for the limit of 2.2. A blank beside a sign counts
  /// as part of that sign (P201): `dd. mm. yy - nnnnn` has three separators. A line break always
  /// counts, or the numbers of a list would be one run. Not every number is read so (`Groups`).
  private struct Gap {
    private var signs = 0
    private var lineBreaks = 0
    private var blanks = 0
    private var endsWithASign = false

    /// False when `c` is a second sign directly behind another: no number goes on there.
    mutating func add(_ c: Character, isSign: Bool) -> Bool {
      if isSign {
        guard !endsWithASign else { return false }
        signs += 1
      } else if c.isNewline {
        lineBreaks += 1
      } else {
        blanks += 1
      }
      endsWithASign = isSign
      return true
    }

    func count(everyBlank: Bool = false) -> Int {
      signs + lineBreaks + (everyBlank || signs == 0 ? blanks : 0)
    }

    /// What `count` cannot fall below, whatever follows in the gap.
    var leastCount: Int { signs + lineBreaks }
  }

  /// How many digits stand together between the gaps of a number: 2, 2, 2 and 5 in
  /// `dd. mm. yy - nnnnn`.
  private struct Groups {
    private var lengths = [0]

    mutating func addDigit(behindAGap: Bool) {
      if behindAGap { lengths.append(0) }
      lengths[lengths.count - 1] += 1
    }

    /// False where every blank counts for the limit: no ID number is printed in such groups.
    /// - A digit stands alone. Digits in boxes have rules of their own (`PrintedForms`), which
    ///   spare a boxed date.
    /// - `dd. mm. yyyy` stands at either end, the time or the sum of a deadline beside it.
    /// - Two dates `dd. mm. yy` and nothing else: a period.
    func mayHaveBlanksBesideSigns(_ digits: [Int]) -> Bool {
      func isShortDate(_ six: ArraySlice<Int>) -> Bool { isDate(six.prefix(4) + [2, 0, 0, 0]) }
      let date = [2, 2, 4]
      return !lengths.contains(1)
        && !(lengths.starts(with: date) && isDate(Array(digits.prefix(8))))
        && !(lengths.suffix(3) == date[...] && isDate(Array(digits.suffix(8))))
        && !(lengths == [2, 2, 2, 2, 2, 2] && isShortDate(digits.prefix(6))
          && isShortDate(digits.suffix(6)))
    }
  }

  /// Maximal runs. A valid date ends a run and is in none (P114). With `acrossDashes` off, a dash
  /// of `SeparatorKind.dash` ends one too.
  ///
  /// Every place is read twice: with each blank counted, and with the blanks beside a sign as part
  /// of it, where `Groups` allows that. The second reading alone would lose numbers: it goes on
  /// into the figures behind one, and a run that is too long is no candidate.
  static func candidates(
    in text: String, digitCounts: ClosedRange<Int>, acrossDashes: Bool = true
  ) -> [Candidate] {
    let characters = read(text)
    let short = runs(characters, digitCounts, acrossDashes: acrossDashes, everyBlank: true)
    let known = Set(short.map(\.range))
    return short
      + runs(characters, digitCounts, acrossDashes: acrossDashes, everyBlank: false)
      .filter { !known.contains($0.range) }
  }

  private static func runs(
    _ characters: (chars: [Character], values: [Int?], indices: [String.Index]),
    _ digitCounts: ClosedRange<Int>, acrossDashes: Bool, everyBlank: Bool
  ) -> [Candidate] {
    let (chars, values, indices) = characters
    let n = chars.count
    var result: [Candidate] = []
    var i = 0
    while i < n {
      guard let first = values[i] else {
        i += 1
        continue
      }
      var end = i
      var digits = [first]
      var trueDigits = isTrueDigit(chars[i]) ? 1 : 0
      var separators = 0
      var groups = Groups()
      groups.addDigit(behindAGap: false)
      var j = i + 1
      while true {
        var k = j
        var gap = Gap()
        var valid = true
        while k < n, let kind = separatorKind(chars[k]), acrossDashes || kind != .dash {
          valid = gap.add(chars[k], isSign: kind != .whitespace)
          guard valid else { break }
          k += 1
        }
        guard valid, separators + gap.count(everyBlank: everyBlank) <= maxSeparators, k < n,
          let value = values[k]
        else { break }
        separators += gap.count(everyBlank: everyBlank)
        groups.addDigit(behindAGap: k > j)
        digits.append(value)
        if isTrueDigit(chars[k]) { trueDigits += 1 }
        end = k
        j = k + 1
      }
      if digitCounts.contains(digits.count), trueDigits >= digits.count - 3,
        everyBlank || groups.mayHaveBlanksBesideSigns(digits)
      {
        result.append(
          Candidate(
            range: indices[i]..<indices[end + 1], digits: digits, trueDigitCount: trueDigits))
      }
      i = end + 1
    }
    return result
  }

  static func isTrueDigit(_ c: Character) -> Bool {
    c.isASCII && c.isNumber
  }

  /// Digit value of a character, ignoring the context-dependent `D`.
  private static func baseValue(_ c: Character) -> Int? {
    if c.isASCII, let d = c.wholeNumberValue { return d }
    return OCRConfusables.digitValue(c)
  }

  /// For each position: true when its token (maximal run of non-separators) holds a true digit.
  /// Confusable letters only map to digits inside such tokens (ruling R15). A dash of
  /// `SeparatorKind.dash` does not end a token: more letters are read as digits that way.
  private static func digitTokens(_ chars: [Character]) -> [Bool] {
    func endsToken(_ c: Character) -> Bool {
      let kind = separatorKind(c)
      return kind != nil && kind != .dash
    }
    var flags = [Bool](repeating: false, count: chars.count)
    var start = 0
    while start < chars.count {
      if endsToken(chars[start]) {
        start += 1
        continue
      }
      var end = start
      var hasDigit = false
      while end < chars.count, !endsToken(chars[end]) {
        if isTrueDigit(chars[end]) { hasDigit = true }
        end += 1
      }
      if hasDigit { for p in start..<end { flags[p] = true } }
      start = end
    }
    return flags
  }

  private static func digitValue(_ chars: [Character], _ inDigitToken: [Bool], _ i: Int) -> Int? {
    guard inDigitToken[i] else { return nil }
    if let v = baseValue(chars[i]) { return v }
    // `D` reads as 0 only directly between digit-like characters, never at a word start.
    if chars[i] == "D", i > 0, i + 1 < chars.count,
      baseValue(chars[i - 1]) != nil, baseValue(chars[i + 1]) != nil
    {
      return 0
    }
    return nil
  }

  /// True for the separators of pipeline 2.2 that may sit between digit-like characters.
  static func isSeparator(_ c: Character) -> Bool { separatorKind(c) != nil }

  enum SeparatorKind {
    case whitespace, other
    /// Counts like the hyphen (ruling P84).
    case dash
  }

  static func separatorKind(_ c: Character) -> SeparatorKind? {
    switch c {
    case ".", "-", "\u{2013}", "/", ":": return .other
    case "\u{2010}", "\u{2011}", "\u{2012}", "\u{2014}", "\u{2212}": return .dash
    default: return c.isWhitespace ? .whitespace : nil
    }
  }

  /// Signs that separate the first 6 digits of a number from its last 5, and nothing else (P161):
  /// a bullet also begins each line of a list, and a middle dot stands between a date and a time.
  static func isMiddleSign(_ c: Character) -> Bool {
    switch c {
    case "\u{B7}", "\u{2022}", "\u{2015}", "\u{FE58}", "\u{FE63}", "\u{FF0D}": return true
    default: return false
    }
  }

  /// The characters of `text`, where the dash that ends a page marker is no separator. Without
  /// this the page number and the dash would join the number at the top of the page.
  private static func characters(of text: String) -> [Character] {
    let marker = /(\u{2014} Page [0-9]+ )\u{2014}/
    return Array(text.replacing(marker) { "\($0.output.1)#" })
  }

  /// The characters of `text`, the digit each is read as where it is digit-like, and the index of
  /// each and of the end. The digits of a valid date have no value, so no rule can take a part of
  /// one (P103, P114): a due date beside an amount or a time must stay whole.
  static func read(_ text: String) -> (
    chars: [Character], values: [Int?], indices: [String.Index]
  ) {
    let chars = characters(of: text)
    let inDigitToken = digitTokens(chars)
    var values = chars.indices.map { digitValue(chars, inDigitToken, $0) }
    for i in dates(in: chars).joined() { values[i] = nil }
    return (chars, values, Array(text.indices) + [text.endIndex])
  }
}

// MARK: Dates (rulings P101, P103, P114, P116)

extension CandidateScanner {
  static let dateLength = 10

  /// Every valid `dd.mm.yyyy` in true digits, with no true digit directly before or after it.
  static func dates(in chars: [Character]) -> [Range<Int>] {
    chars.indices.dropLast(dateLength - 1).map { $0..<$0 + dateLength }.filter { range in
      let start = range.lowerBound
      guard chars[start + 2] == ".", chars[start + 5] == ".",
        start == 0 || !isTrueDigit(chars[start - 1]),
        range.upperBound == chars.count || !isTrueDigit(chars[range.upperBound])
      else { return false }
      return isDate(chars[range].filter(isTrueDigit).compactMap(\.wholeNumberValue))
    }
  }

  /// Every `ddmmyyyy` in true digits, with no true digit directly before or after it.
  static func datesInEightDigits(in chars: [Character]) -> [Range<Int>] {
    chars.split { !isTrueDigit($0) }
      .filter { isDate($0.compactMap(\.wholeNumberValue)) }.map(\.indices)
  }

  /// True when the last eight true digits before `end` are ddmmyyyy, whatever separators and lines
  /// stand between them. No number hides behind this: the century would be its month.
  static func endsADate(at end: Int, in chars: [Character]) -> Bool {
    var digits: [Int] = []
    var i = end - 1
    while i >= 0, digits.count < 8 {
      if isTrueDigit(chars[i]), let digit = chars[i].wholeNumberValue {
        digits.insert(digit, at: 0)
      } else if !isSeparator(chars[i]), !OCRConfusables.isLine(chars[i]) {
        return false
      }
      i -= 1
    }
    return isDate(digits)
  }

  /// True for the digits of ddmmyyyy: day 01 to 31, month 01 to 12, year 1900 to 2099.
  static func isDate(_ digits: [Int]) -> Bool {
    digits.count == 8 && (1...31).contains(digits[0] * 10 + digits[1])
      && (1...12).contains(digits[2] * 10 + digits[3])
      && (19...20).contains(digits[4] * 10 + digits[5])
  }
}

// MARK: Window mode (rulings R16, R18, R21, P81, P84)

extension CandidateScanner {
  /// Every run of `length` digit-like characters joined only by separators, with no true digit
  /// directly before or after it. So a window begins at the start of a group of digit-like
  /// characters or behind a look-alike letter in it, and ends at the end of a group or before a
  /// look-alike letter: a table border is often read as one (`|`, `!`, `l`, `I`, …). A number
  /// with a true digit glued to it is never split off.
  ///
  /// The 2.2 limits hold per window: at most 6 separators, where a blank beside a sign is part of
  /// it where `Groups` allows that (P201), never two non-whitespace separators in a row, at least
  /// `length − 3` true digits. No window crosses a page marker, and none shares a character with a
  /// valid date (P103). From each place two readings are tried, without and with
  /// a line between two boxes. Windows may overlap; nothing is validated here.
  static func windows(in text: String, length: Int) -> [Candidate] {
    let (chars, values, indices) = read(text)
    var result: [Candidate] = []
    for start in chars.indices
    where values[start] != nil && (start == 0 || !isTrueDigit(chars[start - 1])) {
      for inTwoBoxes in [false, true] {
        guard
          let window = window(
            from: start, length: length, inTwoBoxes: inTwoBoxes, chars, values),
          window.end == chars.count || !isTrueDigit(chars[window.end])
        else { continue }
        result.append(
          Candidate(
            range: indices[start]..<indices[window.end], digits: window.digits,
            trueDigitCount: window.trueDigits, isInTwoBoxes: inTwoBoxes,
            isAroundASign: window.isAroundASign))
      }
    }
    return result
  }

  /// The window that begins at `start`, wherever it ends. Looks at no more than `length`
  /// digit-like characters and the blanks between them, so no blank is seen from more than
  /// `length` places and the time for a text grows with its length only.
  ///
  /// `inTwoBoxes` asks for a number printed as `ddmmyy|nnnnn`: one line-like character or middle
  /// sign before the last 5 digits is a separator like the hyphen, not a digit, and it must be
  /// there. Before a middle sign no date may end: `05/02/2027 • 12345`.
  private static func window(
    from start: Int, length: Int, inTwoBoxes: Bool, _ chars: [Character], _ values: [Int?]
  ) -> (end: Int, digits: [Int], trueDigits: Int, isAroundASign: Bool)? {
    var digits: [Int] = []
    var trueDigits = 0
    var separators = 0
    var everySeparator = 0
    var groups = Groups()
    var gap = Gap()
    var borderIsAhead = inTwoBoxes
    var isAroundASign = false
    var i = start
    while digits.count < length {
      guard i < chars.count else { return nil }
      let isBetweenBoxes = borderIsAhead && digits.count == length - 5
      let isSign = isBetweenBoxes && isMiddleSign(chars[i])
      let isBorder = isSign || isBetweenBoxes && OCRConfusables.isLine(chars[i])
      guard !isSign || !endsADate(at: i, in: chars) else { return nil }
      if !isBorder, let value = values[i] {
        separators += gap.count()
        guard !isBetweenBoxes, separators <= maxSeparators else { return nil }
        everySeparator += gap.count(everyBlank: true)
        groups.addDigit(behindAGap: gap.count() > 0)
        digits.append(value)
        if isTrueDigit(chars[i]) { trueDigits += 1 }
        gap = Gap()
      } else if let kind = isBorder ? .other : separatorKind(chars[i]) {
        guard gap.add(chars[i], isSign: kind != .whitespace),
          separators + gap.leastCount <= maxSeparators
        else { return nil }
        if isBorder {
          borderIsAhead = false
          isAroundASign = isSign
        }
      } else {
        return nil
      }
      i += 1
    }
    guard everySeparator <= maxSeparators || groups.mayHaveBlanksBesideSigns(digits) else {
      return nil
    }
    return trueDigits >= length - 3 ? (i, digits, trueDigits, isAroundASign) : nil
  }
}
