import CoreGraphics
import DocumentText
import Foundation
import TestMaterial

@testable import Redaction

/// Shared helpers for the recall, negative-control and invariant suites.
/// Privacy: results here may hold generated valid numbers. Callers assert on
/// booleans and counts only, never on strings inside `#expect`.
enum Redact {
  static let engine = RedactionEngine(rules: [NorwegianIDRule()])

  static func page(_ number: Int, _ lines: [String]) -> RecognizedPage {
    RecognizedPage(
      number: number,
      lines: lines.map { TextLine(string: $0, boundingBox: .zero, confidence: 1) })
  }

  /// Redacts `text` as the only line of a one-page document.
  static func text(_ text: String) throws -> (text: RedactedText, report: RedactionReport) {
    engine.redact(try RecognizedDocument(pages: [page(1, [text])]))
  }

  /// True when the output has no valid number, except one with a true digit glued to it, and
  /// none of the printed forms of a number that 2.2 and 2.4 remove. Uses `SlowSearch` and the
  /// checksum, never `NorwegianIDRule` or `CandidateScanner`, so a number that one of them
  /// misses is seen here.
  static func noValidRun(in text: String) -> Bool {
    SlowSearch.validNumbers(in: text).isEmpty && SlowSearch.printedForms(in: text).isEmpty
  }

  /// True when the report is consistent and every span is exactly the token.
  static func spansAreTokens(_ result: (text: RedactedText, report: RedactionReport)) -> Bool {
    result.report.count == result.report.spans.count
      && result.report.spans.allSatisfy { result.text.value[$0] == RedactedText.token }
  }
}

/// Pipeline 2.2 written from its text, without `CandidateScanner`: every place is tried.
/// Holds generated numbers: assert on booleans and counts only.
enum SlowSearch {
  /// The look-alike characters of pipeline 2.2 and the digits they are read as.
  static let lookAlikes: [(seen: Character, digit: Int)] = [
    ("O", 0), ("o", 0), ("Q", 0), ("D", 0), ("I", 1), ("l", 1), ("|", 1), ("!", 1), ("í", 1),
    ("ì", 1), ("S", 5), ("s", 5), ("B", 8), ("Z", 2), ("z", 2), ("G", 6),
  ]

  /// What a line between two boxes is read as (P84).
  static let lines: [Character] = ["|", "I", "l", "!"]
  /// Read like the hyphen (P84).
  static let dashes: [Character] = ["\u{2010}", "\u{2011}", "\u{2012}", "\u{2014}", "\u{2212}"]
  /// Separators between the first 6 and the last 5 digits only (P161): the middle dot, the bullet
  /// and the rare dashes.
  static let middleSigns: [Character] = [
    "\u{B7}", "\u{2022}", "\u{2015}", "\u{FE58}", "\u{FE63}", "\u{FF0D}",
  ]
  /// Every sign that may stand after the sixth of eleven digits in boxes (P161).
  static let boxSigns: [Character] = [".", "-", "\u{2013}"] + dashes + middleSigns

  struct Window {
    /// Character offsets.
    let range: Range<Int>
    let digits: [Int]
    /// A true digit stands directly before or after it.
    let isGlued: Bool
    /// Whole groups but for look-alikes at their outer ends (R18, R21), with no line or dash as a
    /// separator (P81, P84).
    let isWholeGroups: Bool
  }

  /// The valid numbers that must be removed: all but the glued ones.
  static func validNumbers(in text: String) -> [Window] {
    windows(in: text).filter { !$0.isGlued && NorwegianIDChecksum.isValid($0.digits) }
  }

  /// All runs of 11 digit-like characters within the limits of 2.2, glued ones included.
  static func windows(in text: String) -> [Window] {
    let chars = Array(text)
    let dashes = separatingDashes(chars)
    let dates = validDates(chars)
    return chars.indices.flatMap { start in
      [false, true].compactMap { window(from: start, inTwoBoxes: $0, in: chars, dashes) }
    }.filter { window in !dates.contains { $0.overlaps(window.range) } }
  }

  static let digitOf = Dictionary(
    uniqueKeysWithValues: lookAlikes.map { ($0.seen, $0.digit) })
  private static let marks: Set<Character> = [".", "-", "\u{2013}", "/", ":"]

