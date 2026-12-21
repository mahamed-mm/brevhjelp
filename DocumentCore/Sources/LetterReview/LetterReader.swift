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
  private static let senders: [(name: String, canonical: String)] = [
    ("NAV", "NAV"),
    ("Arbeids- og velferdsetaten", "NAV"),
    ("Skatteetaten", "Skatteetaten"),
    ("UDI", "UDI"),
    ("Utlendingsdirektoratet", "UDI"),
    ("Helfo", "Helfo"),
    ("Lånekassen", "Lånekassen"),
    ("Husbanken", "Husbanken"),
    ("Politiet", "Politiet"),
  ]

  public static func readBack(_ document: RecognizedDocument) -> ReadBack {
    let firstPage = document.pages[0].lines.map(\.string)
    return ReadBack(
      sender: sender(in: Array(firstPage.prefix(letterheadLines))),
      letterDate: letterDate(in: Array(firstPage.prefix(dateLines))),
      dateSentence: dateSentence(in: document))
  }

  // MARK: Sender

  private static func sender(in lines: [String]) -> Found<String>? {
    for entry in senders {
      let pattern = wholeWord(NSRegularExpression.escapedPattern(for: entry.name))
      if lines.contains(where: { matches(pattern, in: $0) }) {
        return Found(value: entry.canonical, isSure: true)
      }
    }
    let kommune = wholeWord("kommune")
    if let line = lines.first(where: { matches(kommune, in: $0) }) {
      return Found(
        value: line.trimmingCharacters(in: .whitespacesAndNewlines), isSure: false)
    }
    return nil
  }

  private static func wholeWord(_ escaped: String) -> String {
    "(?<![\\p{L}\\p{N}])" + escaped + "(?![\\p{L}\\p{N}])"
  }

  // MARK: Letter date

  private static let numericDate = #"(?<!\d)(\d{1,2})\.(\d{1,2})\.(\d{4})(?!\d)"#
  private static let datoLabel = #"^\s*dato\s*:"#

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
    for groups in captureGroups(numericDate, in: text) {
      guard groups.count == 3, let day = Int(groups[0]), let month = Int(groups[1]),
        let year = Int(groups[2])
      else { continue }
      let components = DateComponents(year: year, month: month, day: day)
      if isRealDate(components) { return components }
    }
    return nil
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
  private static let period =
    "(?<![\\p{L}\\d])(\\d+|" + periodNumberWords + ")\\s*(" + periodUnits + ")"

  private static let frist = "frist"
  private static let innen = wholeWord("innen")

  private static func dateSentence(in document: RecognizedDocument) -> Found<String>? {
    let text = document.pages.map(\.text).joined(separator: "\n")
    for sentence in sentences(in: text) {
      guard matches(numericDate, in: sentence) || matches(period, in: sentence) else { continue }
      let sure =
        sentence.range(of: frist, options: .caseInsensitive) != nil
        || matches(innen, in: sentence)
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

  // MARK: Regex helpers

  private static func matches(_ pattern: String, in text: String) -> Bool {
    text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
  }

  private static func captureGroups(_ pattern: String, in text: String) -> [[String]] {
    // The patterns are literals fixed at build time.
    let regex = try! NSRegularExpression(pattern: pattern)
    let range = NSRange(text.startIndex..., in: text)
    return regex.matches(in: text, range: range).map { match in
      (1..<match.numberOfRanges).compactMap { index in
        Range(match.range(at: index), in: text).map { String(text[$0]) }
      }
    }
  }
}
