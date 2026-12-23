/// Finds text to remove before a letter leaves the device. Rules are pure:
/// no I/O, no logging, no state. Ranges refer to the `text` passed in.
public protocol RedactionRule: Sendable {
  func ranges(in text: String) -> [Range<String.Index>]
}

/// Norwegian national ID numbers: fødselsnummer, D-number and H-number
/// (docs/ai-pipeline.md 2.1–2.4).
///
/// - Checksum path: every 11-digit window from `CandidateScanner.windows` that
///   passes mod-11. The 2.2 limits apply per window (rulings R16, R18, P81),
///   so an ID next to a date, a year, spaced digits or a table rule is still
///   found, unless another true digit is glued to it.
/// - Label rule: every 10–12 digit-like run, and every number printed in two
///   boxes (P84), with an ID label in its window, whatever its checksum.
/// - The forms that are not one run of digits (`PrintedForms`, P98 to P100).
///
/// The scanner finds candidates; this type decides which to remove. The
/// matched digits never leave it.
public struct NorwegianIDRule: RedactionRule {
  public init() {}

  public func ranges(in text: String) -> [Range<String.Index>] {
    var found = Set<Range<String.Index>>()
    let windows = CandidateScanner.windows(in: text, length: 11)
    for window in windows where NorwegianIDChecksum.isValid(window.digits) {
      found.insert(window.range)
    }
    found.formUnion(PrintedForms.ranges(in: text))
    // Runs that end at a dash as well: with a dash and more digits behind it, a number is part
    // of a longer run.
    let runs =
      CandidateScanner.candidates(in: text, digitCounts: 10...12)
      + CandidateScanner.candidates(in: text, digitCounts: 10...12, acrossDashes: false)
      + windows.filter(\.isInTwoBoxes)
    let labelled = Set(runs.map(\.range)).subtracting(found)
    if !labelled.isEmpty {
      let chars = Array(text)
      let indices = Array(text.indices) + [text.endIndex]
      for range in labelled
      where IDLabel.isInWindow(before: offset(of: range.lowerBound, in: indices), in: chars) {
        found.insert(range)
      }
    }
    return found.sorted { ($0.lowerBound, $0.upperBound) < ($1.lowerBound, $1.upperBound) }
  }

  /// Character offset of `index`, found by binary search in the text's indices.
  private func offset(of index: String.Index, in indices: [String.Index]) -> Int {
    var low = 0
    var high = indices.count - 1
    while low < high {
      let mid = (low + high) / 2
      if indices[mid] < index { low = mid + 1 } else { high = mid }
    }
    return low
  }
}

/// The ID labels of pipeline 2.4 and the label window.
enum IDLabel {
  /// Verbatim from docs/ai-pipeline.md 2.4. Matched case-insensitively; `ø`
  /// also matches `o`, `0` or `ö`; a space matches any whitespace. A trailing
  /// `:`, `.` or whitespace is optional, so no trailing boundary is required.
  static let labels =
    lastFiveLabels + [
      "fødselsnummer", "fodselsnummer", "fødselsnr", "fødselsnr.", "f.nr.", "f.nr", "fnr",
      "fnr.", "f-nr", "d-nummer", "dnummer", "d-nr", "d.nr", "dnr",
      "fødselsnummer/d-nummer", "fødselsnr/d-nr", "id-nummer", "idnummer",
      "fødselsdato og personnummer", "fødselsnummeret",
    ]

  /// The labels that name the last five digits as well as the whole number (P99).
  private static let lastFiveLabels = [
    "personnummer", "pers.nr", "personnr", "p.nr", "pnr", "personnummeret",
  ]

  /// Characters before the run that the window spans.
  static let windowLength = 40

  private static let patterns: [[Character]] = labels.map(Array.init)
  private static let lastFivePatterns: [[Character]] = lastFiveLabels.map(Array.init)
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

  /// True when a label that names the last five digits ends right before `end`.
  static func namesLastFiveDigits(endingAt end: Int, in chars: [Character]) -> Bool {
    lastFivePatterns.contains { pattern in
      let start = end - pattern.count
      return start >= 0 && isBoundary(before: start, in: chars)
        && matches(pattern, at: start, in: chars)
    }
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
