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
    return ReadBack(
      sender: sender(in: Array(firstPage.prefix(letterheadLines))),
      letterDate: letterDate(in: Array(firstPage.prefix(dateLines))),
      dateSentence: dateSentence(in: pages.flatMap { $0 }.joined(separator: "\n")))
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

  /// The first sentence with a date or a period. An impossible date may be a misread one, so
  /// its sentence is kept for the user to check, as not sure.
  private static func dateSentence(in text: String) -> Found<String>? {
    for sentence in sentences(in: text) {
      let written = dates(in: sentence)
      guard !written.isEmpty || matches(period, in: sentence) else { continue }
      let worded =
        sentence.range(of: frist, options: .caseInsensitive) != nil
        || matches(innen, in: sentence)
      let sure = worded && written.allSatisfy(isRealDate)
      return Found(value: sentence, isSure: sure)
    }
    return nil
  }

  /// Splits on `.`, `!` or `?` followed by whitespace or the end of the text.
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
        if character == "." && !atEnd && isOrdinalDay(before: current, after: characters, at: index)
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

  // MARK: Regex helpers

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns are literals fixed at build time.
    try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
  }

  private static func matches(_ regex: NSRegularExpression, in text: String) -> Bool {
    regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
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
