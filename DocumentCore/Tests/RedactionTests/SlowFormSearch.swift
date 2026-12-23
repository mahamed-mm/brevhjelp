import Foundation

@testable import Redaction

/// The printed forms of pipeline 2.2 and 2.4 that are more than one run of 11 digits, written
/// from the text of the document: a heading between the parts, a box for each digit, the last
/// five digits alone. Holds generated numbers: assert on booleans and counts only.
extension SlowSearch {
  /// Character offsets of everything these forms remove.
  static func printedForms(in text: String) -> Set<Range<Int>> {
    let chars = Array(text)
    return Set(
      partsAroundAHeading(chars) + rowsOfSingleDigits(text, chars) + lastFiveAlone(chars))
  }

  // The classes of characters of 2.2, for regular expressions.
  private static let space = "[ \\u00A0\\u202F\\t]"
  private static let spaceOrBreak = "[ \\u00A0\\u202F\\t\\r\\n]"
  private static let lineCharacter = "[|Il!]"
  private static let separator =
    "[ \\u00A0\\u202F\\t\\r\\n.\\-\\u2013/:\\u2010\\u2011\\u2012\\u2014\\u2212]"
  private static let lineBreak = "(?:\\r\\n|\\n|\\r(?!\\n))"

  // MARK: 2.2, a heading between the parts

  private static func partsAroundAHeading(_ chars: [Character]) -> [Range<Int>] {
    let edge = "\(space)*\(lineCharacter)?\(space)*"
    let between = "\\A\(edge)\(lineBreak)[^0-9\\r\\n]*\(lineBreak)\(edge)\\z"
    let sixes = rows(of: 6, chars).filter { !isTrue($0.lowerBound - 1, chars) }
    let fives = rows(of: 5, chars).filter { !isTrue($0.upperBound, chars) }
    var found: [Range<Int>] = []
    for six in sixes {
      for five in fives where five.lowerBound > six.upperBound {
        let positions = Array(six) + Array(five)
        guard String(chars[six.upperBound..<five.lowerBound]).matches(between),
          positions.filter({ isTrue($0, chars) }).count >= 8,
          NorwegianIDChecksum.isValid(positions.map { value($0, chars)! })
        else { continue }
        found += [six, five]
      }
    }
    return found
  }

  /// Every place where `count` digit-like characters stand in a row.
  private static func rows(of count: Int, _ chars: [Character]) -> [Range<Int>] {
    chars.indices.dropLast(count - 1).map { $0..<$0 + count }
      .filter { $0.allSatisfy { value($0, chars) != nil } }
  }

  private static func isTrue(_ i: Int, _ chars: [Character]) -> Bool {
    chars.indices.contains(i) && isTrueDigit(chars[i])
  }

  // MARK: 2.2, one box for each digit

  private static func rowsOfSingleDigits(_ text: String, _ chars: [Character]) -> [Range<Int>] {
    let between = "(?:\(spaceOrBreak)+|\(spaceOrBreak)*\(lineCharacter)\(spaceOrBreak)*)"
    let row = "(?<![0-9])[0-9](?![0-9])(?:\(between)[0-9](?![0-9])){8,}"
    return text.offsets(of: row).compactMap { whole in
      var left = whole.filter { isTrueDigit(chars[$0]) }
      if !hasLabel(before: whole.lowerBound, chars) {
        while true {
          if isDate(left.prefix(8), chars), !isNumber(left.prefix(11), chars) {
            left.removeFirst(8)
          } else if isDate(left.suffix(8), chars), !isNumber(left.suffix(11), chars) {
            left.removeLast(8)
          } else {
            break
          }
        }
      }
      return left.count >= 9 ? left.first!..<left.last! + 1 : nil
    }
  }

  private static func isDate(_ positions: ArraySlice<Int>, _ chars: [Character]) -> Bool {
    String(positions.map { chars[$0] })
      .matches("\\A(0[1-9]|[12][0-9]|3[01])(0[1-9]|1[0-2])(19|20)[0-9]{2}\\z")
  }

