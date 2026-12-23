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
    "(?<![0-9])(?:0[1-9]|[12][0-9]|3[01])\\.(?:0[1-9]|1[0-2])\\.(?:19|20)[0-9]{2}(?![0-9])"

  /// Character offsets of every valid date.
  static func validDates(_ chars: [Character]) -> [Range<Int>] {
    String(chars).offsets(of: validDate)
  }

  // MARK: 2.4, the last five digits alone

  private static func lastFiveAlone(_ chars: [Character]) -> [Range<Int>] {
    let fives = rows(of: 5, chars).filter { five in
      five.filter { isTrue($0, chars) }.count >= 4 && !isTrue(five.lowerBound - 1, chars)
        && !isTrue(five.upperBound, chars)
    }
    let labels = labels(lastFiveLabels, in: chars)
    let dates = validDates(chars)

    /// `five` stands directly after what ends at `end`.
    func isDirectlyAfter(_ end: Int, _ five: Range<Int>) -> Bool {
      guard end <= five.lowerBound else { return false }
      let gap = chars[end..<five.lowerBound]
      return gap.filter(\.isNewline).count <= 1
        && String(gap).matches("\\A\(separator)*\(lineCharacter)?\(separator)*\\z")
    }
    let labelled = fives.filter { five in labels.contains { isDirectlyAfter($0.upperBound, five) } }
    let dated = fives.filter { five in
      dates.contains {
        isDirectlyAfter($0.upperBound, five) && hasLabel(before: $0.lowerBound, chars)
      }
    }

    // Above their heading.
    let breaks = chars.indices.filter { chars[$0].isNewline }
    let lines = zip([-1] + breaks, breaks + [chars.count]).map { $0 + 1..<$1 }
    let edge = "\(space)*\(lineCharacter)?\(space)*"
    let above = fives.filter { five in
      let own = lines.firstIndex {
        $0.lowerBound <= five.lowerBound && five.upperBound <= $0.upperBound
      }!
      let before = String(chars[lines[own].lowerBound..<five.lowerBound])
      let after = String(chars[five.upperBound..<lines[own].upperBound])
      let gap = "\(separator)*\(lineCharacter)?\(separator)*"
      guard before.matches("\\A\(edge)(?:\(validDate)\(gap))?\\z"), after.matches("\\A\(edge)\\z")
      else { return false }
      let words = lines.dropFirst(own + 1).prefix(2).prefix { line in
        !line.contains { isTrue($0, chars) }
      }
      return words.contains { line in
        let readings = labels.filter {
          line.lowerBound <= $0.lowerBound && $0.upperBound <= line.upperBound
        }
        // Readings that begin at one place are one label.
        return Dictionary(grouping: readings, by: \.lowerBound).values.contains { label in
          !label.contains { reading in
            fives.contains { isDirectlyAfter(reading.upperBound, $0) }
          }
        }
      }
    }
    return labelled + dated + above
  }

  // MARK: 2.4, labels

  private static let lastFiveLabels = [
    "personnummer", "personnummeret", "personnr", "pers.nr", "p.nr", "pnr",
  ]

  /// An ID label ends in the 40 characters before `start`, on the same or the previous line.
  static func hasLabel(before start: Int, _ chars: [Character]) -> Bool {
    let breaks = chars[..<start].indices.filter { chars[$0].isNewline }
    let from = breaks.count < 2 ? 0 : breaks[breaks.count - 2] + 1
    return labels(pipelineLabels, in: chars).contains {
      $0.lowerBound >= from && $0.upperBound <= start && $0.upperBound > start - 40
    }
  }

  /// Every place where one of `labels` stands as a word, exact or misread. The same place can be
  /// read in more ways than one.
  static func labels(_ labels: [String], in chars: [Character]) -> [Range<Int>] {
    let starts = chars.indices.filter {
      $0 == 0 || chars[$0 - 1].isWhitespace || "(/.,;!?".contains(chars[$0 - 1])
    }
    return labels.flatMap { label in
      let isLong = label.count >= 12 && label.allSatisfy(\.isLetter)
      let spelling = "\\A(?i:\(isLong ? misread(label) : pattern(label)))\\z"
      return starts.flatMap { start in
        (isLong ? [-1, 0, 1] : [0]).map { start..<start + label.count + $0 }
          .filter { $0.upperBound <= chars.count && String(chars[$0]).matches(spelling) }
      }
    }
  }

  private static func pattern(_ label: some StringProtocol) -> String {
    NSRegularExpression.escapedPattern(for: String(label))
      .replacingOccurrences(of: "ø", with: "[øo0ö]").replacingOccurrences(of: " ", with: "\\s")
  }

  /// One character wrong, missing or extra, at every place in turn. It begins and ends with a
  /// letter.
  private static func misread(_ label: String) -> String {
    let forms = (0...label.count).flatMap { i -> [String] in
      let (before, after) = (pattern(label.prefix(i)), label.dropFirst(i))
      let next = pattern(after.dropFirst())
      return [before + "." + next, before + next, before + "." + pattern(after)]
    }
    return "(?=\\p{L})(?:\(forms.joined(separator: "|")))(?<=\\p{L})"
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
