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
