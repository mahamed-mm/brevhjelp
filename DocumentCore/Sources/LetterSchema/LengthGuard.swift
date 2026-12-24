import Foundation
import Redaction

/// Ruling P200: a number of days, weeks or months in the AI's own texts must stand in the letter
/// with the same number and unit. Any other makes the whole answer low confidence, as a date
/// without proof does (`DateGuard`). "14 dager" and "2 uker" are not made one. Runs after
/// `QuoteGuard`, whose removals it depends on.
public enum LengthGuard {
  public static func apply(to e: LetterExplanation, text: RedactedText) -> LetterExplanation {
    let somali = ([e.summarySo] + e.whatToDo.map(\.textSo))
      .flatMap { WrittenLengths.find(in: $0, isSomali: true) }
    let items = e.whatToDo.flatMap { [$0.textNbEasy, $0.textEn] }
    let others = ([e.summaryNbEasy, e.summaryEn] + items)
      .flatMap { WrittenLengths.find(in: $0) }
    if somali.isEmpty && others.isEmpty { return e }

    var lengths: Set<WrittenLengths.Length> = []
    /// "Hver 14. dag" says how often, and proves no limit of 14 days.
    var intervals: Set<WrittenLengths.Length> = []
    for found in WrittenLengths.find(in: text.value) {
      var length = found.length
      if found.isInterval { intervals.insert(length) } else { lengths.insert(length) }
      // "10 virkedager" retold as "10 days" is shorter, never longer.
      length.isWorkingDays = false
      if found.isInterval { intervals.insert(length) } else { lengths.insert(length) }
    }
    let isProven =
      others.allSatisfy {
        $0.isProofOnly || lengths.contains($0.length)
          || ($0.isInterval && intervals.contains($0.length))
      }
      // The Somali words for "every" are not known here, so both kinds prove a Somali length.
      && somali.allSatisfy {
        $0.isProofOnly || lengths.contains($0.length) || intervals.contains($0.length)
      }
    return isProven ? e : e.withUnprovenText()
  }
}

/// Finds the numbers of days, weeks and months that a text names, in Norwegian and English, and
/// in Somali with digits. Hours and years are not read. A letter that names its length in a way
/// not listed here proves nothing, so a right explanation of it is lost: the reader is then sent
/// to the letter, while a wrong length let through can cost them a right.
enum WrittenLengths {
  enum Unit {
    case day, week, month
  }
  struct Length: Hashable {
    var count: Double
    var unit: Unit
    var isWorkingDays = false
  }
  struct Found {
    var length: Length
    /// "Hver 14. dag", "every 14 days"
    var isInterval = false
    /// Too vague to be checked, and proof in a letter: "a day" as some day, "every second week".
    var isProofOnly = false
  }

  static func find(in text: String, isSomali: Bool = false) -> [Found] {
    let s = QuoteNormaliser.normalise(text)
    return (isSomali ? [norwegian, english, somali] : [norwegian, english])
      .flatMap { $0.find(in: s) }
  }

  // MARK: Words

  private static let norwegian = Language(
    words: compounds(
      [
        "en": 1, "ei": 1, "ein": 1, "én": 1, "éi": 1, "éin": 1, "et": 1, "ett": 1, "eitt": 1,
        "to": 2, "tre": 3, "fire": 4, "fem": 5, "seks": 6, "sju": 7, "syv": 7, "åtte": 8, "ni": 9,
        "ti": 10, "elleve": 11, "tolv": 12, "tretten": 13, "fjorten": 14, "femten": 15,
        "seksten": 16, "sytten": 17, "atten": 18, "nitten": 19,
      ],
      tens: [
        "tjue": 20, "tyve": 20, "tretti": 30, "førti": 40, "femti": 50, "seksti": 60, "sytti": 70,
        "åtti": 80, "nitti": 90,
      ], joinedBy: [""]),
    articles: ["en", "ei", "ein"],
    ordinals: [
      "annenhver": 2, "annankvar": 2, "annakvar": 2, "annen": 2, "andre": 2, "annan": 2,
      "anna": 2, "tredje": 3, "fjerde": 4, "sjette": 6, "fjortende": 14, "fjortande": 14,
    ],
    connectors: "til|eller|og",
    fillers: "hele|hel|heile|heil|fulle|full|nye|ekstra|første|fyrste|siste|neste",
    units: #"(?:virke|arbeids|yrkes|bank|kalender|hver)?dag(?:er|ar|en|ene|ane|[ea]rs\p{L}*|s)?"#
      + #"|døgn(?:et|ene|a)?|(?:uk|vek)(?:e|en|a|er|ene|ane|es|[ea]rs\p{L}*)"#
      + #"|mån[ea]d(?:er|ar|en|ene|ane|[ea]rs\p{L}*|s)?|mnd"#)

  private static let english = Language(
    words: compounds(
      [
        "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14,
        "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19,
      ],
      tens: [
        "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70,
        "eighty": 80, "ninety": 90,
      ], joinedBy: ["-", " "]),
    articles: ["a", "an"],
    ordinals: ["other": 2, "second": 2, "third": 3, "fourth": 4, "sixth": 6, "fourteenth": 14],
    connectors: "to|or|and",
    fillers: "calendar|working|business|banking|full|whole|more|extra|additional|consecutive",
    units: "days?|weeks?|months?")

  /// Digits only: the words for numbers, for "every" and between two numbers wait for the founder.
  /// Read only in a Somali text, because "1 bil" is one car in Norwegian.
  private static let somali = Language(units: "toddobaad|maalmood|maalin|bilood|bil")

  /// `words` and the tens, alone and with a number below ten: "tjueen", "twenty-one".
  private static func compounds(
    _ words: [String: Double], tens: [String: Double], joinedBy signs: [String]
  ) -> [String: Double] {
    var all = words.merging(tens) { $1 }
    for (ten, value) in tens {
      for (word, unit) in words where unit < 10 {
        for sign in signs { all[ten + sign + word] = value + unit }
      }
    }
    return all
  }
}

private struct Language {
  private let words: [String: Double]
  private let articles: Set<String>
  private let ordinals: [String: Double]
  private let pattern: NSRegularExpression

