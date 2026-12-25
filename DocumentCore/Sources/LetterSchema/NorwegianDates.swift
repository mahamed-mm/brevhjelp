import Foundation

/// Norwegian date and period parsing for the per-field deadline checks of
/// docs/ai-pipeline.md 7.2. All arithmetic uses the Gregorian calendar in UTC,
/// never the device locale or time zone.
enum NorwegianDates {
  private static let months = [
    "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september",
    "oktober", "november", "desember",
  ]

  private static let numberWords: [(String, Int)] = [
    ("fjorten", 14), ("tretti", 30), ("seks", 6), ("fire", 4), ("åtte", 8), ("ett", 1),
    ("fem", 5), ("sju", 7), ("syv", 7), ("tre", 3), ("en", 1), ("to", 2), ("ni", 9), ("ti", 10),
  ]

  // Longest alternative first, so that "dager" is not read as "dag".
  private static let units = [
    "dager", "dagar", "dag", "uker", "uke", "veker", "veke", "måneder", "måned", "månader", "månad",
  ]

  private static let numeric = regex(#"(?<!\d)(\d{1,2})\.(\d{1,2})\.(\d{4}|\d{2})(?!\d)"#)

  private static let named = regex(
    #"(?<!\d)(\d{1,2})\.?\s*("# + months.joined(separator: "|") + #")\s*(\d{4})(?!\d)"#)

  private static let period = regex(
    #"(?<![\p{L}\d])(\d+|"# + numberWords.map(\.0).joined(separator: "|") + #")\s*("#
      + units.joined(separator: "|") + ")")

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns are literals fixed at build time.
    try! NSRegularExpression(pattern: pattern)
  }

  static var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
  }

  /// Every valid date in the quote, in order of appearance.
  static func dates(in quote: String) -> [DateComponents] {
    let s = QuoteNormaliser.normalise(quote)
    var found: [(Int, DateComponents)] = []
    for match in matches(numeric, in: s) {
      guard let d = Int(match.1[0]), let m = Int(match.1[1]), let y = Int(match.1[2])
      else { continue }
      let year = match.1[2].count == 2 ? 2000 + y : y
      if let c = valid(year: year, month: m, day: d) { found.append((match.0, c)) }
    }
    for match in matches(named, in: s) {
      guard let d = Int(match.1[0]), let m = months.firstIndex(of: match.1[1]),
        let y = Int(match.1[2])
      else { continue }
      if let c = valid(year: y, month: m + 1, day: d) { found.append((match.0, c)) }
    }
    return found.sorted { $0.0 < $1.0 }.map(\.1)
  }

  /// The first period in the quote: weeks are 7 days, months are calendar months.
  static func period(in quote: String) -> DateComponents? {
    firstPeriod(in: QuoteNormaliser.normalise(quote))?.period
  }

  /// Where that first period stands (UTF-16), for a string that is already normalised.
  static func periodRange(inNormalised s: String) -> NSRange? { firstPeriod(in: s)?.range }

  /// Where every period stands (UTF-16), for a string that is already normalised.
  static func periodRanges(inNormalised s: String) -> [NSRange] {
    matches(period, in: s).map { NSRange(location: $0.0, length: $0.2) }
  }

  private static func firstPeriod(in s: String) -> (period: DateComponents, range: NSRange)? {
    for match in matches(period, in: s) {
      let range = NSRange(location: match.0, length: match.2)
      let count: Int
      if let n = Int(match.1[0]) {
        count = n
      } else if let word = numberWords.first(where: { $0.0 == match.1[0] }) {
        count = word.1
      } else {
        continue
      }
      switch match.1[1] {
      case "dag", "dager", "dagar": return (DateComponents(day: count), range)
      case "uke", "uker", "veke", "veker":
        let days = count.multipliedReportingOverflow(by: 7)
        return days.overflow ? nil : (DateComponents(day: days.partialValue), range)
      default: return (DateComponents(month: count), range)
      }
    }
    return nil
  }

  /// `date + period`; a month period clamps to the last day of the month.
  static func adding(_ period: DateComponents, to date: DateComponents) -> DateComponents {
    let cal = calendar
    guard let start = cal.date(from: date), let end = cal.date(byAdding: period, to: start)
    else { return date }
    return cal.dateComponents([.year, .month, .day], from: end)
  }

  /// True when both carry the same year, month and day. Every other field (calendar,
  /// time zone, era, hour, …) is ignored: `DateComponents ==` compares them too, so two
  /// equal days built different ways could differ (review T10a). Missing fields never match.
  static func sameDay(_ a: DateComponents, _ b: DateComponents) -> Bool {
    guard let year = a.year, let month = a.month, let day = a.day else { return false }
    return b.year == year && b.month == month && b.day == day
  }

  /// True when `a` is an earlier day than `b`. Missing fields never match.
  static func isBefore(_ a: DateComponents, _ b: DateComponents) -> Bool {
    guard let y = a.year, let m = a.month, let d = a.day,
      let year = b.year, let month = b.month, let day = b.day
    else { return false }
    return (y, m, d) < (year, month, day)
  }

  /// True when `dates` holds a date on the same day as `date` (see `sameDay`).
  static func contains(_ dates: [DateComponents], _ date: DateComponents) -> Bool {
    dates.contains { sameDay($0, date) }
  }

  /// Parses `YYYY-MM-DD`.
  static func components(iso: String) -> DateComponents? {
    let parts = iso.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
      let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2])
    else { return nil }
    return valid(year: y, month: m, day: d)
  }

  private static func valid(year: Int, month: Int, day: Int) -> DateComponents? {
    let c = DateComponents(year: year, month: month, day: day)
    let cal = calendar
    guard let date = cal.date(from: c) else { return nil }
    let back = cal.dateComponents([.year, .month, .day], from: date)
    return back.year == year && back.month == month && back.day == day ? c : nil
  }

  private static func matches(_ re: NSRegularExpression, in s: String) -> [(Int, [String], Int)] {
    let ns = s as NSString
    return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { m in
      (
        m.range.location,
        (1..<m.numberOfRanges).map { ns.substring(with: m.range(at: $0)) },
        m.range.length
      )
    }
  }
}