  private static func isNumber(_ positions: ArraySlice<Int>, _ chars: [Character]) -> Bool {
    NorwegianIDChecksum.isValid(positions.map { chars[$0].wholeNumberValue! })
  }

  // MARK: 2.2, a valid date

  private static let validDate =
    "(?<![0-9])(?:0[1-9]|[12][0-9]|3[01])\\.(?:0[1-9]|1[0-2])\\.(?:19|20)[0-9]{2}"

  static func isInsideAValidDate(_ i: Int, _ chars: [Character]) -> Bool {
    let from = max(0, i - 12)
    return String(chars[from..<min(chars.count, i + 12)]).offsets(of: validDate + "(?![0-9])")
      .contains { $0.contains(i - from) }
  }

  // MARK: 2.4, the last five digits alone

  private static func lastFiveAlone(_ chars: [Character]) -> [Range<Int>] {
    let between = "(\(separator)*\(lineCharacter)?\(separator)*)\\z"
    let label = "(?:\\A|[\\s(/.,;!?])(?i:personnummer|personnummeret|personnr|pers\\.nr|p\\.nr|pnr)"
    return rows(of: 5, chars).filter { five in
      guard five.filter({ isTrue($0, chars) }).count >= 4, !isTrue(five.lowerBound - 1, chars),
        !isTrue(five.upperBound, chars)
      else { return false }
      let before = String(chars[..<five.lowerBound])
      func hasOneBreakAtMost(_ range: Range<Int>) -> Bool {
        let end = String(chars[range])
        let gap = end.offsets(of: between).first.map { Array(end)[$0] } ?? []
        return gap.filter(\.isNewline).count <= 1
      }
      if let end = before.offsets(of: label + between).first { return hasOneBreakAtMost(end) }
      if let end = before.offsets(of: validDate + between).first {
        return hasOneBreakAtMost(end) && hasLabel(before: end.lowerBound, chars)
      }
      return false
    }
  }

  // MARK: 2.4, the label window

  /// An ID label ends in the 40 characters before `start`, on the same or the previous line.
  static func hasLabel(before start: Int, _ chars: [Character]) -> Bool {
    let breaks = chars[..<start].indices.filter { chars[$0].isNewline }
    let from = breaks.count < 2 ? 0 : breaks[breaks.count - 2] + 1
    let text = String(chars[from..<start])
    return pipelineLabels.contains { label in
      let spelling = NSRegularExpression.escapedPattern(for: label)
        .replacingOccurrences(of: "ø", with: "[øo0ö]").replacingOccurrences(of: " ", with: "\\s")
      return text.offsets(of: "(?:\\A|(?<=[\\s(/.,;!?]))(?i:\(spelling))")
        .contains { $0.upperBound > start - from - 40 }
    }
  }
}

extension String {
  fileprivate func matches(_ pattern: String) -> Bool { !offsets(of: pattern).isEmpty }

  /// Character offsets of all matches.
  fileprivate func offsets(of pattern: String) -> [Range<Int>] {
    SlowPatterns.expression(pattern).matches(
      in: self, range: NSRange(startIndex..., in: self)
    ).compactMap {
      Range($0.range, in: self).map {
        distance(
          from: startIndex, to: $0.lowerBound)..<distance(from: startIndex, to: $0.upperBound)
      }
    }
  }
}

/// Compiling a pattern takes longer than using it.
private enum SlowPatterns {
  nonisolated(unsafe) private static let cache = NSCache<NSString, NSRegularExpression>()

  static func expression(_ pattern: String) -> NSRegularExpression {
    if let known = cache.object(forKey: pattern as NSString) { return known }
    let new = try! NSRegularExpression(pattern: pattern)
    cache.setObject(new, forKey: pattern as NSString)
    return new
  }
}
