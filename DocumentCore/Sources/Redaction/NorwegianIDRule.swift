/// Finds text to remove before a letter leaves the device. Rules are pure:
/// no I/O, no logging, no state. Ranges refer to the `text` passed in.
public protocol RedactionRule: Sendable {
  func ranges(in text: String) -> [Range<String.Index>]
}

/// Norwegian national ID numbers: fødselsnummer, D-number and H-number
/// (docs/ai-pipeline.md 2.1–2.4).
///
/// - Checksum path: every 11-digit-like window that passes mod-11. A window is
///   a whole maximal run, or, inside a longer run, a contiguous sequence of
///   whole separator-delimited groups, also with leading or trailing `|`/`!`
///   trimmed (ruling R16), so an ID next to a date, a year or a table rule is
///   still found.
/// - Label rule: every 10–12 digit-like run with an ID label in its window,
///   whatever its checksum.
///
/// The matched digits never leave this type.
public struct NorwegianIDRule: RedactionRule {
  public init() {}

  public func ranges(in text: String) -> [Range<String.Index>] {
    let chars = Array(text)
    let indices = Array(text.indices) + [text.endIndex]
    var found = Set<CharacterRange>()
    for run in CandidateScanner.candidates(in: text, digitCounts: 11...Int.max) {
      let span = offsets(of: run.range, in: indices)
      found.formUnion(Self.validWindows(in: run, span: span, chars: chars))
    }
    for run in CandidateScanner.candidates(in: text, digitCounts: 10...12) {
      let span = offsets(of: run.range, in: indices)
      if IDLabel.isInWindow(before: span.lowerBound, in: chars) {
        found.insert(CharacterRange(lower: span.lowerBound, upper: span.upperBound))
      }
    }
    return found.sorted { ($0.lower, $0.upper) < ($1.lower, $1.upper) }
      .map { indices[$0.lower]..<indices[$0.upper] }
  }

  // MARK: Checksum path

  private static let idLength = 11
  /// Pipeline 2.2: at least 8 of the 11 characters are true digits.
  private static let minimumTrueDigits = 8
  private static let trimmable: Set<Character> = ["|", "!"]

  /// One digit-like character of a run.
  private struct Position {
    let offset: Int
    let value: Int
    let isTrueDigit: Bool
    let group: Int
  }

  private static func validWindows(
    in run: Candidate, span: Range<Int>, chars: [Character]
  ) -> [CharacterRange] {
    var positions: [Position] = []
    var group = 0
    var previousWasSeparator = false
    for offset in span {
      let c = chars[offset]
      if CandidateScanner.isSeparator(c) {
        previousWasSeparator = true
        continue
      }
      if previousWasSeparator { group += 1 }
      previousWasSeparator = false
      guard positions.count < run.digits.count else { return [] }
      positions.append(
        Position(
          offset: offset, value: run.digits[positions.count], isTrueDigit: c.isASCII && c.isNumber,
          group: group))
    }
    guard positions.count == run.digits.count else { return [] }

    let leading = positions.prefix { trimmable.contains(chars[$0.offset]) }.count
    let trailing = positions.reversed().prefix { trimmable.contains(chars[$0.offset]) }.count
    var result: [CharacterRange] = []
    for (dropFirst, dropLast) in [(0, 0), (leading, 0), (0, trailing), (leading, trailing)] {
      guard dropFirst + dropLast < positions.count else { continue }
      let kept = Array(positions[dropFirst..<(positions.count - dropLast)])
      result += validWindows(in: kept)
    }
    return result
  }

  /// Windows of whole groups totalling 11 digit-like characters that pass mod-11.
  private static func validWindows(in positions: [Position]) -> [CharacterRange] {
    var groupStarts: [Int] = []
    for (i, p) in positions.enumerated() where i == 0 || positions[i - 1].group != p.group {
      groupStarts.append(i)
    }
    groupStarts.append(positions.count)
    var result: [CharacterRange] = []
    for first in 0..<(groupStarts.count - 1) {
      for last in first..<(groupStarts.count - 1) {
        let window = positions[groupStarts[first]..<groupStarts[last + 1]]
        if window.count > idLength { break }
        guard window.count == idLength,
          window.filter(\.isTrueDigit).count >= minimumTrueDigits,
          NorwegianIDChecksum.isValid(window.map(\.value)),
          let start = window.first, let end = window.last
        else { continue }
        result.append(CharacterRange(lower: start.offset, upper: end.offset + 1))
      }
    }
    return result
  }

