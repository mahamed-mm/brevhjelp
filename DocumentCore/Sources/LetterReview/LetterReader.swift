import DocumentText
import Foundation

/// A value read back from the letter, with whether the matcher is sure of it.
/// Holds letter text: descriptions give counts only.
public struct Found<Value: Sendable>: Sendable {
  public let value: Value
  public let isSure: Bool

  public init(value: Value, isSure: Bool) {
    self.value = value
    self.isSure = isSure
  }
}

/// What the Text Review screen shows the user to confirm. Letter dates are
/// `DateComponents` with year, month and day only (Gregorian, UTC). It never
/// computes or labels a deadline: the app explains, it never advises.
public struct ReadBack: Sendable {
  public let sender: Found<String>?
  public let letterDate: Found<DateComponents>?
  public let dateSentence: Found<String>?

  public init(
    sender: Found<String>?, letterDate: Found<DateComponents>?, dateSentence: Found<String>?
  ) {
    self.sender = sender
    self.letterDate = letterDate
    self.dateSentence = dateSentence
  }
}

// Counts only: letter text never appears in descriptions or dumps (ruling R11).
extension Found: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String {
    if let text = value as? String { return "Found(characters: \(text.count), sure: \(isSure))" }
    return "Found(sure: \(isSure))"
  }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension ReadBack: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String {
    "ReadBack(sender: \(sender != nil), letterDate: \(letterDate != nil), "
      + "dateSentence: \(dateSentence != nil))"
  }
  public var debugDescription: String { description }

  /// Property labels with presence flags only, never the values.
  public var customMirror: Mirror {
    Mirror(
      self,
      children: [
        (label: "sender", value: sender != nil),
        (label: "letterDate", value: letterDate != nil),
        (label: "dateSentence", value: dateSentence != nil),
      ], displayStyle: .struct)
  }
}

public enum LetterReader {
  private static let letterheadLines = 8
  private static let dateLines = 15

  /// Canonical sender and the names that map to it. The first match in the
  /// table wins.
  private static let senders: [(pattern: NSRegularExpression, canonical: String)] = [
    ("NAV", "NAV"),
    ("Arbeids- og velferdsetaten", "NAV"),
    ("Skatteetaten", "Skatteetaten"),
    ("UDI", "UDI"),
    ("Utlendingsdirektoratet", "UDI"),
    ("Helfo", "Helfo"),
    ("Lånekassen", "Lånekassen"),
    ("Husbanken", "Husbanken"),
    ("Politiet", "Politiet"),
  ].map { (regex(wholeWord(NSRegularExpression.escapedPattern(for: $0.0))), $0.1) }

  /// Every string returned is in NFC, whatever form the recogniser used.
  public static func readBack(_ document: RecognizedDocument) -> ReadBack {
    // NFC once, here: the patterns compare scalars, so "a" + U+030A would not match "å".
    let pages = document.pages.map { page in
      page.lines.map(\.string.precomposedStringWithCanonicalMapping)
    }
    let firstPage = pages[0]
    let letterDate = letterDate(in: Array(firstPage.prefix(dateLines)))
    let passages = zip(document.pages, pages).enumerated().flatMap { index, page in
      passages(
        in: page.1, gaps: Set(ParagraphGaps.lineIndices(in: page.0)),
        letterhead: index == 0 ? letterheadEnd(in: page.1) : 0, letterDate: letterDate?.value)
    }
    return ReadBack(
      sender: sender(in: Array(firstPage.prefix(letterheadLines))),
      letterDate: letterDate, dateSentence: dateSentence(in: passages))
  }

  // MARK: Sender

  private static func sender(in lines: [String]) -> Found<String>? {
    for entry in senders {
      if lines.contains(where: { matches(entry.pattern, in: $0) }) {
        return Found(value: entry.canonical, isSure: true)
      }
    }
    if let line = lines.first(where: { matches(kommune, in: $0) }) {
      return Found(
        value: line.trimmingCharacters(in: .whitespacesAndNewlines), isSure: false)
    }
    return nil
  }

  private static let kommune = regex(wholeWord("kommune"))

  private static func wholeWord(_ escaped: String) -> String {
    "(?<![\\p{L}\\p{N}])" + escaped + "(?![\\p{L}\\p{N}])"
  }

  // MARK: Letter date

