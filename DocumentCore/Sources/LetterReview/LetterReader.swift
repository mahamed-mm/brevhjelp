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
    let letterhead = letterheadEnd(in: firstPage)
    let letterDate = letterDate(
      in: Array(firstPage.prefix(dateLines)), letterhead: firstPage.prefix(letterhead))
    // An unlabelled date below the letterhead is not known to be the letter's own.
    let ownDate = letterDate.flatMap { $0.isOwn ? $0.found.value : nil }
    let passages = zip(document.pages, pages).enumerated().flatMap { index, page in
      passages(
        in: page.1, gaps: Set(ParagraphGaps.lineIndices(in: page.0)),
        letterhead: index == 0 ? letterhead : 0, ownDate: ownDate)
    }
    return ReadBack(
      sender: sender(in: Array(firstPage.prefix(letterheadLines))),
      letterDate: letterDate?.found, dateSentence: dateSentence(in: passages, after: ownDate))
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
  private static let shortMonths = [
    "jan", "feb", "mar", "apr", "mai", "jun", "jul", "aug", "sep", "okt", "nov", "des",
  ]
  /// No digit before it, and no letter that a digit was read as: "l5.01.2027" is not the 5th.
  private static let dayStart = #"(?<!\d)(?<!(?<!\p{L})[oqil|sbzg])"#
  /// dd.mm.yyyy or dd.mm.yy, also with "/", and with spaces after the dots when the year has four
  /// digits.
  private static let numericDate = regex(
    dayStart
      + #"(\d{1,2})(?:\.\s?(\d{1,2})\.\s?(\d{4})|\.(\d{1,2})\.(\d{2})|/(\d{1,2})/(\d{4}|\d{2}))(?!\d)"#
  )
  /// d. <month> yyyy. The month can be short, and the year can be missing.
  private static let namedDate = regex(
    dayStart + #"(\d{1,2})(?:\.\s*|\s+(?=\p{L}{3,}\s))("# + monthAlternatives + "|sept|"
      + shortMonths.joined(separator: "|") + #")(?!\p{L})\.?(?:\s*(\d{4})(?!\d))?"#)
  private static let ordinalBeforeMonth = regex(#"(?<!\d)\d{1,2}$"#)
  private static let monthStart = regex(
    "^\\s*(" + monthAlternatives + "|sept|" + shortMonths.joined(separator: "|") + ")(?!\\p{L})")
  private static let datoLabel = regex(#"^\s*dato\s*:"#)

  /// The earliest of the letter's own dates: a later one can be an appointment, or misread. Without
  /// one, the first date there is.
  private static func letterDate(
    in lines: [String], letterhead: ArraySlice<String>
  ) -> (found: Found<DateComponents>, isOwn: Bool)? {
    let labelled = lines.lazy.filter { matches(datoLabel, in: $0) }.compactMap(firstValidDate).first
    let own = ([labelled] + letterhead.map(ownDate)).compactMap { $0 }.min(by: isBefore)
    if let own { return (Found(value: own, isSure: own == labelled), true) }
    return lines.lazy.compactMap(firstValidDate).first.map {
      (Found(value: $0, isSure: false), false)
    }
  }

  private static func firstValidDate(in text: String) -> DateComponents? {
    dates(in: text).first { $0.year != nil && isRealDate($0) }
  }

  /// Everything written as a date, in text order, including days that do not exist. The year is nil
  /// where none is written.
  private static func dates(in text: String) -> [DateComponents] {
    var found: [(location: Int, components: DateComponents)] = []
    for match in captureMatches(numericDate, in: text) {
      let parts = match.groups.compactMap { Int($0) }
      guard parts.count == 3 else { continue }
      let year = match.groups[2].count == 2 ? parts[2] + 2000 : parts[2]
      found.append((match.location, DateComponents(year: year, month: parts[1], day: parts[0])))
    }
    for match in captureMatches(namedDate, in: text) {
      guard let day = Int(match.groups[0]),
        let index = shortMonths.firstIndex(of: String(match.groups[1].lowercased().prefix(3)))
      else { continue }
      let year = match.groups.count > 2 ? Int(match.groups[2]) : nil
      found.append((match.location, DateComponents(year: year, month: index + 1, day: day)))
    }
    return found.sorted { $0.location < $1.location }.map(\.components)
  }

  /// A day that is in the calendar, in a year that a letter can be about.
  private static func isRealDate(_ components: DateComponents) -> Bool {
    // Without a year, 29 February may be one.
    var full = components
    full.year = components.year ?? 2028
    guard let year = full.year, (1900...2100).contains(year), let date = utc.date(from: full)
    else { return false }
    return utc.dateComponents([.year, .month, .day], from: date) == full
  }

  private static let utc = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
  }()

  // MARK: Broken dates

  /// A digit, or a letter that is read in its place.
  private static let digitLike = "[0-9oqil|sbzg]"
  /// "15.O1.2027", "15.012027", "15 01.2027": the shape of a date. With other marks than two full
  /// stops the year must look like one, so that an amount or an account number does not count.
  private static let brokenNumericDate = regex(
    #"(?<![\p{L}\d])(?:D{1,2}\.D{1,2}\.D{2,4}|(?=D?\d|DD?\.)D{1,2}\s?[.,/ ]\s?D{1,2}\s?[.,/ ]?\s?[2z]\s?[0oq]DD)(?![\p{L}\d])"#
      .replacing("D", with: digitLike))
  /// "l5. januar", "8, januar", "8. ianuar": a day and a word. A digit or a full stop must be there:
  /// "og mai" is no date.
  private static let brokenNamedDate = regex(
    #"(?<![\p{L}\d])(?=D?\d|DD?\.)D{1,2}(?:[.,]\s?|\s)([\p{L}\d]{3,9})(?![\p{L}\d])"#
      .replacing("D", with: digitLike))

  /// Whether something in the text has the shape of a date.
  private static func hasBrokenDate(_ text: String) -> Bool {
    matches(brokenNumericDate, in: text)
      || captureMatches(brokenNamedDate, in: text).contains { match in
        guard let word = match.groups.first?.lowercased() else { return false }
        return monthNames.contains { month in
          differences(word, month) <= (month.count > 5 ? 2 : month.count > 3 ? 1 : 0)
        }
      }
  }

  /// How many characters must be changed, added or taken away to make one word of the other.
  private static func differences(_ one: String, _ other: String) -> Int {
    let other = Array(other)
    var row = Array(0...other.count)
    for (line, character) in one.enumerated() {
      var last = row[0]
      row[0] = line + 1
      for index in other.indices {
        let changed = last + (character == other[index] ? 0 : 1)
        last = row[index + 1]
        row[index + 1] = min(changed, last + 1, row[index] + 1)
      }
    }
    return row[other.count]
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
  private static let within = regex(wholeWord("(?:innen|innan|senest)"))
  /// "kl. 09.30", "klokken 12".
  private static let timeOfDay = regex(#"(?<!\p{L})(?:kl|klokken|klokka)\.?\s*\d{1,2}(?!\d)"#)
  /// "åpent", "stengt" and "09.00–15.00".
  private static let openingHours = regex(
    #"(?<!\p{L})(?:åp[en]|open|steng)|\d{1,2}[.:]\d{2}\s?[-–]\s?(?:kl\.?\s?)?\d{1,2}[.:]\d{2}"#)
  private static let due = regex("forfall")
  /// "født 01.02.2022": a date of birth is never what the letter is about.
  private static let birthDate = regex(
    #"(?<!\p{L})(?:født|fødd|fødselsdato)\s*:?\s*(?:den\s+)?(?:\d{1,2}[./]\d{1,2}[./]\d{2,4}|\d{1,2}\.\s*\p{L}+\s+\d{4})"#
  )

  /// Which sentence is shown: the lowest comes first, and of two alike the first in the letter.
  private enum Rank: Int {
    /// A time limit, due date or appointment with a day that does not exist or cannot be read. The
    /// user is shown it, as not sure.
    case misreadLimit
    /// The reader's own time limit, or a labelled due date or appointment.
    case limit
    /// A day with a time.
    case appointment
    /// Only "innen" or "senest": often what the office promises to do.
    case within
    case other
    /// Every date is before the letter's own, as the first due date in a reminder.
    case past
  }

  private static func dateSentence(
    in passages: [String], after ownDate: DateComponents?
  ) -> Found<String>? {
    let sentences = passages.flatMap(sentences)
    let trusted = ownDate.flatMap { isPlausible($0, beside: sentences) ? $0 : nil }
    var best: (rank: Rank, found: Found<String>)?
    var hasOldLimit = false
    for sentence in sentences where !isOwnDateLine(sentence, ownDate) {
      guard let (rank, isSure) = judge(sentence, after: trusted) else { continue }
      if rank == .past,
        isWordedAsLimit(sentence) || hasLimitLabel(sentence) || hasTimeOfDay(sentence),
        !dates(in: sentence).contains(where: { $0 == ownDate })
      {
        hasOldLimit = true
      }
      if best.map({ rank.rawValue < $0.rank.rawValue }) ?? true {
        best = (rank, Found(value: sentence, isSure: isSure))
      }
    }
    guard let best, let ownDate, mustBeChecked(best.found.value, best.rank, hasOldLimit, ownDate)
    else { return best?.found }
    return Found(value: best.found.value, isSure: false)
  }

  /// The letter's own date can be misread, and then an old limit or appointment is the real one, or
  /// what is shown is an old one. A sentence with a later day of its own needs no such check: an old
  /// limit is ordinary in a reminder.
  private static func mustBeChecked(
    _ sentence: String, _ rank: Rank, _ hasOldLimit: Bool, _ ownDate: DateComponents
  ) -> Bool {
    let written = dates(in: withoutBirthDates(sentence))
    if hasOldLimit && rank != .past
      && !written.contains(where: { isRealDate($0) && isBefore(ownDate, $0) })
    {
      return true
    }
    return !written.isEmpty && !matches(period, in: sentence)
      && written.allSatisfy { isBefore($0, ownDate) }
  }

  /// False when every other date is more than half a year before it: it is misread then.
  private static func isPlausible(_ ownDate: DateComponents, beside sentences: [String]) -> Bool {
    let others = sentences.flatMap { dates(in: withoutBirthDates($0)) }
      .filter { $0.year != nil && $0 != ownDate && isRealDate($0) }
      .compactMap { utc.date(from: $0) }
    guard let newest = others.max(), let own = utc.date(from: ownDate) else { return true }
    return own.timeIntervalSince(newest) <= 180 * 24 * 60 * 60
  }

  /// "Oslo, 14. desember 2026" once more, below a sentence.
  private static func isOwnDateLine(_ sentence: String, _ ownDate: DateComponents?) -> Bool {
    !isWordedAsLimit(sentence) && dates(in: sentence) == [ownDate]
      && matches(placeAndDate, in: sentence)
  }

  /// nil when the sentence has no date and no period.
  private static func judge(
    _ sentence: String, after ownDate: DateComponents?
  ) -> (rank: Rank, isSure: Bool)? {
    let text = withoutBirthDates(sentence)
    let written = dates(in: text)
    let hasPeriod = matches(period, in: text)
    let isWorded = isWordedAsLimit(text)
    let isLimit = hasFrist(text) || hasLimitLabel(text)
    let hasTime = hasTimeOfDay(text)
    let mustBeRead = isWorded || isLimit || hasTime
    if written.isEmpty && !hasPeriod {
      return mustBeRead && hasBrokenDate(text) ? (.misreadLimit, false) : nil
    }
    let isReal = written.allSatisfy(isRealDate)
    if mustBeRead && !isReal { return (.misreadLimit, false) }
    let isSure = isWorded && isReal
    // "Du kan klage på vedtaket av 1. desember innen 3 uker" is a limit that still runs.
    let isRunning = isWorded && hasPeriod
    let canBeDueToday = isWorded || matches(due, in: text)
    if let ownDate, isReal, !isRunning, !written.isEmpty,
      written.allSatisfy({ isBefore($0, ownDate) || $0 == ownDate && !canBeDueToday })
    {
      return (.past, isSure)
    }
    if isLimit { return (.limit, isSure) }
    if hasTime && !written.isEmpty { return (.appointment, isSure) }
    return (isWorded ? .within : .other, isSure)
  }

  /// False for a day without a year: it may be the next one.
  private static func isBefore(_ date: DateComponents, _ other: DateComponents) -> Bool {
    guard let year = date.year, let month = date.month, let day = date.day,
      let otherYear = other.year, let otherMonth = other.month, let otherDay = other.day
    else { return false }
    return (year, month, day) < (otherYear, otherMonth, otherDay)
  }

  /// A time that somebody is to come at, not one of opening hours.
  private static func hasTimeOfDay(_ text: String) -> Bool {
    matches(timeOfDay, in: text) && !matches(openingHours, in: text)
  }

  private static func withoutBirthDates(_ text: String) -> String {
    birthDate.stringByReplacingMatches(
      in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
  }

  private static func isWordedAsLimit(_ text: String) -> Bool {
    hasFrist(text) || matches(within, in: text)
  }

  private static func hasFrist(_ text: String) -> Bool {
    text.range(of: frist, options: .caseInsensitive) != nil
  }

  private static func hasLimitLabel(_ sentence: String) -> Bool {
    guard let label = label(of: sentence)?.label else { return false }
    return matches(limitLabel, in: label) || matches(limitFieldInside, in: sentence)
  }

  // MARK: Passages

  /// "Dato: 10.12.2026", or only "Dato:" with its value on the next line. The colon of a time is
  /// no label's.
  private static let field = regex(
    #"^\s*((?:[^.:!?]|\.(?!\s)){1,40})(?:(?<!\d):|:(?!\d))\s*(.*)$"#)
  /// The same without a colon: a known label and then a number.
  private static let fieldWithoutColon = regex(
    #"^\s*((?:\p{L}+\s)?(?:\p{L}*(?:dato|forfall|frist|nummer|nr|ref|referanse|møte|møtetid)|kid|telefon|tlf|tid|time|når)\.?)\s+(D.*)$"#
      .replacing("D", with: digitLike))
  private static let administrative = regex(
    #"dato|date|nummer|(?<!\p{L})\p{L}*nr|ref|sak|telefon|tlf|kid"#)
  private static let ownDateLabel = regex(
    #"^(?:(?:vår|deres|brevets|brev|faktura|utskrifts)[ -]?)?dato(?:\s*/.*)?$"#)
  private static let plainDateLabel = regex(#"^dato(?:\s*/.*)?$"#)
  /// A due date or an appointment. It counts in the letterhead too, where an invoice can have it.
  private static let limitLabel = regex(
    #"forfall|møte|^(?:tid|time|tidspunkt|når)(?!\p{L})"#)
  /// Such a label further along the line, when two fields were read as one.
  private static let limitFieldInside = regex(
    #"(?<!\p{L})(?:\p{L}*(?:forfall|møte)\p{L}*|tid|time|tidspunkt|når)\s*:?\s*\d"#)
  private static let writtenDate =
    #"\d{1,2}\.\s?(?:\d{1,2}\.\d{2,4}|(?:"# + monthAlternatives + #")\s+\d{4})"#
  /// "Oslo, 15. desember 2026", or the date alone.
  private static let placeAndDate = regex(
    #"^\s*(?:\p{L}+(?:\s\p{L}+)?,?\s+)?(?:den\s+)?"# + writtenDate + #"\s*$"#)
  private static let endOfProse = regex(#"\p{L}{3}[.!?](?:\s|$)"#)
  private static let amountAtEnd = regex(#"\d(?:\s?kr\.?|\s?kroner|,\d{2}|,-)\s*$"#)
  private static let dateAtEnd = regex(writtenDate + #"\s*$"#)
  /// "08." and "08.01.", with the rest of the date on the next line.
  private static let partOfDate = regex(#"(?<!\d)\d{1,2}\.(?:\d{1,2}\.)?$"#)
  private static let smallWordAtEnd = regex(
    #"(?<!\p{L})(?:av|for|fra|frå|i|innan|innen|med|og|om|på|senest|som|til|ved)$"#)
  private static let word = regex(#"\p{L}{2,}"#)
  private static let bullet = regex(#"^\s*[-–•*]\s"#)

  /// The label of a line that is a labelled field, and what stands after it. A sentence that
  /// goes on from the line before does not begin with a capital, and is no field.
  private static func label(of line: String) -> (label: String, value: String)? {
    guard startsNew(line) || matches(datoLabel, in: line),
      let groups =
        (captureMatches(field, in: line).first
        ?? captureMatches(fieldWithoutColon, in: line).first)?.groups, groups.count == 2
    else { return nil }
    return (groups[0].trimmingCharacters(in: .whitespaces), groups[1])
  }

  /// "KID 1234" is no field of its own after a line that ends in "med".
  private static func isField(_ line: String, after last: String) -> Bool {
    label(of: line) != nil && (matches(field, in: line) || !matches(smallWordAtEnd, in: last))
  }

  /// How many lines of the first page are the letterhead: down to the last reference, number or
  /// date above the first sentence. 0 where there is none, and nothing is left out then.
  private static func letterheadEnd(in lines: [String]) -> Int {
    var end = 0
    var hasDate = false
    for (index, line) in lines.prefix(dateLines).enumerated() {
      if let label = label(of: line)?.label {
        if matches(administrative, in: label) {
          end = index + 1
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

  /// The date in a line of the letterhead that gives the letter's own.
  private static func ownDate(in line: String) -> DateComponents? {
    let isOwn =
      if let label = label(of: line)?.label {
        matches(ownDateLabel, in: label) && !label.lowercased().hasPrefix("deres")
      } else {
        matches(placeAndDate, in: line)
      }
    return isOwn ? firstValidDate(in: line) : nil
  }

  /// The parts of a page that no sentence goes beyond, without the letter's own date and what the
  /// letterhead has besides it. A time limit is never left out.
  private static func passages(
    in lines: [String], gaps: Set<Int>, letterhead: Int, ownDate: DateComponents?
  ) -> [String] {
    var starts = [0]
    for index in lines.indices.dropFirst()
    where gaps.contains(index) || endsPassage(before: index, in: lines, letterhead: letterhead) {
      starts.append(index)
    }
    return zip(starts, starts.dropFirst() + [lines.count]).compactMap { start, end in
      guard start < end else { return nil }
      let text = lines[start..<end].joined(separator: "\n")
      if isWordedAsLimit(text) { return text }
      let hasOtherDate = dates(in: withoutBirthDates(text)).contains { $0 != ownDate }
      let isInLetterhead = start < letterhead
      guard let label = label(of: lines[start])?.label else {
        return isInLetterhead && !hasOtherDate ? nil : text
      }
      // Two fields can be read as one line.
      if hasOtherDate && matches(limitFieldInside, in: text) { return text }
      if matches(ownDateLabel, in: label) {
        // An appointment can have the label "Dato" too, with another date or with a time.
        let isAppointment = hasOtherDate || !isInLetterhead && hasTimeOfDay(text)
        let canBeAppointment = !isInLetterhead || matches(plainDateLabel, in: label)
        return ownDate == nil || !isAppointment || !canBeAppointment ? nil : text
      }
      return isInLetterhead && !matches(limitLabel, in: label) ? nil : text
    }
  }

  private static func endsPassage(
    before index: Int, in lines: [String], letterhead: Int
  ) -> Bool {
    let (last, next) = (lines[index - 1], lines[index])
    if isField(next, after: last) || matches(bullet, in: next) || isTableRow(next) { return true }
    if let (_, value) = label(of: last) {
      // "Tid: 11. januar 2027 klokken", with the time on the next line.
      let isCutShort =
        (last.last?.isLetter == true || last.last == ":" || matches(abbreviation, in: last)
          || matches(partOfDate, in: last)) && next.first?.isNumber == true
      return !value.isEmpty && !goesOn(next) && !isCutShort
    }
    if index <= letterhead {
      // "Vi ringer deg torsdag" with the date on the next line; an address has names and numbers.
      let word = last.split(whereSeparator: \.isWhitespace).last ?? ""
      let isCutShort = word.first?.isLowercase == true && word.last?.isLetter == true
      return !goesOn(next) && !(isCutShort && next.first?.isNumber == true)
    }
    let hasLabelAbove = index > 1 && label(of: lines[index - 2])?.value.isEmpty == true
    if hasLabelAbove { return !goesOn(next) }
    // "Å betale 1 650,00 kr" and "Plassen starter 1. februar 2027": short, and complete.
    if startsNew(next), !goesOn(last), count(word, in: last) <= 3,
      matches(amountAtEnd, in: last) || matches(dateAtEnd, in: last)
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

  /// Splits on `.`, `!` or `?` followed by whitespace or the end of the text, but not where the
  /// sentence goes on: before a small letter, inside a date and after an abbreviation.
  /// Each sentence keeps its end mark and has whitespace runs collapsed.
  private static func sentences(in text: String) -> [String] {
    var result: [String] = []
    var current = ""
    let characters = Array(text)
    for (index, character) in characters.enumerated() {
      current.append(character)
      guard character == "." || character == "!" || character == "?" else { continue }
      let atEnd = index + 1 == characters.count
      guard atEnd || characters[index + 1].isWhitespace else { continue }
      if !atEnd && goesOn(after: current, with: characters[(index + 1)...]) { continue }
      result.append(current)
      current = ""
    }
    result.append(current)
    return result.compactMap { raw in
      let collapsed = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
      return collapsed.isEmpty ? nil : collapsed
    }
  }

  private static let abbreviation = regex(
    #"(?<!\p{L})(?:kl|nr|ca|jf|f\.eks|bl\.a|evt|inkl|ekskl)\.$"#)
  private static let restOfDate = regex(#"^\s*(?:\d{1,2}\.\s?)?\d{4}(?!\d)"#)

  /// Only the last few characters of `current` are looked at: it can be a whole page.
  private static func goesOn(after current: String, with rest: ArraySlice<Character>) -> Bool {
    if rest.first(where: { !$0.isWhitespace })?.isLowercase == true { return true }
    let end = String(current.suffix(8))
    if matches(abbreviation, in: end) { return true }
    let next = String(rest.prefix(20))
    return matches(ordinalBeforeMonth, in: String(end.dropLast())) && matches(monthStart, in: next)
      || matches(partOfDate, in: end) && matches(restOfDate, in: next)
      || matches(shortMonthAtEnd, in: end) && matches(restOfDate, in: next)
  }

  /// "8. jan.", with the year after it.
  private static let shortMonthAtEnd = regex(
    #"\d\.?\s*(?:sept|"# + shortMonths.joined(separator: "|") + #")\.$"#)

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
