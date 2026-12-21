/// A run of digit-like characters that could be a Norwegian national ID number.
/// Holds letter content: not Codable, description is counts only.
struct Candidate: Equatable, CustomStringConvertible, CustomDebugStringConvertible {
  let range: Range<String.Index>
  let digits: [Int]
  /// Characters `0`-`9` only; confusable letters are not counted.
  let trueDigitCount: Int

  var description: String { "Candidate(digits: \(digits.count), true: \(trueDigitCount))" }
  var debugDescription: String { description }
}

/// OCR-tolerant scan for ID-number candidates (docs/ai-pipeline.md 2.2).
/// Finds candidates only; it never validates them.
enum CandidateScanner {
  private static let maxSeparators = 6

  static func candidates(in text: String, digitCounts: ClosedRange<Int>) -> [Candidate] {
    let chars = Array(text)
    let indices = Array(text.indices) + [text.endIndex]
    let n = chars.count
    let inDigitToken = digitTokens(chars)
    var result: [Candidate] = []
    var i = 0
    while i < n {
      guard digitValue(chars, inDigitToken, i) != nil else {
        i += 1
        continue
      }
      var end = i
      var digits = [digitValue(chars, inDigitToken, i)!]
      var trueDigits = isTrueDigit(chars[i]) ? 1 : 0
      var separators = 0
      var j = i + 1
      while true {
        var k = j
        var gap = 0
        var previousNonWhitespace = false
        var valid = true
        while k < n, let kind = separatorKind(chars[k]) {
          if kind == .other && previousNonWhitespace {
            valid = false
            break
          }
          previousNonWhitespace = kind == .other
          gap += 1
          k += 1
        }
        guard valid, separators + gap <= maxSeparators, k < n,
          let value = digitValue(chars, inDigitToken, k)
        else { break }
        separators += gap
        digits.append(value)
        if isTrueDigit(chars[k]) { trueDigits += 1 }
        end = k
        j = k + 1
      }
      if digitCounts.contains(digits.count), trueDigits >= digits.count - 3 {
        result.append(
          Candidate(
            range: indices[i]..<indices[end + 1], digits: digits, trueDigitCount: trueDigits))
      }
      i = end + 1
    }
    return result
  }

  private static func isTrueDigit(_ c: Character) -> Bool {
    c.isASCII && c.isNumber
  }

  /// Digit value of a character, ignoring the context-dependent `D`.
  private static func baseValue(_ c: Character) -> Int? {
    if c.isASCII, let d = c.wholeNumberValue { return d }
    switch c {
    case "O", "o", "Q": return 0
    case "I", "l", "|", "!", "í", "ì": return 1
    case "S", "s": return 5
    case "B": return 8
    case "Z", "z": return 2
    case "G": return 6
    default: return nil
    }
  }

