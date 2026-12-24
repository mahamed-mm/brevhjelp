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
///   boxes (P84), with an ID label in its window, whatever its checksum. Around a
///   bullet or a middle dot only a label directly before the number counts (P163).
/// - The forms that are not one run of digits (`PrintedForms`, P98 to P104, P113, P116, P119, P125,
///   P161, P163, P170).
///
/// None of them removes any part of a valid `dd.mm.yyyy` (P103, P114).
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
    let printed = PrintedForms.ranges(in: text)
    found.formUnion(printed)
    // Runs that end at a dash as well: with a dash and more digits behind it, a number is part
    // of a longer run.
    let runs =
      CandidateScanner.candidates(in: text, digitCounts: 10...12)
      + CandidateScanner.candidates(in: text, digitCounts: 10...12, acrossDashes: false)
      + windows.filter { $0.isInTwoBoxes && !$0.isAroundASign }
    let aroundASign = Set(windows.filter(\.isAroundASign).map(\.range)).subtracting(found)
    let labelled = Set(runs.map(\.range)).subtracting(found)
    if !labelled.isEmpty || !aroundASign.isEmpty {
      let chars = Array(text)
      let indices = Array(text.indices) + [text.endIndex]
      let printed = printed.map { offsets(of: $0, in: indices) }
      let births = CandidateScanner.datesInEightDigits(in: chars)
      let ofTwelve = Set(runs.filter { $0.digits.count == 12 }.map(\.range))
      for range in labelled {
        let run = offsets(of: range, in: indices)
        guard IDLabel.isInWindow(before: run.lowerBound, in: chars),
          !(ofTwelve.contains(range)
            && births.contains { isRest(of: run, behind: $0, in: printed) })
        else { continue }
        found.insert(range)
      }
      let behindALabel = Set(
        PrintedForms.directlyBehindALabel(
          aroundASign.map { offsets(of: $0, in: indices).lowerBound }, chars))
      found.formUnion(
        aroundASign.filter { behindALabel.contains(offsets(of: $0, in: indices).lowerBound) })
    }
    return found.sorted { ($0.lowerBound, $0.upperBound) < ($1.lowerBound, $1.upperBound) }
  }

  /// True when `run` is the date of birth `birth` and the first of the five digits behind it, which
  /// `printed` removes: six separators in a row of boxes end a run too early. The date stays (P119),
  /// but only in a run of 12 digits: one of 11 can be a whole number (P125).
  /// Before it the run can hold the edge of a box, never a digit: a label stands there.
  private func isRest(
    of run: Range<Int>, behind birth: Range<Int>, in printed: [Range<Int>]
  ) -> Bool {
    run.contains(birth.lowerBound)
      && printed.contains { five in
        birth.upperBound <= five.lowerBound && five.contains(run.upperBound - 1)
      }
  }

  private func offsets(of range: Range<String.Index>, in indices: [String.Index]) -> Range<Int> {
    offset(of: range.lowerBound, in: indices)..<offset(of: range.upperBound, in: indices)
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
  /// The labels of docs/ai-pipeline.md 2.4 and ruling P201. Matched case-insensitively; `ø`
  /// also matches `o`, `0` or `ö`; a space matches any whitespace but a line break. A trailing
  /// `:`, `.` or whitespace is optional, so no trailing boundary is required.
  static let labels =
    lastFiveLabels + [
      "fødselsnummer", "fodselsnummer", "fødselsnr", "fødselsnr.", "f.nr.", "f.nr", "fnr",
      "fnr.", "f-nr", "d-nummer", "dnummer", "d-nr", "d.nr", "dnr",
      "fødselsnummer/d-nummer", "fødselsnr/d-nr", "id-nummer", "idnummer",
      "fødselsdato og personnummer", "fødselsnummeret",
      "fødsels nr", "f. nr", "d. nr", "d nummer", "id nummer",
      "fødsels-nr", "føds.nr", "f nr", "identitetsnummer", "id-nr",
      "d number", "id number", "identity number", "d-number", "id nr", "idnr", "føds. nr",
    ]

  /// The labels that name the last five digits as well as the whole number (P99).
  private static let lastFiveLabels = [
    "personnummer", "pers.nr", "personnr", "p.nr", "pnr", "personnummeret",
    "pers. nr", "pers nr", "person nr", "p. nr",
  ]

  /// Characters before the run that the window spans.
  static let windowLength = 40

  private struct Label {
    let letters: [Character]
    /// One word of twelve letters or more may have one character wrong, missing or extra (P105).
    /// A shorter one is too near other words: "personer" is one letter from `personnr`.
    let mayBeMisread: Bool

    init(_ text: String) {
      letters = Array(text)
      mayBeMisread = letters.count >= 12 && letters.allSatisfy(\.isLetter)
    }

    var longest: Int { letters.count + (mayBeMisread ? 1 : 0) }
  }

  private static let all = labels.map(Label.init)
  private static let lastFive = lastFiveLabels.map(Label.init)
  private static let longest = all.map(\.longest).max() ?? 0
  private static let oSlashSpellings: Set<String> = ["ø", "o", "0", "ö"]
  /// Besides whitespace and the start of the text, what may precede a label. `|` is the edge of a
  /// box. Never a hyphen: `KID-nummer` ends like a label.
  private static let boundaryPunctuation: Set<Character> = [
    "(", "/", ".", ",", ";", "!", "?", "|", ":",
  ]

  /// True when a label's last character is one of the 40 characters before
  /// `start`, and the whole label lies on the run's line or the previous line.
  static func isInWindow(before start: Int, in chars: [Character]) -> Bool {
    let windowStart = max(start - windowLength, 0)
    var earliest = start
    var newlines = 0
    while earliest > max(windowStart - (longest - 1), 0) {
      if chars[earliest - 1].isNewline { newlines += 1 }
      if newlines == 2 { break }
      earliest -= 1
    }
    return (earliest..<start).contains { labelStart in
      ends(of: all, from: labelStart, upTo: start, in: chars).contains { $0 > windowStart }
    }
  }

  /// True when a label ends right before `end`.
  static func stands(endingAt end: Int, in chars: [Character]) -> Bool {
    stands(oneOf: all, endingAt: end, in: chars)
  }

  /// True when a label that names the last five digits ends right before `end`.
  static func namesLastFiveDigits(endingAt end: Int, in chars: [Character]) -> Bool {
    stands(oneOf: lastFive, endingAt: end, in: chars)
  }

  private static func stands(oneOf labels: [Label], endingAt end: Int, in chars: [Character])
    -> Bool
  {
    (max(end - longest, 0)..<end).contains {
      ends(of: labels, from: $0, upTo: end, in: chars).contains(end)
    }
  }

  /// True when `line` holds a label that names the last five digits and that ends at none of the
  /// places in `followed`.
  static func namesLastFiveDigits(
    in line: Range<Int>, notEndingAt followed: Set<Int>, _ chars: [Character]
  ) -> Bool {
    line.contains { start in
      let ends = ends(of: lastFive, from: start, upTo: line.upperBound, in: chars)
      return !ends.isEmpty && followed.isDisjoint(with: ends)
    }
  }

  /// Where a label that begins at `start` can end, at `limit` at the latest. A misread label can
  /// be read as one with a letter wrong and as one with a letter missing.
  private static func ends(
    of labels: [Label], from start: Int, upTo limit: Int, in chars: [Character]
  ) -> [Int] {
    // Every label begins with a letter, a misread one too.
    guard start < limit, chars[start].isLetter, isBoundary(before: start, in: chars) else {
      return []
    }
    return labels.flatMap { label -> [Int] in
      let end = start + label.letters.count
      let possible = label.mayBeMisread ? [end - 1, end, end + 1] : [end]
      return possible.filter { end in
        guard end <= limit else { return false }
        return label.mayBeMisread
          ? isNearly(label.letters, start..<end, in: chars)
          : zip(label.letters, chars[start..<end]).allSatisfy(isSame)
      }
    }
  }

  private static func isBoundary(before offset: Int, in chars: [Character]) -> Bool {
    guard offset > 0 else { return true }
    let c = chars[offset - 1]
    return c.isWhitespace || boundaryPunctuation.contains(c)
  }

  /// `range` is `label`, or `label` with one character wrong, missing or extra. Both ends must be
  /// letters: a space or a digit there belongs to what stands beside the label.
  private static func isNearly(_ label: [Character], _ range: Range<Int>, in chars: [Character])
    -> Bool
  {
    let seen = chars[range]
    let same = zip(label, seen).prefix { isSame($0, $1) }.count
    // Past the first difference both must go on alike.
    let restOfLabel = label.dropFirst(seen.count > label.count ? same : same + 1)
    let restOfSeen = seen.dropFirst(seen.count < label.count ? same : same + 1)
    return zip(restOfLabel, restOfSeen).allSatisfy(isSame)
      && seen.first?.isLetter == true && seen.last?.isLetter == true
      && !seen.contains(where: \.isNewline)
  }

  private static func isSame(_ expected: Character, _ seen: Character) -> Bool {
    switch expected {
    case " ": seen.isWhitespace && !seen.isNewline
    case "ø": oSlashSpellings.contains(seen.lowercased())
    default: seen.lowercased() == String(expected)
    }
  }
}
