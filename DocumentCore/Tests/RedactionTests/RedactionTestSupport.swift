import CoreGraphics
import DocumentText
import Foundation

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

  /// True when the output has no 11-digit-like window that passes mod-11.
  /// Uses the scanner's window search (whole groups, per-window limits, edge
  /// trimming: rulings R16, R18, R21) and the checksum directly, never
  /// `NorwegianIDRule`, so a regression in the rule's decision is caught here.
  static func noValidRun(in text: String) -> Bool {
    !CandidateScanner.windows(in: text, length: 11)
      .contains { NorwegianIDChecksum.isValid($0.digits) }
  }

  /// True when the report is consistent and every span is exactly the token.
  static func spansAreTokens(_ result: (text: RedactedText, report: RedactionReport)) -> Bool {
    result.report.count == result.report.spans.count
      && result.report.spans.allSatisfy { result.text.value[$0] == RedactedText.token }
  }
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
  static let excluded: Set<String> = [".git", "DerivedData", ".build", ".superpowers", "legacy"]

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