  /// For each position: true when its token (maximal run of non-separators) holds a true digit.
  /// Confusable letters only map to digits inside such tokens (ruling R15).
  private static func digitTokens(_ chars: [Character]) -> [Bool] {
    var flags = [Bool](repeating: false, count: chars.count)
    var start = 0
    while start < chars.count {
      if separatorKind(chars[start]) != nil {
        start += 1
        continue
      }
      var end = start
      var hasDigit = false
      while end < chars.count, separatorKind(chars[end]) == nil {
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

  private enum SeparatorKind { case whitespace, other }

  private static func separatorKind(_ c: Character) -> SeparatorKind? {
    switch c {
    case " ", "\u{00A0}", "\u{202F}", "\t", "\n", "\r", "\r\n": return .whitespace
    case ".", "-", "\u{2013}", "/", ":": return .other
    default: return nil
    }
  }
}

// MARK: Window mode (ruling R18)

extension CandidateScanner {
  /// One maximal sequence of consecutive digit-like characters.
  private struct Group {
    let start: Int
    let end: Int
    let values: [Int]
    let trueDigits: [Bool]
    /// Leading and trailing confusable letters (`|`, `!`, `l`, `I`, `O`, …: any
    /// digit-like character that is not `0`–`9`), which a window may leave out:
    /// a glued table border is often read as one (rulings R16, R21).
    let leadingTrimmable: Int
    let trailingTrimmable: Int
  }

  /// The separators between two groups of a stretch.
  private struct Gap {
    let count: Int
    /// False when the gap holds two non-whitespace separators in a row.
    let isPassable: Bool
  }

  /// Every window of `length` digit-like characters made of contiguous whole
  /// groups of a stretch: groups joined only by separators. A window may drop
  /// any number of the leading confusable letters of its first group and of
  /// the trailing ones of its last group. The
  /// 2.2 limits hold per window: at most 6 separators, never two
  /// non-whitespace separators in a row, at least `length − 3` true digits.
  /// A page marker contains no separator-only gap, so it always ends a stretch.
  /// Windows may overlap; nothing is validated here.
  static func windows(in text: String, length: Int) -> [Candidate] {
    let chars = Array(text)
    let indices = Array(text.indices) + [text.endIndex]
    var result: [Candidate] = []
    for stretch in stretches(chars) {
      let groups = stretch.groups
      for first in groups.indices {
        var separators = 0
        for last in first..<groups.count {
          if last > first {
            let gap = stretch.gaps[last - 1]
            separators += gap.count
            guard gap.isPassable, separators <= maxSeparators else { break }
          }
          let inner = groups[first...last].reduce(0) { $0 + $1.values.count }
          if inner - groups[last].values.count - groups[first].leadingTrimmable > length { break }
          for lead in 0...groups[first].leadingTrimmable {
            for trail in 0...groups[last].trailingTrimmable {
              guard inner - lead - trail == length else { continue }
              if let window = candidate(
                groups[first...last], dropping: lead, trail, chars: chars, indices: indices,
                length: length)
              {
                result.append(window)
              }
            }
          }
        }
      }
    }
    return result
  }

  private static func candidate(
    _ groups: ArraySlice<Group>, dropping lead: Int, _ trail: Int, chars: [Character],
    indices: [String.Index], length: Int
  ) -> Candidate? {
    guard let first = groups.first, let last = groups.last,
      first.start + lead < last.end - trail
    else { return nil }
    var values: [Int] = []
    var trueCount = 0
    for (n, group) in zip(groups.indices, groups) {
      let from = n == groups.startIndex ? lead : 0
      let to = group.values.count - (n == groups.endIndex - 1 ? trail : 0)
      guard from < to else { return nil }
      values += group.values[from..<to]
      trueCount += group.trueDigits[from..<to].filter { $0 }.count
    }
    guard values.count == length, trueCount >= length - 3 else { return nil }
    return Candidate(
      range: indices[first.start + lead]..<indices[last.end - trail], digits: values,
      trueDigitCount: trueCount)
  }

  private static func stretches(_ chars: [Character]) -> [(groups: [Group], gaps: [Gap])] {
    let inDigitToken = digitTokens(chars)
    var result: [(groups: [Group], gaps: [Gap])] = []
    var groups: [Group] = []
    var gaps: [Gap] = []
    var i = 0
    while i < chars.count {
      guard digitValue(chars, inDigitToken, i) != nil else {
        i += 1
        continue
      }
      var end = i
      var values: [Int] = []
      var trueDigits: [Bool] = []
      while end < chars.count, let value = digitValue(chars, inDigitToken, end) {
        values.append(value)
        trueDigits.append(isTrueDigit(chars[end]))
        end += 1
      }
      let leading = trueDigits.prefix { !$0 }.count
      let trailing = trueDigits.reversed().prefix { !$0 }.count
      groups.append(
        Group(
          start: i, end: end, values: values, trueDigits: trueDigits,
          leadingTrimmable: min(leading, values.count),
          trailingTrimmable: min(trailing, values.count)))
      // The gap to the next group: separators only, else the stretch ends here.
      var k = end
      var passable = true
      var previousNonWhitespace = false
      while k < chars.count, let kind = separatorKind(chars[k]) {
        if kind == .other && previousNonWhitespace { passable = false }
        previousNonWhitespace = kind == .other
        k += 1
      }
      if k > end, k < chars.count, digitValue(chars, inDigitToken, k) != nil {
        gaps.append(Gap(count: k - end, isPassable: passable))
      } else {
        result.append((groups, gaps))
        groups = []
        gaps = []
      }
      i = k
    }
    return result
  }
}