  init(
    words: [String: Double] = [:], articles: Set<String> = [], ordinals: [String: Double] = [:],
    connectors: String = "(?!)", fillers: String = "(?!)", units: String
  ) {
    self.words = words.merging(articles.map { ($0, 1) }) { $1 }
    self.articles = articles
    self.ordinals = ordinals
    let dash = #"[-\u2010\u2011]"#
    func either(_ digits: String, _ words: some Collection<String>) -> String {
      ([digits] + words.sorted { ($1.count, $0) < ($0.count, $1) }).joined(separator: "|")
    }
    // The patterns are literals fixed at build time.
    pattern = try! NSRegularExpression(
      pattern: #"(?<![\p{L}\p{N}])(?<![\p{N}][.,/:])"#
        // "3 til 6 uker": the unit counts for both.
        + "(?:(?<first>\(either("[0-9]{1,3}", words.keys))) ?(?:\(dash)|\(connectors)) ?)?"
        + "(?<number>"
        + either(
          "[0-9]{1,4}(?:[.,][0-9]{1,2})?", Set(self.words.keys).union(ordinals.keys))
        + ")"
        + #"(?<ending>\.|st|nd|rd|th)?"#
        // "3 (tre) uker", "**6** weeks", "14-dagers"
        + "(?<gap>[)*]*(?: ?\(dash) ?| )?)"
        + "(?<fillers>(?:(?:\(fillers))[ -]){0,2})"
        + #"(?<unit>\#(units))(?![\p{L}\p{N}])"#)
  }

  /// `text` must be normalised.
  func find(in text: String) -> [WrittenLengths.Found] {
    let s = text as NSString
    return pattern.matches(in: text, range: NSRange(location: 0, length: s.length))
      .flatMap { read($0, in: s) }
  }

  private func read(_ match: NSTextCheckingResult, in s: NSString) -> [WrittenLengths.Found] {
    func part(_ name: String) -> String {
      let range = match.range(withName: name)
      return range.location == NSNotFound ? "" : s.substring(with: range)
    }
    let number = part("number")
    let unit = part("unit")
    let isWord = words[number] != nil || ordinals[number] != nil
    // Only "seksukersfrist" joins a word and its unit.
    if isWord, part("gap").isEmpty, !unit.contains("rs") { return [] }
    guard let count = value(number) else { return [] }

    let before = wordBefore(match.range.location, in: s)
    var found = WrittenLengths.Found(
      length: WrittenLengths.Length(
        count: count, unit: Self.kind(of: unit),
        isWorkingDays: Self.workingDays.contains { unit.hasPrefix($0) }
          || Self.workingWords.contains { part("fillers").contains($0) }))
    found.isInterval = before.map(Self.every.contains) ?? false
    if ordinals[number] != nil {
      if number.hasSuffix("hver") || number.hasSuffix("kvar") { found.isInterval = true }
      found.isProofOnly = true
    }
    // "The 14th day" and "14. dag" name one day.
    if found.isProofOnly || !part("ending").isEmpty, !found.isInterval { return [] }
    if articles.contains(number) {
      // "2 000 kroner a month", "twice a week"
      if let before, before.last?.isNumber == true || Self.rates.contains(before) { return [] }
      // "Agree on a day"
      if found.length.unit == .day, !(before.map(Self.spans.contains) ?? false) {
        found.isProofOnly = true
      }
    }
    guard let first = value(part("first")) else { return [found] }
    var other = found
    other.length.count = first
    return [other, found]
  }

  private func value(_ s: String) -> Double? {
    words[s] ?? ordinals[s] ?? Double(s.replacing(",", with: "."))
  }

  private static func kind(of unit: String) -> WrittenLengths.Unit {
    if ["uk", "vek", "week", "toddobaad"].contains(where: unit.hasPrefix) { return .week }
    return ["mån", "mnd", "month", "bil"].contains(where: unit.hasPrefix) ? .month : .day
  }

  /// The word that stands before `end` with only a space, a bracket or a star between them.
  private func wordBefore(_ end: Int, in s: NSString) -> String? {
    // Longer than any of the words looked for.
    let start = max(0, end - 16)
    var head = s.substring(with: NSRange(location: start, length: end - start))[...]
    while let last = head.last, "(* ".contains(last) { head.removeLast() }
    if head.last == ")" { head.removeLast() }
    guard let last = head.last, last.isLetter || last.isNumber else { return nil }
    return head.split { !$0.isLetter && !$0.isNumber }.last.map(String.init)
  }

  private static let every: Set<String> = ["hver", "hvert", "kvar", "kvart", "every", "each"]
  /// Before "a", these say how often or how much, not how long.
  private static let rates: Set<String> = [
    "kroner", "krone", "kr", "nok", "gang", "ganger", "gong", "gonger", "once", "twice", "time",
    "times", "timer", "hour", "hours", "dag", "dager", "dagar", "day", "days", "week", "weeks",
  ]
  /// Before "a day", these say how long.
  private static let spans: Set<String> = [
    "within", "in", "than", "least", "most", "is", "innen", "innan", "enn", "minst", "er", "i",
  ]
  private static let workingDays = ["virke", "arbeids", "yrkes", "bank", "hver"]
  private static let workingWords = ["working", "business", "banking"]
}