  // MARK: Offsets

  /// A range of character offsets into the text.
  private struct CharacterRange: Hashable {
    let lower: Int
    let upper: Int
  }

  /// Character offsets of `range`, found by binary search in the text's indices.
  private func offsets(of range: Range<String.Index>, in indices: [String.Index]) -> Range<Int> {
    func offset(_ index: String.Index) -> Int {
      var low = 0
      var high = indices.count - 1
      while low < high {
        let mid = (low + high) / 2
        if indices[mid] < index { low = mid + 1 } else { high = mid }
      }
      return low
    }
    return offset(range.lowerBound)..<offset(range.upperBound)
  }
}

/// The ID labels of pipeline 2.4 and the label window.
enum IDLabel {
  /// Verbatim from docs/ai-pipeline.md 2.4. Matched case-insensitively; `ø`
  /// also matches `o`, `0` or `ö`; a space matches any whitespace. A trailing
  /// `:`, `.` or whitespace is optional, so no trailing boundary is required.
  static let labels = [
    "fødselsnummer", "fodselsnummer", "fødselsnr", "fødselsnr.", "f.nr.", "f.nr", "fnr",
    "fnr.", "f-nr", "personnummer", "pers.nr", "personnr", "p.nr", "pnr",
    "d-nummer", "dnummer", "d-nr", "d.nr", "dnr",
    "fødselsnummer/d-nummer", "fødselsnr/d-nr", "id-nummer", "idnummer",
    "fødselsdato og personnummer", "fødselsnummeret", "personnummeret",
  ]

  /// Characters before the run that the window spans.
  static let windowLength = 40

  private static let patterns: [[Character]] = labels.map(Array.init)
  private static let longest = patterns.map(\.count).max() ?? 0
  private static let oSlashSpellings: Set<String> = ["ø", "o", "0", "ö"]
  /// Besides whitespace and the start of the text, what may precede a label.
  private static let boundaryPunctuation: Set<Character> = ["(", "/", ".", ",", ";", "!", "?"]

  /// True when a label's last character is one of the 40 characters before
  /// `start`, and the whole label lies on the run's line or the previous line.
  static func isInWindow(before start: Int, in chars: [Character]) -> Bool {
    var lineBound = 0
    var newlines = 0
    var p = start - 1
    while p >= 0 {
      if chars[p].isNewline {
        newlines += 1
        if newlines == 2 {
          lineBound = p + 1
          break
        }
      }
      p -= 1
    }
    let windowStart = max(start - windowLength, lineBound)
    let earliest = max(lineBound, windowStart - (longest - 1))
    guard earliest < start else { return false }
    for labelStart in earliest..<start where isBoundary(before: labelStart, in: chars) {
      for pattern in patterns {
        let labelEnd = labelStart + pattern.count
        if labelEnd > windowStart, labelEnd <= start,
          matches(pattern, at: labelStart, in: chars)
        {
          return true
        }
      }
    }
    return false
  }

  private static func isBoundary(before offset: Int, in chars: [Character]) -> Bool {
    guard offset > 0 else { return true }
    let c = chars[offset - 1]
    return c.isWhitespace || boundaryPunctuation.contains(c)
  }

  private static func matches(_ pattern: [Character], at offset: Int, in chars: [Character])
    -> Bool
  {
    for (k, expected) in pattern.enumerated() {
      let seen = chars[offset + k]
      switch expected {
      case " ":
        guard seen.isWhitespace else { return false }
      case "ø":
        guard oSlashSpellings.contains(seen.lowercased()) else { return false }
      default:
        guard seen.lowercased() == String(expected) else { return false }
      }
    }
    return true
  }
}