  private static let monthNames = [
    "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september",
    "oktober", "november", "desember",
  ]
  private static let monthAlternatives = monthNames.joined(separator: "|")
  /// dd.mm.yyyy or dd.mm.yy.
  private static let numericDate = regex(
    #"(?<!\d)(\d{1,2})\.(\d{1,2})\.(\d{4}|\d{2})(?!\d)"#)
  /// d. <month> yyyy.
  private static let namedDate = regex(
    #"(?<!\d)(\d{1,2})\.\s*("# + monthAlternatives + #")(?![\p{L}])\s*(\d{4})(?!\d)"#)
  private static let ordinalBeforeMonth = regex(#"(?<!\d)\d{1,2}$"#)
  private static let monthStart = regex("^\\s*(" + monthAlternatives + ")(?![\\p{L}])")
  private static let datoLabel = regex(#"^\s*dato\s*:"#)

  private static func letterDate(in lines: [String]) -> Found<DateComponents>? {
    for line in lines where matches(datoLabel, in: line) {
      if let date = firstValidDate(in: line) { return Found(value: date, isSure: true) }
    }
    for line in lines {
      if let date = firstValidDate(in: line) { return Found(value: date, isSure: false) }
    }
    return nil
  }

  private static func firstValidDate(in text: String) -> DateComponents? {
    dates(in: text).first(where: isRealDate)
  }

  /// Everything written as a date, in text order, including days that do not exist.
  private static func dates(in text: String) -> [DateComponents] {
    var found: [(location: Int, components: DateComponents)] = []
    for match in captureMatches(numericDate, in: text) {
      guard match.groups.count == 3, let day = Int(match.groups[0]),
        let month = Int(match.groups[1]), var year = Int(match.groups[2])
      else { continue }
      if match.groups[2].count == 2 { year += 2000 }
      found.append((match.location, DateComponents(year: year, month: month, day: day)))
    }
    for match in captureMatches(namedDate, in: text) {
      guard match.groups.count == 3, let day = Int(match.groups[0]),
        let index = monthNames.firstIndex(of: match.groups[1].lowercased()),
        let year = Int(match.groups[2])
      else { continue }
      found.append((match.location, DateComponents(year: year, month: index + 1, day: day)))
    }
    return found.sorted { $0.location < $1.location }.map(\.components)
  }

  private static func isRealDate(_ components: DateComponents) -> Bool {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    guard let date = calendar.date(from: components) else { return false }
    let back = calendar.dateComponents([.year, .month, .day], from: date)
    return back.year == components.year && back.month == components.month
      && back.day == components.day
  }

  // MARK: Date sentence

  // Duplicated from docs/ai-pipeline.md 7.2 (the relative_anchored period
  // check): LetterReview cannot import LetterSchema. Keep in step with it.
  private static let periodNumberWords =
    "fjorten|tretti|seks|fire|åtte|ett|fem|sju|syv|tre|en|to|ni|ti"
  private static let periodUnits =
    "dager|dag|uker|uke|veker|veke|måneder|måned|månader|månad"
  private static let period = regex(
    "(?<![\\p{L}\\d])(\\d+|" + periodNumberWords + ")\\s*(" + periodUnits + ")")

  private static let frist = "frist"
  private static let innen = regex(wholeWord("innen"))

  /// Which sentence is shown: the lowest comes first, and of two alike the first in the letter.
  private enum Rank: Int {
    /// A time limit, due date or appointment with a day that does not exist. It may be a misread
    /// one, so the user is shown it, as not sure.
    case misreadLimit
    /// The reader's own time limit, or a labelled due date or appointment.
    case limit
    /// Only "innen": often what the office promises to do.
    case within
    case other
  }

  private static func dateSentence(in passages: [String]) -> Found<String>? {
    var best: (rank: Rank, found: Found<String>)?
    for sentence in passages.flatMap(sentences) {
      let written = dates(in: sentence)
      guard !written.isEmpty || matches(period, in: sentence) else { continue }
      let isWorded = isWordedAsLimit(sentence)
      let isLabelled = hasLimitLabel(sentence)
      let isReal = written.allSatisfy(isRealDate)
      let rank: Rank =
        if (isWorded || isLabelled) && !isReal {
          .misreadLimit
        } else if hasFrist(sentence) || isLabelled {
          .limit
        } else if isWorded {
          .within
        } else {
          .other
        }
      if best.map({ rank.rawValue < $0.rank.rawValue }) ?? true {
        best = (rank, Found(value: sentence, isSure: isWorded && isReal))
      }
    }
    return best?.found
  }

  private static func isWordedAsLimit(_ text: String) -> Bool {
    hasFrist(text) || matches(innen, in: text)
  }

  private static func hasFrist(_ text: String) -> Bool {
    text.range(of: frist, options: .caseInsensitive) != nil
  }

  private static func hasLimitLabel(_ sentence: String) -> Bool {
    label(of: sentence).map { matches(limitLabel, in: $0.label) } ?? false
  }

  // MARK: Passages

  /// "Dato: 10.12.2026", or only "Dato:" with its value on the next line. The colon of a time is
  /// no label's.
  private static let field = regex(
    #"^\s*((?:[^.:!?]|\.(?!\s)){1,40})(?:(?<!\d):|:(?!\d))\s*(.*)$"#)
  private static let administrative = regex(
    #"dato|date|nummer|(?<!\p{L})\p{L}*nr|ref|sak|telefon|tlf|kid"#)
  private static let ownDateLabel = regex(
    #"^(?:(?:vår|deres|brevets|brev|faktura|utskrifts)[ -]?)?dato(?:\s*/.*)?$"#)
  private static let birthLabel = regex("^(?:født|fødsels)")
  /// A due date or an appointment. It counts in the letterhead too, where an invoice can have it.
  private static let limitLabel = regex(#"forfall|møte|^(?:tid|time|tidspunkt)(?!\p{L})"#)
  private static let writtenDate =
    #"\d{1,2}\.\s?(?:\d{1,2}\.\d{2,4}|(?:"# + monthAlternatives + #")\s+\d{4})"#
  /// "Oslo, 15. desember 2026", or the date alone.
  private static let placeAndDate = regex(
    #"^\s*(?:\p{L}+(?:\s\p{L}+)?,?\s+)?(?:den\s+)?"# + writtenDate + #"\s*$"#)
  private static let endOfProse = regex(#"\p{L}{3}[.!?](?:\s|$)"#)
  private static let amountAtEnd = regex(#"\d(?:\s?kr\.?|\s?kroner|,\d{2}|,-)\s*$"#)
  private static let word = regex(#"\p{L}{2,}"#)
  private static let bullet = regex(#"^\s*[-–•*]\s"#)

  /// The label of a line that is a labelled field, and what stands after it. A sentence that
  /// goes on from the line before does not begin with a capital, and is no field.
  private static func label(of line: String) -> (label: String, value: String)? {
    guard startsNew(line) || matches(datoLabel, in: line),
      let groups = captureMatches(field, in: line).first?.groups, groups.count == 2
    else { return nil }
    return (groups[0].trimmingCharacters(in: .whitespaces), groups[1])
  }

  /// How many lines of the first page are the letterhead: down to the last reference, number or
  /// date above the first sentence. 0 where there is none, and nothing is left out then.
  private static func letterheadEnd(in lines: [String]) -> Int {
    var end = 0
    var hasDate = false
    for (index, line) in lines.prefix(dateLines).enumerated() {
      if let (label, value) = label(of: line) {
        if matches(administrative, in: label) {
          end = min(index + (value.isEmpty ? 2 : 1), lines.count)
          hasDate = hasDate || matches(ownDateLabel, in: label)
        }
        continue
      }
      let isProse = count(word, in: line) >= 3 && matches(endOfProse, in: line)
      if isProse || isWordedAsLimit(line) { break }
      if !hasDate && matches(placeAndDate, in: line) {
        end = index + 1
        hasDate = true
      }
    }
    return end
  }

  /// The parts of a page that no sentence goes beyond, without the letterhead and the letter's
  /// own date.
  private static func passages(
    in lines: [String], gaps: Set<Int>, letterhead: Int, letterDate: DateComponents?
  ) -> [String] {
    var starts = [0]
    for index in lines.indices.dropFirst()
    where gaps.contains(index) || endsPassage(before: index, in: lines, letterhead: letterhead) {
      starts.append(index)
    }
    return zip(starts, starts.dropFirst() + [lines.count]).compactMap { start, end in
      guard start < end else { return nil }
      let text = lines[start..<end].joined(separator: "\n")
      guard let label = label(of: lines[start])?.label else {
        return start < letterhead ? nil : text
      }
      // Two fields can be read as one line, and a time limit is never left out.
      if isWordedAsLimit(text) { return text }
      if matches(birthLabel, in: label) { return nil }
      if matches(ownDateLabel, in: label) {
        // An appointment can have the same label, with another date.
        let date = firstValidDate(in: text)
        return start < letterhead || letterDate == nil || date == letterDate ? nil : text
      }
      return start < letterhead && !matches(limitLabel, in: label) ? nil : text
    }
  }

  private static func endsPassage(
    before index: Int, in lines: [String], letterhead: Int
  ) -> Bool {
    let (last, next) = (lines[index - 1], lines[index])
    if label(of: next) != nil || matches(bullet, in: next) || isTableRow(next) { return true }
    if let (_, value) = label(of: last) {
      // "Tid: 11. januar 2027 klokken", with the time on the next line.
      let isCutShort =
        (last.last?.isLetter == true || matches(abbreviation, in: last))
        && next.first?.isNumber == true
      return !value.isEmpty && !goesOn(next) && !isCutShort
    }
    if index < letterhead { return true }
    let hasLabelAbove = index > 1 && label(of: lines[index - 2])?.value.isEmpty == true
    if isTableRow(last) || hasLabelAbove { return !goesOn(next) }
    // "Å betale 1 650,00 kr", the last row of a table.
    if startsNew(next), startsNew(last), matches(amountAtEnd, in: last), count(word, in: last) <= 3
    {
      return true
    }
    return startsNew(next)
      && hasRoom(for: next, after: last, above: index > 1 ? lines[index - 2] : "")
  }

  /// Whether the first word of `next` would have had room after `last`, as after a heading: the
  /// line was ended on purpose. Compared with the lines beside it, so that a narrow column counts
  /// as it is. Lines of one paragraph differ a little in length.
  private static func hasRoom(for next: String, after last: String, above: String) -> Bool {
    let first = next.split(whereSeparator: \.isWhitespace).first?.count ?? 0
    return Double(last.count + 1 + first) <= 0.85 * Double(max(next.count, above.count))
  }

  /// "Termin 1 15.01.2027 1 000 kr": a date, an amount at the end, and hardly a word.
  private static func isTableRow(_ line: String) -> Bool {
    !goesOn(line) && !dates(in: line).isEmpty && matches(amountAtEnd, in: line)
      && count(word, in: line) <= 3
  }

  private static func startsNew(_ line: String) -> Bool {
    line.first { !$0.isWhitespace }?.isUppercase == true
  }

  private static func goesOn(_ line: String) -> Bool {
    line.first { !$0.isWhitespace }?.isLowercase == true
  }

  /// Splits on `.`, `!` or `?` followed by whitespace or the end of the text, but not inside
  /// "15. januar" or "kl. 10.00".
  /// Each sentence keeps its end mark and has whitespace runs collapsed.
  private static func sentences(in text: String) -> [String] {
    var result: [String] = []
    var current = ""
    let characters = Array(text)
    for (index, character) in characters.enumerated() {
      current.append(character)
      guard character == "." || character == "!" || character == "?" else { continue }
      let atEnd = index + 1 == characters.count
      if atEnd || characters[index + 1].isWhitespace {
        if character == "." && !atEnd
          && (isOrdinalDay(before: current, after: characters, at: index)
            || isAbbreviation(before: current, after: characters, at: index))
        {
          continue
        }
        result.append(current)
        current = ""
      }
    }
    result.append(current)
    return result.compactMap { raw in
      let collapsed = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
      return collapsed.isEmpty ? nil : collapsed
    }
  }

  /// True for the dot of an ordinal day: "15." followed by whitespace and a month name.
  private static func isOrdinalDay(
    before current: String, after characters: [Character], at index: Int
  ) -> Bool {
    let body = String(current.dropLast())
    guard matches(ordinalBeforeMonth, in: body) else { return false }
    let rest = String(characters[(index + 1)...].prefix(20))
    return matches(monthStart, in: rest)
  }

  private static let abbreviation = regex(#"(?<!\p{L})(?:kl|nr|ca)\.$"#)

  /// True for the dot of "kl. 10.00", "nr. 3" and "ca. 5": a number follows it.
  private static func isAbbreviation(
    before current: String, after characters: [Character], at index: Int
  ) -> Bool {
    characters[(index + 1)...].first { !$0.isWhitespace }?.isNumber == true
      && matches(abbreviation, in: current)
  }

  // MARK: Regex helpers

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns are literals fixed at build time.
    try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
  }

  private static func matches(_ regex: NSRegularExpression, in text: String) -> Bool {
    regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
  }

  private static func count(_ regex: NSRegularExpression, in text: String) -> Int {
    regex.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text))
  }

  private static func captureMatches(
    _ regex: NSRegularExpression, in text: String
  ) -> [(location: Int, groups: [String])] {
    let range = NSRange(text.startIndex..., in: text)
    return regex.matches(in: text, range: range).map { match in
      (
        match.range.location,
        (1..<match.numberOfRanges).compactMap { index in
          Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
      )
    }
  }
}