  /// `inTwoBoxes`: with a line or a middle sign as a separator between the first 6 and the last 5.
  private static func window(
    from start: Int, inTwoBoxes: Bool, in chars: [Character], _ dashes: Set<Int>
  ) -> Window? {
    guard value(start, chars) != nil else { return nil }
    var digits: [Int] = []
    var positions: [Int] = []
    var separators: [(at: Int, isSpace: Bool)] = []
    var line: Int?
    for i in start..<chars.count {
      if inTwoBoxes, line == nil, digits.count == 6, (lines + middleSigns).contains(chars[i]) {
        line = i
        separators.append((i, false))
      } else if let value = value(i, chars) {
        digits.append(value)
        positions.append(i)
        if digits.count == 11 { break }
      } else if isSeparator(chars[i]) || dashes.contains(i) {
        separators.append((i, chars[i].isWhitespace))
      } else {
        return nil
      }
    }
    let hasTwoMarksInARow = zip(separators, separators.dropFirst()).contains {
      $0.at + 1 == $1.at && !$0.isSpace && !$1.isSpace
    }
    guard digits.count == 11,
      separators.count <= 6
        || !hasALoneDigit(positions) && !holdsADate(positions, chars)
          && count(separators, chars) <= 6,
      !hasTwoMarksInARow,
      (line != nil) == inTwoBoxes,
      positions.filter({ isTrueDigit(chars[$0]) }).count >= 8, let last = positions.last,
      line.map({ middleSigns.contains(chars[$0]) && isBehindADate($0, chars) }) != true
    else { return nil }
    let before = chars.indices.prefix(start).reversed().prefix { value($0, chars) != nil }
    let after = chars.indices.dropFirst(last + 1).prefix { value($0, chars) != nil }
    let neighbours = [before.first, after.first].compactMap { $0 }
    return Window(
      range: start..<last + 1, digits: digits,
      isGlued: neighbours.contains { isTrueDigit(chars[$0]) },
      isWholeGroups: line == nil && !separators.contains { dashes.contains($0.at) }
        && (Array(before) + after).allSatisfy { !isTrueDigit(chars[$0]) })
  }

  /// One of the digits touches no other.
  private static func hasALoneDigit(_ positions: [Int]) -> Bool {
    positions.contains { !positions.contains($0 - 1) && !positions.contains($0 + 1) }
  }

  /// `dd`, `mm` and `yyyy`, each a group of its own, are the first or the last digits.
  private static func holdsADate(_ positions: [Int], _ chars: [Character]) -> Bool {
    let groups = positions.map { i in
      (positions.contains(i - 1) ? "" : " ") + String(value(i, chars) ?? 0)
    }.joined()
    let date = " (0[1-9]|[12][0-9]|3[01]) (0[1-9]|1[0-2]) (19|20)[0-9][0-9]"
    return groups.range(of: "^\(date)( |$)|\(date)$", options: .regularExpression) != nil
  }

  /// Blanks in a gap with a sign or a line are part of that sign (P201). Line breaks count.
  private static func count(_ separators: [(at: Int, isSpace: Bool)], _ chars: [Character]) -> Int {
    var gaps: [[(at: Int, isSpace: Bool)]] = []
    for separator in separators {
      if gaps.last?.last?.at == separator.at - 1 {
        gaps[gaps.count - 1].append(separator)
      } else {
        gaps.append([separator])
      }
    }
    return gaps.map { gap in
      let blanks = gap.count(where: { $0.isSpace && !chars[$0.at].isNewline })
      return gap.contains { !$0.isSpace } ? gap.count - blanks : gap.count
    }.reduce(0, +)
  }

  /// The dash that ends a page marker separates nothing: no number crosses a marker.
  private static func separatingDashes(_ chars: [Character]) -> Set<Int> {
    Set(
      chars.indices.filter { i in
        guard dashes.contains(chars[i]) else { return false }
        let before = String(chars[..<i].suffix(20))
        return chars[i] != "\u{2014}"
          || before.range(of: "\u{2014} Page [0-9]+ $", options: .regularExpression) == nil
      })
  }

  static func value(_ i: Int, _ chars: [Character]) -> Int? {
    if isTrueDigit(chars[i]) { return chars[i].wholeNumberValue }
    guard let digit = digitOf[chars[i]] else { return nil }
    // A look-alike is a digit only in a word that holds a true digit (R15).
    let word =
      chars[..<i].reversed().prefix { !isSeparator($0) } + chars[i...].prefix { !isSeparator($0) }
    guard word.contains(where: isTrueDigit) else { return nil }
    if chars[i] == "D" {
      let isBetweenDigits = [i - 1, i + 1].allSatisfy {
        chars.indices.contains($0) && chars[$0] != "D"
          && (isTrueDigit(chars[$0]) || digitOf[chars[$0]] != nil)
      }
      guard isBetweenDigits else { return nil }
    }
    return digit
  }

  private static func isSeparator(_ c: Character) -> Bool {
    c.isWhitespace || marks.contains(c)
  }

  static func isTrueDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }
}

/// Mode V (evals/README.md 6.1): generated valid numbers substituted into a
/// committed template position by position. Separators and confusable letters
/// stay; the generated number is drawn so that each confusable's digit matches.
enum ModeV {
  struct Substitution {
    let text: String
    /// Every generated number in full (11 digits), for the repository check.
    let numbers: [[Int]]
    /// Digit-like characters per number region found in the template.
    let regionLengths: [Int]
  }

  /// Nil when a number satisfying the template's confusables could not be drawn.
  static func substitute(
    _ template: String, kinds: [GeneratedIDNumbers.Kind],
    using rng: inout some RandomNumberGenerator
  ) -> Substitution? {
    var chars = Array(template)
    let offsets = offsetTable(template)
    var numbers: [[Int]] = []
    var lengths: [Int] = []
    let regions = CandidateScanner.candidates(in: template, digitCounts: 10...12)
    for (n, region) in regions.enumerated() {
      let positions = (offsets[region.range.lowerBound]!..<offsets[region.range.upperBound]!)
        .filter { !CandidateScanner.isSeparator(chars[$0]) }
      lengths.append(positions.count)
      guard positions.count == region.digits.count, positions.count <= 11 else { return nil }
      var required: [Int: Int] = [:]
      for (k, p) in positions.enumerated() where !isASCIIDigit(chars[p]) {
        required[k] = region.digits[k]
      }
      guard
        let number = GeneratedIDNumbers.make(
          kinds[n % kinds.count], matching: required, using: &rng)
      else { return nil }
      numbers.append(number)
      for (k, p) in positions.enumerated() where isASCIIDigit(chars[p]) {
        chars[p] = Character(String(number[k]))
      }
    }
    return Substitution(text: String(chars), numbers: numbers, regionLengths: lengths)
  }

  static func digitString(_ number: [Int]) -> String {
    number.map(String.init).joined()
  }

  private static func isASCIIDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }

  private static func offsetTable(_ text: String) -> [String.Index: Int] {
    var table: [String.Index: Int] = [:]
    var offset = 0
    for index in text.indices {
      table[index] = offset
      offset += 1
    }
    table[text.endIndex] = offset
    return table
  }
}

/// Every 11-digit window of the digit runs in the committed tree, where one
/// space, NBSP, tab, `.` or `-` between digits is skipped, so both
/// `DDMMYYNNNNN` and `DDMMYY NNNNN` forms are found.
enum RepositoryDigits {
  static let excluded: Set<String> = [".git", "DerivedData", ".build", "build", ".superpowers"]

  /// Repository root, four levels above this file
  /// (`DocumentCore/Tests/RedactionTests/RedactionTestSupport.swift`).
  static let root: URL = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

  static let index: (windows: Set<String>, textFiles: Int) = build()

  private static func build() -> (windows: Set<String>, textFiles: Int) {
    var windows = Set<String>()
    var files = 0
    let manager = FileManager.default
    guard
      let walker = manager.enumerator(
        at: root, includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey])
    else { return (windows, 0) }
    for case let url as URL in walker {
      let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey])
      if values?.isDirectory == true {
        if excluded.contains(url.lastPathComponent) { walker.skipDescendants() }
        continue
      }
      guard values?.isRegularFile == true, let data = try? Data(contentsOf: url),
        !data.contains(0), let text = String(data: data, encoding: .utf8)
      else { continue }
      files += 1
      collect(text, into: &windows)
    }
    return (windows, files)
  }

  private static func collect(_ text: String, into windows: inout Set<String>) {
    var digits: [UInt8] = []
    var pendingSeparator = false
    func flush() {
      if digits.count >= 11 {
        for start in 0...(digits.count - 11) {
          windows.insert(String(decoding: digits[start..<start + 11], as: UTF8.self))
        }
      }
      digits.removeAll(keepingCapacity: true)
      pendingSeparator = false
    }
    for scalar in text.unicodeScalars {
      switch scalar {
      case "0"..."9":
        digits.append(UInt8(scalar.value))
        pendingSeparator = false
      case " ", "\u{00A0}", "\t", ".", "-":
        if digits.isEmpty || pendingSeparator { flush() } else { pendingSeparator = true }
      default:
        flush()
      }
    }
    flush()
  }

  /// True when any of `numbers` appears in the committed tree.
  static func containsAny(_ numbers: [[Int]]) -> Bool {
    numbers.contains { index.windows.contains(ModeV.digitString($0)) }
  }
}
