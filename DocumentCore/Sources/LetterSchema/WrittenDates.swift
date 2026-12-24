import Foundation

/// Finds the dates that a text names, in Norwegian, English and Somali. Used on the AI's texts,
/// where every date must be found, and on the letter, where only a real one may count as proof.
/// Unlike `NorwegianDates`, which reads one quote for an exact match, this errs towards finding.
///
/// Linear: every token is read once, and each month or numeric date looks a fixed number of
/// atoms to each side. A list of days is walked once, because it ends at the date before it.
enum WrittenDates {
  /// How surely the characters are a date. "09.10" can be a time and "3/4" a fraction.
  enum Standing: Int, Comparable {
    /// A time, an amount or a section. Kept because the same digits may stand elsewhere
    /// without the word that explains them.
    case notADate
    case possible
    case certain

    static func < (a: Standing, b: Standing) -> Bool { a.rawValue < b.rawValue }
  }

  struct Year: Hashable {
    var value: Int
    /// Written with two digits: `value` is then 0–99.
    var isShort = false
    /// Taken from the date it is listed with, as in "1. og 15. januar 2027".
    var isInherited = false
  }

  struct Found: Hashable {
    /// Nil for a month without a day. Not checked against the length of the month.
    var day: Int?
    var month: Int
    var year: Year?
    var standing: Standing
    /// Named as a time limit: "innen 23. januar", "the deadline is 23 January".
    var isTimeLimit = false
    /// Stands below or behind several labels of which one names a time limit, and it is not clear
    /// which label is its own: no time limit, but the text has one.
    var isUntied = false
  }

  /// In a Somali text "mar" ("time") and "dis" ("build") are a month only with a year (P202).
  static func find(in text: String, isSomali: Bool = false) -> [Found] {
    var finder = Finder(atoms: Atom.read(Token.read(text)), isSomali: isSomali)
    finder.run()
    return finder.found.map(\.date)
  }
}

// MARK: - Tokens

private struct Token {
  enum Kind {
    case number(value: Int, digits: Int)
    case word(String)
    case sign(Unicode.Scalar)
  }
  var kind: Kind
  /// White space stands before it.
  var isApart: Bool
  /// A line break stands before it.
  var startsLine: Bool
  var isCapital = false

  private static let longestWord = 40

  static func read(_ text: String) -> [Token] {
    var tokens: [Token] = []
    var word = String.UnicodeScalarView()
    var letters = 0
    var isCapital = false
    var number: (value: Int, digits: Int)?
    var isApart = true
    var startsLine = false
    var pending = (isApart: true, startsLine: false)

    func close() {
      if let (value, digits) = number {
        tokens.append(
          Token(
            kind: .number(value: value, digits: digits), isApart: pending.isApart,
            startsLine: pending.startsLine))
      } else if !word.isEmpty {
        tokens.append(
          Token(
            kind: .word(String(word)), isApart: pending.isApart, startsLine: pending.startsLine,
            isCapital: isCapital))
      }
      number = nil
      word = String.UnicodeScalarView()
      letters = 0
    }
    func open() {
      pending = (isApart, startsLine)
      isApart = false
      startsLine = false
    }

    for scalar in text.precomposedStringWithCanonicalMapping.unicodeScalars {
      let properties = scalar.properties
      if properties.isWhitespace {
        close()
        isApart = true
        if ["\n", "\r", "\u{2028}", "\u{2029}"].contains(scalar) { startsLine = true }
        continue
      }
      switch properties.generalCategory {
      case .format:
        // Soft hyphens, zero-width characters and direction marks are not seen by the reader.
        continue
      case .decimalNumber:
        let digit = Int(properties.numericValue ?? 0)
        if let (value, digits) = number {
          // Only numbers of up to four digits matter; a longer one must not overflow.
          number = (digits < 4 ? value * 10 + digit : value, digits + 1)
        } else {
          close()
          open()
          number = (digit, 1)
        }
      case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
        .nonspacingMark, .spacingMark, .enclosingMark:
        if number != nil { close() }
        if letters == 0 {
          open()
          isCapital = properties.isUppercase
        }
        letters += 1
        // Far longer than any word looked for; growing one without end is not linear.
        if letters <= longestWord {
          word.append(contentsOf: properties.lowercaseMapping.unicodeScalars)
        }
      default:
        close()
        open()
        tokens.append(
          Token(
            kind: .sign(unified(scalar, properties.generalCategory)), isApart: pending.isApart,
            startsLine: pending.startsLine))
      }
    }
    close()
    return tokens
  }

  private static func unified(
    _ sign: Unicode.Scalar, _ category: Unicode.GeneralCategory
  ) -> Unicode.Scalar {
    if category == .dashPunctuation || sign == "\u{2212}" { return "-" }
    if ["\u{2018}", "\u{2019}", "\u{02BC}", "\u{00B4}", "`"].contains(sign) { return "'" }
    return sign
  }
}

// MARK: - Atoms

/// A token, or several that belong together: "23-ka", "labaatan iyo saddexda", "23.01.2027".
private struct Atom {
  enum Kind {
    case word(String)
    case sign(Unicode.Scalar)
    case number(value: Int, digits: Int)
    /// 1–31. Marked: with a full stop or an ending, or spelled out.
    case day(Int, isMarked: Bool, isSpelled: Bool)
    case month(MonthName)
    case year(Int)
    case numeric(WrittenDates.Found, NumericForm)
    /// "09.00" or "15.30": digits like a day and a month that cannot be a date.
    case clock
  }
  enum NumericForm {
    case complete
    /// "23.01" or "23/1".
    case dayAndMonth
    /// "10:05" or "7,5": the same digits as "10.05" and "7.5", and never a date.
    case otherNotation
  }
  var kind: Kind
  var isApart: Bool
  var startsLine: Bool
  var isCapital: Bool

  static func read(_ tokens: [Token]) -> [Atom] {
    var reader = AtomReader(tokens: tokens)
    return reader.read()
  }
}

private struct AtomReader {
  let tokens: [Token]
  private var months: [String: MonthName?] = [:]

  init(tokens: [Token]) { self.tokens = tokens }

  mutating func read() -> [Atom] {
    var atoms: [Atom] = []
    atoms.reserveCapacity(tokens.count)
    var i = 0
    while i < tokens.count {
      let (kind, next) = atom(at: i)
      atoms.append(
        Atom(
          kind: kind, isApart: tokens[i].isApart, startsLine: tokens[i].startsLine,
          isCapital: tokens[i].isCapital))
      i = next
    }
    return atoms
  }

  private mutating func atom(at i: Int) -> (Atom.Kind, Int) {
    switch tokens[i].kind {
    case .sign(let sign):
      return (.sign(sign), i + 1)
    case .word(let word):
      if word == "bisha" || word == "bishii", let (month, next) = numberedMonth(at: i + 1) {
        return (.month(MonthName(numbered: month)), next)
      }
      if let (day, next) = SpelledDay.read(tokens.word, at: i) {
        return (.day(day, isMarked: true, isSpelled: true), next)
      }
      if let known = months[word] {
        return (known.map { .month($0) } ?? .word(word), i + 1)
      }
      let name = MonthName(word)
      months[word] = .some(name)
      return (name.map { .month($0) } ?? .word(word), i + 1)
    case .number(let value, let digits):
      if let numeric = numeric(at: i) { return numeric }
      if digits == 4, Vocabulary.years.contains(value) {
        return (.year(value), ending(after: i) ?? i + 1)
      }
      if digits <= 2, (1...31).contains(value) {
        if let next = ending(after: i) {
          return (.day(value, isMarked: true, isSpelled: false), next)
        }
        if tokens.sign(i + 1) == ".", !tokens[i + 1].isApart {
          return (.day(value, isMarked: true, isSpelled: false), i + 2)
        }
        return (.day(value, isMarked: false, isSpelled: false), i + 1)
      }
      return (.number(value: value, digits: digits), i + 1)
    }
  }

  /// The index after an ending such as "rd", "-ka" or "'da" that is joined to number `i`.
  private func ending(after i: Int) -> Int? {
    var j = i + 1
    if let sign = tokens.sign(j), sign == "-" || sign == "'", !tokens[j].isApart { j += 1 }
    guard let word = tokens.word(j), !tokens[j].isApart, Vocabulary.dayEndings.contains(word)
    else { return nil }
    return j + 1
  }

  /// "bisha koowaad" or "bisha 1-aad": Somali also counts the months.
  private func numberedMonth(at i: Int) -> (Int, Int)? {
    if let (value, _) = tokens.number(i), (1...12).contains(value), let next = ending(after: i),
      tokens.word(next - 1) == "aad"
    {
      return (value, next)
    }
    guard let first = tokens.word(i) else { return nil }
    if tokens.word(i + 1) == "iyo", tokens.word(i + 2) == "tobnaad" {
      return SpelledDay.somali[first].flatMap { $0 <= 2 ? ($0 + 10, i + 3) : nil }
    }
    return Vocabulary.somaliOrdinals[first].map { ($0, i + 1) }
  }

  private func numeric(at i: Int) -> (Atom.Kind, Int)? {
    guard let a = tokens.number(i), a.digits <= 4 else { return nil }
    // "22 01 2027", as in the boxes of a form.
    if a.digits == 2, let b = tokens.number(i + 1), b.digits == 2,
      let c = tokens.number(i + 2), c.digits == 4, Vocabulary.years.contains(c.value),
      (1...31).contains(a.value), (1...12).contains(b.value),
      tokens.number(i - 1) == nil, tokens.number(i + 3) == nil
    {
      return date(a.value, b.value, WrittenDates.Year(value: c.value), .possible, i + 3)
    }
    guard let first = tokens.sign(i + 1), let b = tokens.number(i + 2) else { return nil }
    let isJoined = !tokens[i + 1].isApart && !tokens[i + 2].isApart
    if first == ":" || first == "," {
      guard isJoined, a.digits <= 2, b.digits <= 2, (1...31).contains(a.value),
        (1...12).contains(b.value)
      else { return first == ":" && isJoined ? (.clock, i + 3) : nil }
      let found = WrittenDates.Found(
        day: a.value, month: b.value, year: nil, standing: .notADate)
      return (.numeric(found, .otherNotation), i + 3)
    }
    guard [".", "/", "-"].contains(first), b.digits <= 4 else { return nil }
    let followsNumber = continuesNumber(before: i)

    if let second = tokens.sign(i + 3), let c = tokens.number(i + 4),
      [".", "/", "-"].contains(second)
    {
      let isJoinedOn = isJoined && !tokens[i + 3].isApart && !tokens[i + 4].isApart
      if a.digits == 4, b.digits <= 2, c.digits <= 2, isJoinedOn, first == second,
        Vocabulary.years.contains(a.value)
      {
        let isReference = isTail(i, after: first) || hasLabel(i)
        return date(
          c.value, b.value, WrittenDates.Year(value: a.value),
          isReference ? .possible : .certain, i + 5)
      }
      if a.digits <= 2, b.digits <= 2, c.digits == 4,
        isJoinedOn || Vocabulary.years.contains(c.value)
      {
        let isReference =
          followsNumber || isTail(i, after: first) || hasLabel(i)
        return date(
          a.value, b.value, WrittenDates.Year(value: c.value),
          isReference ? .possible : .certain, i + 5)
      }
      if a.digits <= 2, b.digits <= 2, c.digits == 2, !followsNumber,
        !continuesNumber(after: i + 4), first == second || (second == "-" && isJoinedOn),
        isJoinedOn || first == ".", (1...31).contains(a.value), (1...12).contains(b.value)
      {
        let isReference = isTail(i, after: first) || hasLabel(i)
        return date(
          a.value, b.value, WrittenDates.Year(value: c.value, isShort: true),
          isReference ? .possible : .certain, i + 5)
      }
    }

    if let spaced = spacedDayAndMonth(at: i, a, first, b) { return spaced }
    guard isJoined, !followsNumber, !continuesNumber(after: i + 2) else { return nil }
    if first == "-", a.digits == 4, b.digits == 2, (1...12).contains(b.value),
      Vocabulary.years.contains(a.value)
    {
      return month(b.value, a.value, i + 3)
    }
    if a.digits <= 2, b.digits == 4, (1...12).contains(a.value),
      Vocabulary.years.contains(b.value)
    {
      return month(a.value, b.value, i + 3)
    }
    guard first != "-", a.digits <= 2, b.digits <= 2 else { return nil }
    guard (1...31).contains(a.value), (1...12).contains(b.value) else {
      return first == "." && b.digits == 2 && a.value <= 24 ? (.clock, i + 3) : nil
    }
    // "23.1.": the full stop belongs to it, unless the sentence ends; both read the same.
    let end = tokens.sign(i + 3) == "." && !tokens[i + 3].isApart ? i + 4 : i + 3
    var year: WrittenDates.Year?
    var next = end
    if let c = tokens.number(end), c.digits == 4, Vocabulary.years.contains(c.value),
      !Vocabulary.isAmount(after: end, in: tokens)
    {
      year = WrittenDates.Year(value: c.value)
      next = end + 1
    }
    let found = WrittenDates.Found(
      day: a.value, month: b.value, year: year,
      standing: year != nil ? .certain : standing(of: i, end: end))
    return (.numeric(found, year != nil ? .complete : .dayAndMonth), next)
  }

  /// "24. 01." and "24/ 1" behind a date word. Elsewhere "24. 10" begins with a day of its own.
  private func spacedDayAndMonth(
    at i: Int, _ a: (value: Int, digits: Int), _ sign: Unicode.Scalar,
    _ b: (value: Int, digits: Int)
  ) -> (Atom.Kind, Int)? {
    guard !tokens[i + 1].isApart, tokens[i + 2].isApart, sign != "-", a.digits <= 2,
      b.digits == 2 || (b.digits == 1 && sign == "/"), (1...31).contains(a.value),
      (1...12).contains(b.value), isAfterDateWord(i), !continuesNumber(after: i + 2)
    else { return nil }
    if let word = tokens.word(i + 3), !Vocabulary.clockBefore.contains(word) { return nil }
    if tokens.number(i + 3) != nil { return nil }
    let found = WrittenDates.Found(day: a.value, month: b.value, year: nil, standing: .certain)
    return (.numeric(found, .dayAndMonth), i + 3)
  }

  /// "frist 23.01", "fristen er 23.01"
  private func isAfterDateWord(_ i: Int) -> Bool {
    if hasBefore(i, Vocabulary.dateBefore) { return true }
    guard let word = tokens.word(i - 1), Vocabulary.verbs.contains(word) else { return false }
    return tokens.word(i - 2).map(Vocabulary.dateBefore.contains) ?? false
  }

  /// "23.01" is only a date for certain when a word beside it says so, or when no clock shows it.
  private func standing(of i: Int, end: Int) -> WrittenDates.Standing {
    let isFraction = tokens.sign(i + 1) == "/"
    if hasBefore(i, Vocabulary.clockBefore) || hasBefore(i, Vocabulary.sections)
      || hasBefore(i, Vocabulary.money) || Vocabulary.isAmount(after: end - 1, in: tokens)
      || isClockAfter(end)
    {
      return .notADate
    }
    guard let a = tokens.number(i), let b = tokens.number(i + 2) else { return .possible }
    if isFraction && a.value == 24 && b.value == 7 { return .notADate }
    if isAfterDateWord(i) { return .certain }
    if let word = tokens.word(end), Vocabulary.clockBefore.contains(word) { return .certain }
    return !isFraction && a.value > 24 && b.digits == 2 ? .certain : .possible
  }

  private func isClockAfter(_ i: Int) -> Bool {
    guard let word = tokens.word(i) else { return false }
    if Vocabulary.clockAfter.contains(word) { return true }
    // "a.m.", "p.m.", "o'clock"
    return ["a", "p", "o"].contains(word)
      && (tokens.sign(i + 1) == "." || tokens.sign(i + 1) == "'")
      && ["m", "clock"].contains(tokens.word(i + 2) ?? "")
  }

  /// The word before `i`, over one full stop or colon, is in `words`.
  private func hasBefore(_ i: Int, _ words: Set<String>) -> Bool {
    if let sign = tokens.sign(i - 1) {
      if words.contains(String(sign)) { return true }
      guard sign == "." || sign == ":" else { return false }
      return tokens.word(i - 2).map(words.contains) ?? false
    }
    return tokens.word(i - 1).map(words.contains) ?? false
  }

  /// "Saksnr. 10.12.2026". A label at the end of the line above belongs to something else on it.
  private func hasLabel(_ i: Int) -> Bool {
    !tokens[i].startsLine && hasBefore(i, Vocabulary.sections)
  }

  private func date(
    _ a: Int, _ b: Int, _ year: WrittenDates.Year, _ standing: WrittenDates.Standing, _ next: Int
  ) -> (Atom.Kind, Int) {
    // "1/23/2027" can only be read with the month first.
    let isMonthFirst = b > 12 && a <= 12
    let found = WrittenDates.Found(
      day: isMonthFirst ? b : a, month: isMonthFirst ? a : b, year: year, standing: standing)
    return (.numeric(found, .complete), next)
  }

  /// "01/2027". Case numbers look the same, so it is never proof of a month in words.
  private func month(_ month: Int, _ year: Int, _ next: Int) -> (Atom.Kind, Int) {
    let found = WrittenDates.Found(
      day: nil, month: month, year: WrittenDates.Year(value: year), standing: .possible)
    return (.numeric(found, .complete), next)
  }

  /// The number is part of a longer one, such as "1234.56.78901".
  private func continuesNumber(before i: Int) -> Bool {
    guard let sign = tokens.sign(i - 1), [".", ",", ":", "/"].contains(sign) else { return false }
    return !tokens[i].isApart && !tokens[i - 1].isApart && tokens.number(i - 2) != nil
  }

  private func continuesNumber(after i: Int) -> Bool {
    guard let sign = tokens.sign(i + 1), [".", ",", ":", "/"].contains(sign) else { return false }
    return !tokens[i + 1].isApart && tokens.number(i + 2) != nil && !tokens[i + 2].isApart
  }

  /// "SAK-2026-01-12": the digits end a case number.
  private func isTail(_ i: Int, after sign: Unicode.Scalar) -> Bool {
    sign == "-" && tokens.sign(i - 1) == "-" && !tokens[i].isApart && !tokens[i - 1].isApart
  }
}

extension [Token] {
  fileprivate func number(_ i: Int) -> (value: Int, digits: Int)? {
    guard indices.contains(i), case .number(let value, let digits) = self[i].kind else {
      return nil
    }
    return (value, digits)
  }

  fileprivate func word(_ i: Int) -> String? {
    guard indices.contains(i), case .word(let word) = self[i].kind else { return nil }
    return word
  }

  fileprivate func sign(_ i: Int) -> Unicode.Scalar? {
    guard indices.contains(i), case .sign(let sign) = self[i].kind else { return nil }
    return sign
  }
}

// MARK: - Dates

private struct Finder {
  struct Placed {
    var date: WrittenDates.Found
    /// The atoms it is made of.
    var range: Range<Int>
  }

  let atoms: [Atom]
  let isSomali: Bool
  private(set) var found: [Placed] = []
  /// Atoms before this belong to a date that was found.
  private var used = 0
  /// For each date found: the next one belongs to the same list or range.
  private var isJoinedToNext: [Bool] = []

  init(atoms: [Atom], isSomali: Bool) {
    self.atoms = atoms
    self.isSomali = isSomali
  }

  mutating func run() {
    for k in atoms.indices {
      switch atoms[k].kind {
      case .numeric(let date, let form): addNumeric(date, form, at: k)
      case .month(let name):
        let before = (count: found.count, used: used)
        addMonth(name, at: k)
        if isSomali, name.isSomaliWord, found[before.count...].allSatisfy({ $0.date.year == nil }) {
          found.removeSubrange(before.count...)
          used = before.used
        }
      default: break
      }
    }
    shareYears()
    markTimeLimits()
  }

  // MARK: Numeric

  private mutating func addNumeric(
    _ date: WrittenDates.Found, _ form: Atom.NumericForm, at k: Int
  ) {
    var date = date
    if form == .dayAndMonth, date.standing == .possible, isLinkedToClock(k) {
      date.standing = .notADate
    }
    let days = date.standing == .certain && date.day != nil ? daysListed(before: k) : []
    for (day, index, standing) in days {
      found.append(
        Placed(
          date: WrittenDates.Found(
            day: day, month: date.month, year: shared(date.year), standing: standing),
          range: index..<index + 1))
    }
    found.append(Placed(date: date, range: k..<k + 1))
    used = k + 1
  }

  /// "09.00–15.10": one end of the range is no date, so the other is none.
  private func isLinkedToClock(_ k: Int) -> Bool {
    for index in [linked(before: k)?.index, linked(after: k)?.index] {
      guard let index else { continue }
      switch atoms[index].kind {
      case .clock: return true
      case .numeric(_, .otherNotation): return true
      case .numeric:
        if index < k, let before = found.last, before.range == index..<index + 1,
          before.date.standing == .notADate
        {
          return true
        }
      default: break
      }
    }
    return false
  }

  // MARK: Named months

  private mutating func addMonth(_ name: MonthName, at k: Int) {
    if let (day, index, standing) = dayBefore(k) {
      let (year, end) = yearAfter(k, isShortened: name.isShortened)
      for (other, otherIndex, otherStanding) in daysListed(before: index) {
        found.append(
          Placed(
            date: WrittenDates.Found(
              day: other, month: name.month, year: shared(year),
              standing: min(standing, otherStanding)),
            range: otherIndex..<otherIndex + 1))
      }
      found.append(
        Placed(
          date: WrittenDates.Found(day: day, month: name.month, year: year, standing: standing),
          range: index..<end))
      used = end
      // "Item 3 January 23, 2027": the day may also be the one after the month.
      if year == nil, let after = dayAfter(k, isShortened: name.isShortened) {
        let (lateYear, lateEnd) = yearAfter(after.index, isShortened: false)
        if let lateYear {
          found.append(
            Placed(
              date: WrittenDates.Found(
                day: after.day, month: name.month, year: lateYear, standing: .possible),
              range: k..<lateEnd))
          used = lateEnd
        }
      }
      return
    }
    if let first = dayAfter(k, isShortened: name.isShortened) {
      var days = [first]
      while let next = dayListed(after: days[days.count - 1].index) { days.append(next) }
      var (year, end) = yearAfter(days[days.count - 1].index, isShortened: false)
      if year == nil { year = yearBefore(k) }
      for (n, day) in days.enumerated() {
        let isLast = n == days.count - 1
        found.append(
          Placed(
            date: WrittenDates.Found(
              day: day.day, month: name.month, year: isLast ? year : shared(year),
              standing: .certain),
            range: (n == 0 ? k : day.index)..<(isLast ? end : day.index + 1)))
      }
      used = end
      return
    }
    let (year, end) = yearAfter(k, isShortened: name.isShortened)
    guard year != nil || name.standsAlone || isMonthByItsPlace(k) else { return }
    found.append(
      Placed(
        date: WrittenDates.Found(day: nil, month: name.month, year: year, standing: .certain),
        range: k..<end))
    used = end
  }

  /// "in May", "rent for May", but not "what it is for may be unclear".
  private func isMonthByItsPlace(_ k: Int) -> Bool {
    guard let word = word(k - 1) else { return false }
    return Vocabulary.monthBefore.contains(word)
      || (atoms[k].isCapital && Vocabulary.capitalMonthBefore.contains(word))
  }

  private typealias Day = (day: Int, index: Int, standing: WrittenDates.Standing)

  /// "23. januar", "23rd of January", "23-ka bisha Janaayo", "23-Jan".
  private func dayBefore(_ k: Int) -> Day? {
    var j = k - 1
    var isLoose = false
    var needsMark = false
    var isInMonth = false
    var startsLine = atoms[k].startsLine
    while j >= used, k - j <= 5 {
      switch atoms[j].kind {
      case .day(let day, let isMarked, let isSpelled):
        if needsMark && !isMarked { return nil }
        // "The first may be paid later."
        if isSpelled, j == k - 1, isAlsoAWord(k) { return nil }
        // "Betal den første i august", "qaybta labaad Sebtembar 24": part payments.
        if isSpelled, day <= 2, isInMonth { return nil }
        if isSpelled, word(j - 1).map(Vocabulary.parts.contains) == true { return nil }
        // "uke 3 januar", "page 2 — January"
        if !isMarked, isPreceded(j, by: Vocabulary.sections) { return nil }
        if startsLine && !isMarked { isLoose = true }
        return (day, j, isLoose ? .possible : .certain)
      case .sign(let sign) where [".", ",", "-", "/", "("].contains(sign):
        let isSpaced = atoms[j].isApart || atoms[j + 1].isApart
        if sign == "," || (sign == "-" && isSpaced) { isLoose = true }
      case .word(let word) where ["day", "dag", "dagen"].contains(word):
        needsMark = false
      case .word(let word) where ["i", "in"].contains(word):
        needsMark = !["day", "dag", "dagen"].contains(self.word(j - 1) ?? "")
        isInMonth = needsMark
      case .word(let word) where Vocabulary.betweenDayAndMonth.contains(word):
        break
      default:
        return nil
      }
      startsLine = startsLine || atoms[j].startsLine
      j -= 1
    }
    return nil
  }

  /// "may" and the like, without a year that makes it a month.
  private func isAlsoAWord(_ k: Int) -> Bool {
    guard case .month(let name) = atoms[k].kind, !name.isShortened, !name.standsAlone else {
      return false
    }
    return yearAfter(k, isShortened: false).0 == nil
  }

  /// "January 23", "Janaayo 23-keeda", "January the 23rd".
  private func dayAfter(_ k: Int, isShortened: Bool) -> Day? {
    var j = k + 1
    var hasArticle = false
    while j < atoms.count, j - k <= 4 {
      switch atoms[j].kind {
      case .day(let day, let isMarked, let isSpelled):
        guard isDay(j) else { return nil }
        if isSpelled && !hasArticle && word(j + 1) != nil { return nil }
        // "i januar 15. februar" or "Janaayo 15 Febraayo 3"
        if let next = monthAfter(j) {
          guard next == j + 1, !isMarked || isSpelled, case .day? = atom(j + 2)?.kind
          else { return nil }
        }
        return (day, j, .certain)
      case .sign(let sign) where sign == "." && isShortened:
        break
      case .sign("-") where !atoms[j].isApart && atom(j + 1)?.isApart == false:
        break
      case .word(let word) where Vocabulary.betweenMonthAndDay.contains(word):
        hasArticle = true
      default:
        return nil
      }
      j += 1
    }
    return nil
  }

  /// The month that day `j` stands before, as in "15. januar" and "15-ka bisha Janaayo".
  private func monthAfter(_ j: Int) -> Int? {
    var next = j + 1
    while let word = word(next), next <= j + 3, Vocabulary.betweenDayAndMonth.contains(word) {
      next += 1
    }
    if case .month? = atom(next)?.kind { return next }
    return nil
  }

  /// Digits of a longer number or a reference: "12 34 56 78", "TEST-01".
  private func isPartOfNumber(_ j: Int) -> Bool {
    guard let before = atom(j - 1) else { return false }
    switch before.kind {
    case .number, .day(_, isMarked: false, isSpelled: false), .year, .numeric, .clock: return true
    case .sign("-"):
      return !before.isApart && !atoms[j].isApart && word(j - 2) != nil
    default: return false
    }
  }

  /// "12,50" and "9.120": atom `j` is joined to another number that is no year.
  private func isDecimal(_ j: Int) -> Bool {
    // The full stop of "9." is part of a day.
    let isDivided = sign(j + 1) == "," || sign(j + 1) == "."
    let next = isDivided ? j + 2 : j + 1
    guard atoms.indices.contains(next), !(j + 1...next).contains(where: { atoms[$0].isApart })
    else { return false }
    switch atoms[next].kind {
    case .number, .day(_, isMarked: _, isSpelled: false): return true
    default: return false
    }
  }

  private func isSpelled(_ j: Int) -> Bool {
    if case .day(_, isMarked: _, isSpelled: true)? = atom(j)?.kind { return true }
    return false
  }

  /// Not the start of an amount, a duration or a longer number.
  private func isDay(_ j: Int) -> Bool {
    if let word = word(j + 1), Vocabulary.units.contains(word) { return false }
    if sign(j + 1) == "%" { return false }
    if case .number(_, 3)? = atom(j + 1)?.kind { return false }
    return !isDecimal(j)
  }

  /// The days listed before `k`, a day or a numeric date, that share its month: "1., 8. og 15.
  /// januar". Nearest last.
  private func daysListed(before k: Int) -> [Day] {
    var days: [Day] = []
    var current = k
    while let (index, isComma) = linked(before: current), index >= used,
      case .day(let day, let isMarked, _) = atoms[index].kind, isDay(index),
      !isPartOfNumber(index),
      // "is due August 20 and the second is due": a number and a word are no list.
      isSpelled(index) == isSpelled(current),
      !isPreceded(index, by: Vocabulary.sections),
      !isPreceded(index, by: Vocabulary.clockBefore), !isPreceded(index, by: Vocabulary.money)
    {
      days.append((day, index, isComma && !isMarked && days.isEmpty ? .possible : .certain))
      current = index
    }
    return days.reversed()
  }

  /// "January 1 and 15".
  private func dayListed(after k: Int) -> Day? {
    guard let (index, _) = linked(after: k), case .day(let day, _, _) = atoms[index].kind,
      isDay(index), isSpelled(index) == isSpelled(k)
    else { return nil }
    return monthAfter(index) == nil ? (day, index, .certain) : nil
  }

  // MARK: Years

  private func shared(_ year: WrittenDates.Year?) -> WrittenDates.Year? {
    year.map { WrittenDates.Year(value: $0.value, isShort: $0.isShort, isInherited: true) }
  }

  /// The year after atom `k`, and the index after the date.
  private func yearAfter(_ k: Int, isShortened: Bool) -> (WrittenDates.Year?, Int) {
    var j = k + 1
    var isJoined = false
    while j < atoms.count, j - k <= 4 {
      switch atoms[j].kind {
      case .year(let value):
        // "15. januar 2000 kroner", but not "15. januar 2027 kr 500"
        if let word = word(j + 1), Vocabulary.money.contains(word), !isNumber(j + 2) {
          return (nil, k + 1)
        }
        return (WrittenDates.Year(value: value), j + 1)
      case .number(let value, 2),
        .day(let value, isMarked: _, isSpelled: false) where value > 9:
        // "23-Jan-27", "January '27", and "23 jan 27" where no hour is that high.
        guard !isDecimal(j) else { return (nil, k + 1) }
        let isLast = atom(j + 1).map { !isWordOrNumber($0) } ?? true
        guard isJoined ? monthAfter(j) == nil : value > 24 && isLast else { return (nil, k + 1) }
        return (WrittenDates.Year(value: value, isShort: true), j + 1)
      case .sign("'"):
        isJoined = true
      case .sign("-"), .sign("/"):
        guard !atoms[j].isApart, atom(j + 1)?.isApart == false else { return (nil, k + 1) }
        isJoined = true
      case .sign(","):
        break
      case .sign(".") where isShortened:
        break
      case .word(let word) where Vocabulary.beforeYear.contains(word):
        break
      default:
        return (nil, k + 1)
      }
      j += 1
    }
    return (nil, k + 1)
  }

  /// "2027 January 23"
  private func yearBefore(_ k: Int) -> WrittenDates.Year? {
    let j = sign(k - 1) == "-" || sign(k - 1) == "," ? k - 2 : k - 1
    guard j >= used, case .year(let value)? = atom(j)?.kind else { return nil }
    return WrittenDates.Year(value: value)
  }

  /// "1. januar til 15. februar 2027" and "15.12–15.01.2027": the first date has the year of the
  /// second, or the one before it when it would otherwise come after.
  private mutating func shareYears() {
    guard found.count > 1 else { return }
    isJoinedToNext = Array(repeating: false, count: found.count)
    var follows = false
    for n in (0..<found.count - 1).reversed() {
      let next = found[n + 1]
      let link = linkKind(from: found[n].range.upperBound, to: next.range.lowerBound)
      let isLinked = link == .real || (link == .comma && follows)
      follows = isLinked
      isJoinedToNext[n] = isLinked
      guard isLinked, found[n].date.year == nil, found[n].date.standing > .notADate,
        next.date.standing > .notADate, var year = next.date.year
      else { continue }
      let own = (found[n].date.month, found[n].date.day ?? 0)
      let other = (next.date.month, next.date.day ?? 31)
      if own > other { year.value = year.isShort ? (year.value + 99) % 100 : year.value - 1 }
      year.isInherited = true
      found[n].date.year = year
      if next.date.standing == .certain { found[n].date.standing = .certain }
    }
  }

  // MARK: Time limits

  private mutating func markTimeLimits() {
    let ties = tiesToLabelsAbove().merging(untiedOnOneLine()) { above, _ in above }
    // The date before was reached over a comma, as the last but one of "5, 12, and 19 February".
    var isInList = false
    for n in found.indices {
      if let isTied = ties[n] {
        found[n].date.isTimeLimit = isTied || isLimit(behind: found[n].range.upperBound)
        found[n].date.isUntied = !found[n].date.isTimeLimit
        isInList = false
        continue
      }
      var isListed = false
      if n > 0, found[n - 1].date.isTimeLimit, isJoinedToNext[n - 1] {
        let between = found[n - 1].range.upperBound..<found[n].range.lowerBound
        let startsNewPart = between.contains { sign($0) == "," && word($0 + 1) != nil }
        // "innen 23. januar, eller 5. februar hvis du bor i utlandet", not "…, eller 5. februar
        // stopper pengene"
        let end = found[n].range.upperBound
        let isChoice =
          between.contains { sign($0) == "," && ["eller", "or"].contains(word($0 + 1) ?? "") }
          && (endsText(end) || word(end).map(TimeLimit.conditions.contains) == true)
        // "…, and 5 February is the meeting", "… and on 5 February come to the meeting"
        isListed =
          !between.contains { word($0) == "on" } && (!startsNewPart || isInList || isChoice)
        isInList = isListed && !isChoice && between.contains { sign($0) == "," }
      } else {
        isInList = false
      }
      found[n].date.isTimeLimit =
        isListed || isLimit(before: found[n].range)
        || isLimit(behind: found[n].range.upperBound)
    }
  }

  /// "innen fredag den 23. januar", "by 5pm on 23 January", "fristen for å svare er 23. januar".
  private func isLimit(before date: Range<Int>) -> Bool {
    let start = date.lowerBound
    var j = start - 1
    while j >= 0, start - j <= 8 {
      switch atoms[j].kind {
      case .word(let word):
        if TimeLimit.before.contains(word) {
          // "1 måned før 30. juni" counts from the date; "ikke før 23. januar" is its beginning.
          return self.word(j - 1).map {
            TimeLimit.periods.contains($0)
              || (TimeLimit.negatable.contains(word) && TimeLimit.negations.contains($0)
                && !isCondition(j - 2))
          } != true
        }
        // "1 bil ka hor 30 Juun" counts from the date.
        if let phrase = TimeLimit.somali.first(where: { $0[1] == word && $0[0] == self.word(j - 1) }
        ) {
          return phrase != ["ka", "hor"]
            || self.word(j - 2).map(TimeLimit.somaliPeriods.contains) != true
        }
        if isLimitNoun(j) || isTimeLeft(j) || isArrival(j) { return true }
        if word == "til", self.word(j - 1).map(TimeLimit.upTo.contains) == true {
          return isLimitUpTo(j - 1, end: date.upperBound)
        }
        if word == "ah" && isLimitNoun(j - 1) { return true }
        if word == "than" || word == "enn" {
          return self.word(j - 1).map(TimeLimit.later.contains) ?? false
        }
        if TimeLimit.verbs.contains(word) { return hasLimitNoun(before: j) }
        let isWeekday = Vocabulary.weekdays.contains(word)
        guard
          isWeekday || TimeLimit.between.contains(word)
            || TimeLimit.somaliBetween.contains(word) || Vocabulary.clockBefore.contains(word)
            || Vocabulary.clockAfter.contains(word)
        else { return false }
        if startsLabel(j) && !isWeekday { return false }
      case .sign(":"):
        if hasLimitNoun(before: j) { return true }
      case .sign("-") where atoms[j].isApart:
        // "Deadline: - 5 February", but no list below a heading.
        guard sign(j - 1) == ":", !atoms[j].startsLine else { return hasLimitNoun(before: j) }
      case .sign(",") where endsDayOrTime(j - 1):
        break
      case .sign(let sign) where ["*", "_", "\"", "(", ")", "[", "]"].contains(sign):
        break
      case .sign(".") where word(j - 1).map(Vocabulary.clockBefore.contains) == true:
        break
      case .day, .number, .clock, .numeric:
        guard isTime(j) else { return false }
      default:
        return false
      }
      j -= 1
    }
    return false
  }

  /// "Betaler du [ikke før 23. januar]" is "if you do not pay before": a time limit (P145). Not
  /// "Penger får du ikke før", where the word before "du" has no capital letter.
  private func isCondition(_ j: Int) -> Bool {
    word(j).map(TimeLimit.persons.contains) == true && atom(j - 1)?.isCapital == true
  }

  /// "12.00", the hour of "kl. 12" and "5pm", or digits that are no date.
  private func isTime(_ j: Int) -> Bool {
    switch atom(j)?.kind {
    case .clock, .numeric(_, .otherNotation): return true
    case .numeric(let date, _): return date.standing == .notADate
    case .day, .number:
      return isPreceded(j, by: Vocabulary.clockBefore)
        || word(j + 1).map {
          Vocabulary.clockAfter.contains($0) || TimeLimit.middays.contains($0)
        } == true
    default: return false
    }
  }

  /// Before a comma: "by Friday, 5 February", "senest kl. 12.00, 5. februar".
  private func endsDayOrTime(_ j: Int) -> Bool {
    guard let word = word(j) else { return isTime(j) }
    return Vocabulary.weekdays.contains(word) || Vocabulary.clockAfter.contains(word)
      || TimeLimit.middays.contains(word)
  }

  /// "Frist", "deadline", or the end of "time limit".
  private func isLimitNoun(_ j: Int) -> Bool {
    guard let word = word(j) else { return false }
    return TimeLimit.isNoun(word)
      || (["limit", "limits"].contains(word) && self.word(j - 1) == "time")
      || (TimeLimit.somaliNouns.contains(word) && self.word(j - 1) == "kama")
      || (self.word(j - 1) == "siste" && isLastDay(j))
  }

  /// "Siste betalingsdag" and "siste dag for å svare". Not "siste dag for å bo i boligen", nor the
  /// day of a payment: "siste betalingsdag for sykepenger", "på siste betalingsdag".
  private func isLastDay(_ j: Int) -> Bool {
    switch word(j) {
    case "betalingsdag", "betalingsdagen":
      return !["var", "for", "fra", "frå"].contains(word(j + 1) ?? "") && word(j - 2) != "på"
    case "dag", "dagen":
      return word(j + 1) == "for" && word(j + 2) == "å"
        && word(j + 3).map(TimeLimit.acts.contains) == true
    default: return false
    }
  }

  /// "Beløpet må være på konto", "Svaret ditt må være hos oss". Not "Du må være hos oss", a
  /// meeting, nor "Pengene skal være på konto", a promise.
  private func isArrival(_ j: Int) -> Bool {
    switch (word(j - 1), word(j)) {
    case ("hos", "oss"), ("på", "konto"), ("på", "kontoen"): break
    default: return false
    }
    var k = j - 2
    if ["inne", "framme", "fremme"].contains(word(k) ?? "") { k -= 1 }
    guard word(k) == "være" || word(k) == "vere", word(k - 1) == "må" else { return false }
    k -= 2
    if ["din", "ditt", "dine", "deres"].contains(word(k) ?? "") { k -= 1 }
    return word(k).map(TimeLimit.sent.contains) == true
  }

  /// `j` is "fram" in "fram til": the end of a limit only in the shapes named here, because
  /// "Du får penger fram til" is none.
  private func isLimitUpTo(_ j: Int, end: Int) -> Bool {
    guard !startsLabel(j), let before = word(j - 1) else { return false }
    // "Fristen er forlenget fram til"
    if TimeLimit.verbs.contains(before) { return hasLimitNoun(before: j) }
    if before.hasSuffix("frist") {
      return !["fra", "frå", "etter", "siden", "sidan"].contains(word(j - 2) ?? "")
    }
    // "Du kan klage fram til", "kan du klage fram til"
    if TimeLimit.replies.contains(before) {
      return word(j - 2) == "kan"
        || (word(j - 3) == "kan" && ["du", "dere"].contains(word(j - 2) ?? ""))
    }
    // "Du har fram til 23. januar på å svare", not "Du har fram til 1. desember fått …" and not
    // the time the office has: "Kommunen har fram til 23. januar på å svare deg".
    let k = before == "tid" ? j - 2 : j - 1
    let isTurned = word(k - 1) == "har"
    let person = isTurned ? k : k - 1
    guard isTurned || word(k) == "har", ["du", "dere"].contains(word(person) ?? "") else {
      return false
    }
    if isTimeToAct(end) { return true }
    // "Du beholder plassen du har fram til 31. juli."
    return !isTurned && endsText(end)
      && (atoms[person].isCapital || ["at", "og", "så"].contains(word(person - 1) ?? ""))
  }

  /// The sentence or the text ends at `j`.
  private func endsText(_ j: Int) -> Bool {
    atom(j) == nil || sign(j) == "." || sign(j) == "!"
  }

  /// "[23. januar kl. 12.00] på deg til å svare", "med å svare"
  private func isTimeToAct(_ end: Int) -> Bool {
    var j = end
    if word(j).map(Vocabulary.clockBefore.contains) == true {
      j += sign(j + 1) == "." ? 2 : 1
      if isNumber(j) { j += 1 }
    }
    guard let first = word(j), let second = word(j + 1) else { return false }
    return (["på", "med", "til", "for"].contains(first) && second == "å")
      || (first == "på" && ["deg", "dere"].contains(second))
  }

  /// "You have until", "du har til", "du har tid til": without "have" it is no time limit.
  private func isTimeLeft(_ j: Int) -> Bool {
    guard let word = word(j), ["until", "til"].contains(word), let before = self.word(j - 1)
    else { return false }
    return TimeLimit.having.contains(before)
      || (before == "tid" && self.word(j - 2).map(TimeLimit.having.contains) == true)
  }

  /// A word with a capital letter that begins a line: a label or a sentence of its own.
  private func startsLabel(_ j: Int) -> Bool { atoms[j].startsLine && atoms[j].isCapital }

  /// "Fristen for å sende papirene [er]": the noun in the same part of the sentence.
  private func hasLimitNoun(before end: Int) -> Bool {
    var j = end - 1
    while let word = word(j), TimeLimit.verbs.contains(word), !startsLabel(j) { j -= 1 }
    let first = j
    while j >= 0, first - j < 10 {
      switch atoms[j].kind {
      case .word(let word):
        if isLimitNoun(j) { return true }
        if TimeLimit.endings.contains(word) || startsLabel(j) { return false }
      case .sign(let sign) where [".", ",", ";", ":", "!", "?"].contains(sign): return false
      case .month, .numeric: return false
      default: break
      }
      j -= 1
    }
    return false
  }

  /// "23 January at the latest", "23. januar er siste frist". Not "… was due": what is due
  /// has its date after the word.
  private func isLimit(behind end: Int) -> Bool {
    if (TimeLimit.behind + TimeLimit.somali).contains(where: { phrase in
      phrase.indices.allSatisfy { word(end + $0) == phrase[$0] }
    }) {
      return true
    }
    guard let verb = word(end), TimeLimit.verbs.contains(verb) else { return false }
    var j = end + 1
    while let word = word(j), j <= end + 3, TimeLimit.articles.contains(word) { j += 1 }
    if ["time", "waqtiga", "waqti"].contains(word(j) ?? "") { j += 1 }
    if word(j) == "kama" { j += 1 }
    return isLimitNoun(j) && !["due", "forfalt"].contains(word(j) ?? "")
  }

  // MARK: Links

  private enum Link { case real, comma }

  /// What joins the atoms on both sides of `start..<end`, when only linking words stand there. A
  /// comma without such a word joins only what stands directly beside it.
  private func linkKind(from start: Int, to end: Int) -> Link? {
    guard start < end, end - start <= Self.longestLink else { return nil }
    var link: Link?
    for j in start..<end {
      switch part(j) {
      case .real: link = .real
      case .comma: link = link ?? .comma
      case .filler: break
      case nil: return nil
      }
    }
    return link == .comma && end - start > 1 ? nil : link
  }

  private static let longestLink = 7

  private enum LinkPart { case real, comma, filler }

  private func part(_ j: Int) -> LinkPart? {
    switch atoms[j].kind {
    case .sign(let sign):
      if ["-", "/", "&", "+"].contains(sign) { return .real }
      if sign == "," { return .comma }
      return sign == "." ? .filler : nil
    case .word(let word):
      if Vocabulary.links.contains(word) { return .real }
      return Vocabulary.linkFillers.contains(word) ? .filler : nil
    default:
      return nil
    }
  }

  /// The nearest atom before `k` that is no linking word, when a link stands between them.
  private func linked(before k: Int) -> (index: Int, isComma: Bool)? {
    var j = k - 1
    while j >= 0, k - j <= Self.longestLink, part(j) != nil { j -= 1 }
    guard j >= 0, let kind = linkKind(from: j + 1, to: k) else { return nil }
    return (j, kind == .comma)
  }

  private func linked(after k: Int) -> (index: Int, isComma: Bool)? {
    var j = k + 1
    while j < atoms.count, j - k <= Self.longestLink, part(j) != nil { j += 1 }
    guard j < atoms.count, let kind = linkKind(from: k + 1, to: j) else { return nil }
    return (j, kind == .comma)
  }

  // MARK: Atoms

  private func atom(_ i: Int) -> Atom? { atoms.indices.contains(i) ? atoms[i] : nil }

  private func word(_ i: Int) -> String? {
    guard case .word(let word)? = atom(i)?.kind else { return nil }
    return word
  }

  private func sign(_ i: Int) -> Unicode.Scalar? {
    guard case .sign(let sign)? = atom(i)?.kind else { return nil }
    return sign
  }

  private func isNumber(_ i: Int) -> Bool {
    switch atom(i)?.kind {
    case .number, .day, .year, .numeric, .clock: true
    default: false
    }
  }

  private func isWordOrNumber(_ atom: Atom) -> Bool {
    if case .sign = atom.kind { return false }
    return true
  }

  private func isPreceded(_ i: Int, by words: Set<String>) -> Bool {
    if let sign = sign(i - 1) {
      if words.contains(String(sign)) { return true }
      return (sign == "." || sign == ":") && word(i - 2).map(words.contains) == true
    }
    return word(i - 1).map(words.contains) == true
  }
}

// MARK: - Labels above their dates

/// An invoice often has its labels on one line and the dates on the next, or each on a line of
/// its own. With two dates, or two labels for a date, the text does not say which belong
/// together, so no date is tied to a label (ruling P204). One date below labels of which only one
/// is for a date is tied to that one (ruling P209).
extension Finder {
  private struct Line {
    let range: Range<Int>
    /// Where the last part of the line begins, after a date or a sentence.
    var lastPart: Int
    /// The dates among the values that the line begins with.
    var dates: [Int] = []
    var beginsWithValue = false
    /// Values and signs, no other word.
    var isOnlyValues = false
    var hasNumber = false
    var endsSentence = false
  }

  private struct Labels {
    var hasLimit = false
    /// A label for another date, such as "Fakturadato".
    var hasOtherDate = false
    /// A word with a capital letter beside the label of the limit that may be a label for a date.
    var hasUnknownLabel = false
    /// "Frist for klage": words behind the label say what it is for.
    var hasPurpose = false
    var isKnown = true
    var isSentence = false
    var words = 0
  }

  /// More lines of labels than an invoice has columns.
  private static let longestHead = 8

  /// For each date below a label that names a time limit: whether it is that limit. Nil when the
  /// words in the lines above decide as they do on one line.
  private func tiesToLabelsAbove() -> [Int: Bool] {
    let lines = self.lines()
    var ties: [Int: Bool] = [:]
    var n = 1
    while n < lines.count {
      let head = n - 1
      guard lines[n].beginsWithValue || lines[n].isOnlyValues, !lines[head].isOnlyValues else {
        n += 1
        continue
      }
      var dates = lines[n].dates
      // "… innen / 15. januar 2027. / 20. januar 2027 sender vi …": the next line is a new sentence.
      while lines[n].isOnlyValues, !lines[n].endsSentence, n + 1 < lines.count,
        lines[n + 1].beginsWithValue || lines[n + 1].isOnlyValues
      {
        n += 1
        dates += lines[n].dates
      }
      if !dates.isEmpty, let isTied = isTied(dates, below: head, of: lines) {
        for date in dates { ties[date] = isTied }
      }
      n += 1
    }
    return ties
  }

  private func isTied(_ dates: [Int], below head: Int, of lines: [Line]) -> Bool? {
    let row = lines[head]
    var labels = labels(in: row.lastPart..<row.range.upperBound)
    if labels.isSentence || row.endsSentence { return nil }
    if dates.count == 1, leadsToDate(row.lastPart..<row.range.upperBound) { return nil }
    // A line that begins in the middle of a sentence is no label, unless a label wraps.
    if row.lastPart == row.range.lowerBound, atoms[row.lastPart].isCapital || labels.words <= 2 {
      for line in lines[..<head].suffix(Self.longestHead - 1).reversed() {
        let above = self.labels(in: line.range)
        if line.hasNumber || line.endsSentence || above.isSentence { break }
        // What stands above the label of the limit may be a heading.
        labels.isKnown = labels.isKnown && (labels.hasLimit || above.isKnown)
        labels.hasLimit = labels.hasLimit || above.hasLimit
        labels.hasPurpose = labels.hasPurpose || above.hasPurpose
        labels.hasOtherDate = labels.hasOtherDate || above.hasOtherDate
        labels.hasUnknownLabel = labels.hasUnknownLabel || above.hasUnknownLabel
      }
    }
    guard labels.hasLimit else { return nil }
    if dates.count > 1 || labels.hasOtherDate || labels.hasUnknownLabel { return false }
    // "Frist for klage / 23. januar 2027 er kontoret stengt."
    if labels.hasPurpose, goesOn(behind: found[dates[0]].range.upperBound) { return nil }
    return labels.isKnown ? true : nil
  }

  /// A word follows on the same line that is no value and does not begin with another limit.
  private func goesOn(behind end: Int) -> Bool {
    var j = end
    while let sign = sign(j), sign != ".", !atoms[j].startsLine {
      if sign == ":" { return true }
      j += 1
    }
    guard let word = word(j), !atoms[j].startsLine else { return false }
    return !TableWords.values.contains(word) && !isLimitNoun(j)
  }

  /// "Fakturadato Forfallsdato 01.12.2026 15.12.2026": several labels and then several dates on
  /// one line are a table too (ruling P210).
  private func untiedOnOneLine() -> [Int: Bool] {
    let dateAt = self.dateAt()
    var ties: [Int: Bool] = [:]
    var start = 0
    var j = 0
    while j < atoms.count {
      if atoms[j].startsLine { start = j }
      guard dateAt[j] != nil else {
        if endsSentence(j) { start = j + 1 }
        j += 1
        continue
      }
      var dates: [Int] = []
      var end = j
      while end < atoms.count, end == j || !atoms[end].startsLine {
        if let n = dateAt[end] {
          if found[n].date.day != nil, found[n].date.standing > .notADate { dates.append(n) }
          end = max(end + 1, found[n].range.upperBound)
        } else if isValue(end) {
          end += 1
        } else {
          break
        }
      }
      if dates.count > 1, isRowOfLabels(start..<j, isList: isJoinedToNext[dates[0]]) {
        for date in dates { ties[date] = false }
      }
      start = end
      j = end
    }
    return ties
  }

  private func isRowOfLabels(_ range: Range<Int>, isList: Bool) -> Bool {
    let labels = labels(in: range)
    guard labels.hasLimit, !labels.isSentence else { return false }
    // "Meldekort for perioden har frist 15. og 29. januar" has no label for another date.
    if range.contains(where: { j in
      atoms[j].isCapital && !isDateOfLimit(j) && word(j).map(TableWords.isDateLabel) == true
    }) {
      return true
    }
    // "Viktig frist: 15. januar og 29. januar"
    if isList { return false }
    return labels.hasUnknownLabel
      || range.count(where: { atoms[$0].isCapital && isLimitLabel($0) }) > 1
  }

  private func isValue(_ j: Int) -> Bool {
    if let word = word(j) { return TableWords.values.contains(word) }
    return sign(j) != nil ? !endsSentence(j) : isNumber(j) && !isSpelled(j)
  }

  private func endsSentence(_ j: Int) -> Bool {
    guard let sign = sign(j), [".", ";", "!", "?"].contains(sign) else { return false }
    return !isShortening(j - 1) && atom(j + 1)?.isApart != false
  }

  /// "Send meldekort for perioden innen" goes on in the next line. "Fakturadato Beløpet må betales
  /// innen" does not: a label for another date has a capital letter there.
  private func leadsToDate(_ range: Range<Int>) -> Bool {
    guard
      let last = range.last(where: { j in
        word(j).map { !TimeLimit.between.contains($0) && !Vocabulary.weekdays.contains($0) } ?? true
      }), let end = word(last), TimeLimit.before.contains(end)
    else { return false }
    var hasOtherWord = false
    for j in range.lowerBound..<last {
      guard let word = word(j) else { continue }
      let isDateLabel = TableWords.isDateLabel(word)
      if isDateLabel, atoms[j].isCapital { return false }
      if !isDateLabel, !atoms[j].isCapital, !isLimitLabel(j), !TableWords.isOtherLabel(word) {
        hasOtherWord = true
      }
    }
    return hasOtherWord
  }

  /// The date that begins at each atom.
  private func dateAt() -> [Int?] {
    var dateAt = [Int?](repeating: nil, count: atoms.count)
    for n in found.indices { dateAt[found[n].range.lowerBound] = n }
    return dateAt
  }

  private func lines() -> [Line] {
    let dateAt = self.dateAt()
    var lines: [Line] = []
    var start = 0
    for k in atoms.indices.dropFirst() where atoms[k].startsLine {
      lines.append(line(start..<k, dateAt))
      start = k
    }
    if start < atoms.count { lines.append(line(start..<atoms.count, dateAt)) }
    return lines
  }

  private func line(_ range: Range<Int>, _ dateAt: [Int?]) -> Line {
    var line = Line(range: range, lastPart: range.lowerBound)
    var isValue = true
    var j = range.lowerBound
    while j < range.upperBound {
      var next = j + 1
      if let n = dateAt[j] {
        next = min(max(next, found[n].range.upperBound), range.upperBound)
        line.lastPart = next
        line.hasNumber = true
        if isValue {
          line.beginsWithValue = true
          if found[n].date.day != nil, found[n].date.standing > .notADate { line.dates.append(n) }
        }
      } else if isNumber(j), !isSpelled(j) {
        line.hasNumber = true
        if isValue { line.beginsWithValue = true }
      } else if let sign = sign(j) {
        if [".", ",", ";", "!", "?"].contains(sign), !isShortening(j - 1) {
          if next == range.upperBound {
            line.endsSentence = true
          } else if atoms[next].isApart {
            isValue = false
            if sign != "," { line.lastPart = next }
          }
        }
      } else if word(j).map(TableWords.values.contains) != true {
        isValue = false
      }
      j = next
    }
    line.isOnlyValues = isValue
    return line
  }

  /// "Fakturanr."
  private func isShortening(_ j: Int) -> Bool {
    word(j).map { $0.hasSuffix("nr") || $0 == "ref" } == true
  }

  private func labels(in range: Range<Int>) -> Labels {
    var labels = Labels()
    var hasCapitalLimit = false
    var hasCapitalUnknown = false
    // "Frist for klage": what follows belongs to the label.
    var isInLimit = false
    for j in range {
      guard let word = word(j) else { continue }
      labels.words += 1
      if Vocabulary.verbs.contains(word) || TimeLimit.persons.contains(word) {
        labels.isSentence = true
      }
      if isDateOfLimit(j) { continue }
      if isLimitLabel(j) {
        labels.hasLimit = true
        isInLimit = self.word(j + 1) == "for"
        if TableWords.amountsDue.contains(word), self.word(j + 1) != "date" {
          labels.isKnown = false
        }
        // An English label has several words, as in "Complaint Deadline".
        let isCapital =
          atoms[j].isCapital || (self.word(j - 1) == "siste" && atoms[j - 1].isCapital)
        if isCapital, !TableWords.english.contains(word) { hasCapitalLimit = true }
      } else if TableWords.isDateLabel(word) {
        labels.hasOtherDate = true
        isInLimit = false
      } else if isInLimit, !labels.hasPurpose || !atoms[j].isCapital,
        !TableWords.isOtherLabel(word), !TimeLimit.endings.contains(word)
      {
        // One word, and those in small letters behind it: "Utsendt" in "Frist for klage Utsendt"
        // may be a label of its own.
        labels.hasPurpose = true
      } else if !TableWords.isOtherLabel(word) {
        labels.isKnown = false
        if atoms[j].isCapital, !isInLimit { hasCapitalUnknown = true }
      }
    }
    labels.hasUnknownLabel = hasCapitalLimit && hasCapitalUnknown
    return labels
  }

  /// "Forfallsdato", "Betales innen", "Forfalls-" with "dato" on the next line.
  private func isLimitLabel(_ j: Int) -> Bool {
    guard let word = word(j) else { return false }
    return isLimitNoun(j) || TimeLimit.before.contains(word) || word == "forfalls" || isArrival(j)
  }

  /// "dato" in "Forfalls-dato", "Forfall dato" and "Dato for forfall", "date" in "Due Date".
  private func isDateOfLimit(_ j: Int) -> Bool {
    guard let word = word(j), word == "dato" || word == "date" else { return false }
    if self.word(j + 1) == "for", isLimitNoun(j + 2) { return true }
    let before = sign(j - 1) == "-" ? j - 2 : j - 1
    return isLimitLabel(before) && (!atoms[j].isCapital || self.word(before) == "due")
  }
}

/// The words of a table (rulings P204 and P209).
private enum TableWords {
  /// May stand among the values.
  static let values = Vocabulary.units.union(Vocabulary.weekdays).union(Vocabulary.clockBefore)
    .union(Vocabulary.clockAfter).union(["den"])

  /// A label for a date. "Forfallsdato" is looked for first.
  static func isDateLabel(_ word: String) -> Bool {
    otherDates.contains(word) || word.hasSuffix("dato") || word.hasSuffix("datoen")
  }
  private static let otherDates: Set<String> = [
    "datert", "date", "dated", "issued", "utstedt", "fakturert", "levert", "mottatt", "periode",
    "perioden", "period",
  ]

  /// "Forfalt beløp" and "amount due" are no labels for a date.
  static let amountsDue: Set<String> = ["forfalt", "due"]
  static let english: Set<String> = ["deadline", "deadlines", "due", "limit", "limits"]

  /// Names no date, or belongs to the label beside it.
  static func isOtherLabel(_ word: String) -> Bool {
    others.contains(word)
      || ["nummer", "nummeret", "nr", "beløp", "beløpet", "sum", "konto"]
        .contains { word.hasSuffix($0) }
  }
  private static let others = Vocabulary.sections.union(Vocabulary.money).union(TimeLimit.between)
    .union(TimeLimit.articles).union([
      "kid", "kunde", "faktura", "fakturaen", "giro", "total", "totalt", "å", "betale", "betales",
      "mva", "saldo", "gebyr", "purregebyr", "valuta", "id", "ditt", "vår", "vårt", "ny", "amount",
      "invoice", "account", "payment", "time", "waqtiga", "waqti", "kama", "ah",
    ])
}

// MARK: - Words

private struct MonthName {
  let month: Int
  /// "Jan." is not the end of a sentence.
  let isShortened: Bool
  /// Means the month without a number beside it. Not "may", and not "maayo", which also says
  /// "not" in Somali.
  let standsAlone: Bool
  /// "mar" or "dis", which are Somali words too.
  let isSomaliWord: Bool

  private static let full: [[String]] = [
    ["januar", "january", "janaayo", "jannaayo", "janwari", "janaweri", "jannawari", "jenaayo"],
    [
      "februar", "february", "febraayo", "feebraayo", "febarwari", "feebarwari", "febraweri",
      "febuary",
    ],
    ["mars", "march", "maarso", "maarij", "maarsi"],
    ["april", "abriil", "abriile"],
    ["mai", "may", "maayo", "maajo", "mey"],
    ["juni", "june", "juun", "juunyo", "juuno"],
    ["juli", "july", "luulyo", "luuliyo", "julaay", "juulaay"],
    ["august", "agosto", "agoost", "ogosto", "ogost"],
    ["september", "sebtembar", "sebtember", "septembar", "sebtambar", "sibtambar"],
    ["oktober", "october", "oktoobar", "oktoober"],
    ["november", "nofembar", "nofember", "novembar"],
    ["desember", "december", "disembar", "disember", "desembar", "dicembar"],
  ]
  private static let short: [[String]] = [
    ["jan"], ["feb", "febr"], ["mar"], ["apr", "abr"], [], ["jun"], ["jul", "lul"], ["aug", "ogs"],
    ["sep", "sept", "seb"], ["okt", "oct"], ["nov", "nof"], ["des", "dec", "dis"],
  ]
  private static let ambiguous: Set<String> = ["may", "maayo", "mey"]

  private static let names: [String: MonthName] = {
    var names: [String: MonthName] = [:]
    for (index, spellings) in full.enumerated() {
      for spelling in spellings {
        let name = MonthName(
          month: index + 1, isShortened: false, standsAlone: !ambiguous.contains(spelling))
        names[spelling] = name
        let plain = squeezed(spelling)
        if plain.count >= 4, names[plain] == nil { names[plain] = name }
      }
    }
    for (index, spellings) in short.enumerated() {
      for spelling in spellings {
        names[spelling] = MonthName(
          month: index + 1, isShortened: true, standsAlone: false,
          isSomaliWord: spelling == "mar" || spelling == "dis")
      }
    }
    return names
  }()

  private static let long: [(letters: [Character], month: Int)] =
    names.filter { $0.key.count >= 6 }.map { (Array($0.key), $0.value.month) }

  private init(month: Int, isShortened: Bool, standsAlone: Bool, isSomaliWord: Bool = false) {
    self.month = month
    self.isShortened = isShortened
    self.standsAlone = standsAlone
    self.isSomaliWord = isSomaliWord
  }

  /// "Bisha labaad" can also be the second month of a period, so it needs a day or a year.
  init(numbered month: Int) {
    self.init(month: month, isShortened: false, standsAlone: false)
  }

  /// `word` in lower case. Doubled letters may be single or the reverse, one Somali ending or a
  /// Norwegian "s" may follow, and a long name may have one wrong letter or two exchanged.
  init?(_ word: String) {
    guard (3...16).contains(word.count) else { return nil }
    if let name = Self.names[word] {
      self = name
      return
    }
    let plain = Self.squeezed(word)
    if plain.count >= 4, let name = Self.names[plain] {
      self = name
      return
    }
    for ending in Vocabulary.monthEndings where word.hasSuffix(ending) {
      let stem = String(word.dropLast(ending.count))
      guard stem.count >= 4 else { continue }
      if let name = Self.names[stem] ?? Self.names[Self.squeezed(stem)] {
        self = name
        return
      }
    }
    let letters = Array(plain)
    guard letters.count >= 5,
      let near = Self.long.first(where: { Self.isOneLetterApart(letters, $0.letters) })
    else { return nil }
    self.init(month: near.month, isShortened: false, standsAlone: false)
  }

  private static func squeezed(_ word: String) -> String {
    var out = ""
    for letter in word where out.last != letter { out.append(letter) }
    return out
  }

  private static func isOneLetterApart(_ a: [Character], _ b: [Character]) -> Bool {
    guard abs(a.count - b.count) <= 1 else { return false }
    var start = 0
    while start < min(a.count, b.count), a[start] == b[start] { start += 1 }
    var end = 0
    while end < min(a.count, b.count) - start, a[a.count - 1 - end] == b[b.count - 1 - end] {
      end += 1
    }
    let (left, right) = (a[start..<a.count - end], b[start..<b.count - end])
    return max(left.count, right.count) <= 1
      || (left.count == 2 && left.elementsEqual(right.reversed()))
  }
}

/// Days in words. Norwegian and English cardinals are left out: "to januar" is "to January".
private enum SpelledDay {
  private static let norwegian: [String: Int] = {
    let units = [
      "første", "andre", "tredje", "fjerde", "femte", "sjette", "sjuende", "åttende", "niende",
    ]
    var days = [
      "annen": 2, "syvende": 7, "tiende": 10, "ellevte": 11, "tolvte": 12, "trettende": 13,
      "fjortende": 14, "femtende": 15, "sekstende": 16, "syttende": 17, "attende": 18,
      "nittende": 19, "tjuende": 20, "tyvende": 20, "trettiende": 30, "tredevte": 30,
      "tjuesyvende": 27,
    ]
    for (index, unit) in units.enumerated() {
      days[unit] = index + 1
      days["tjue" + unit] = index + 21
    }
    days["trettiførste"] = 31
    for (word, day) in nynorsk { days[word] = day }
    return days
  }()

  private static let nynorsk = [
    "fyrste": 1, "sjuande": 7, "åttande": 8, "niande": 9, "tiande": 10, "trettande": 13,
    "fjortande": 14, "femtande": 15, "sekstande": 16, "syttande": 17, "attande": 18,
    "nittande": 19, "tjuande": 20, "tjuefyrste": 21, "tjuesjuande": 27, "tjueåttande": 28,
    "tjueniande": 29, "trettiande": 30, "trettifyrste": 31,
  ]

  private static let english = [
    "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7,
    "eighth": 8, "ninth": 9, "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13,
    "fourteenth": 14, "fifteenth": 15, "sixteenth": 16, "seventeenth": 17, "eighteenth": 18,
    "nineteenth": 19, "twentieth": 20, "thirtieth": 30,
  ]

  static let somali = [
    "kow": 1, "koob": 1, "koow": 1, "laba": 2, "saddex": 3, "sadex": 3, "seddex": 3, "afar": 4,
    "shan": 5, "lix": 6, "toddoba": 7, "todoba": 7, "siddeed": 8, "sideed": 8, "sagaal": 9,
    "toban": 10, "labaatan": 20, "soddon": 30, "sodon": 30,
  ]

  static func read(_ word: (Int) -> String?, at i: Int) -> (Int, Int)? {
    guard let first = word(i) else { return nil }
    if let day = norwegian[first] ?? english[first] { return (day, i + 1) }
    if first == "twenty" || first == "thirty" {
      let j = word(i + 1) == nil ? i + 2 : i + 1
      guard let unit = word(j).flatMap({ english[$0] }), unit < 10 else { return nil }
      let day = (first == "twenty" ? 20 : 30) + unit
      return day <= 31 ? (day, j + 1) : nil
    }
    // "labaatan iyo saddexda", "saddex iyo labaatanka": the ending comes last.
    if let one = somali[first], word(i + 1) == "iyo", let last = word(i + 2),
      let two = somali[last] ?? withoutEnding(last), (one % 10 == 0) != (two % 10 == 0),
      one + two <= 31
    {
      return (one + two, i + 3)
    }
    return withoutEnding(first).map { ($0, i + 1) }
  }

  private static func withoutEnding(_ word: String) -> Int? {
    // "toddobaad" is a week.
    guard word != "toddobaad", word != "todobaad" else { return nil }
    if word == "afraad" { return 4 }
    if word == "labaad" { return 2 }
    for ending in ["da", "ta", "ka", "ga", "aad", "dii", "tii", "kii"] where word.hasSuffix(ending)
    {
      if let day = somali[String(word.dropLast(ending.count))] { return day }
    }
    return nil
  }
}

/// The words that make a date a time limit (ruling P132): the one place to add a word. "Til" and
/// "until" are left out.
private enum TimeLimit {
  // PROVISIONAL (ruling P156): the Somali words below wait for the founder's confirmation.
  /// Straight before the date or straight behind it: "before" and "at the latest".
  static let somali = [["ka", "hor"], ["ugu", "dambayn"], ["ugu", "dambeyn"]]
  /// After "kama": "waqtiga kama dambaysta ah" is the deadline.
  static let somaliNouns: Set<String> = ["dambaysta", "dambays"]
  /// Words this file already has, as units and between the parts of a date.
  static let somaliPeriods: Set<String> = [
    "bil", "bilood", "toddobaad", "maalmood", "saacadood", "daqiiqo", "sano",
  ]
  static let somaliBetween: Set<String> = ["taariikhda", "bisha", "maalinta"]

  /// Straight before the date.
  static let before: Set<String> = [
    "innen", "innan", "senest", "seinast", "før", "by", "before", "latest",
  ]
  /// "Ikke før 23. januar"
  static let negatable: Set<String> = ["før", "before"]
  static let negations: Set<String> = ["ikke", "ikkje", "not"]
  static let persons: Set<String> = ["du", "dere", "de", "vi", "me"]
  /// "Fram til"
  static let upTo: Set<String> = ["fram", "frem"]
  /// "Du kan klage fram til"
  static let replies: Set<String> = ["klage", "klaga", "svare", "svara", "søke", "søkja"]
  /// What the reader must do: "Siste dag for å svare".
  static let acts = replies.union([
    "betale", "betala", "innbetale", "sende", "levere", "melde", "uttale", "anke", "takke", "gi",
    "si", "fylle", "rette",
  ])
  /// Behind the second date of a choice.
  static let conditions: Set<String> = ["hvis", "dersom", "om", "når", "for", "if", "when"]
  /// What the reader sends or pays: "Svaret må være hos oss".
  static let sent: Set<String> = [
    "beløpet", "betalingen", "betalinga", "innbetalingen", "pengene", "pengane", "svaret",
    "klagen", "klaga", "søknaden", "skjemaet", "papirene", "papira", "dokumentene",
    "dokumentasjonen", "opplysningene", "opplysningane",
  ]
  /// "You have until", "du har til"
  static let having: Set<String> = ["have", "has", "har"]
  static let middays: Set<String> = ["noon", "midnight", "midnatt"]
  static let periods: Set<String> = [
    "dag", "dager", "dagar", "uke", "uker", "veke", "veker", "måned", "måneder", "månad", "månader",
    "time", "timer", "timar", "minutter", "day", "days", "week", "weeks", "month", "months", "hour",
    "hours", "minutes",
  ]
  /// "no later than", "ikke senere enn"
  static let later: Set<String> = ["later", "senere", "seinare"]
  /// Straight behind the date.
  static let behind = [["at", "the", "latest"]]

  /// "Frist", "svarfristen", "deadline"; a payment that falls due has a time limit too.
  static func isNoun(_ word: String) -> Bool {
    if nouns.contains(word) { return true }
    return ["frist", "fristen", "frister", "fristene", "fristar", "fristane"]
      .contains { word.hasSuffix($0) }
  }
  static let nouns: Set<String> = [
    "deadline", "deadlines", "due", "forfall", "forfallsdato", "forfallsdatoen", "forfallsdag",
    "forfallsdagen", "forfaller", "forfell", "forfalt",
  ]

  /// May stand between the word and the date.
  static let between: Set<String> = [
    "den", "the", "on", "på", "til", "to", "og", "med", "for", "of", "av", "end", "utgangen",
    "utløpet", "slutten", "start", "starten", "beginning", "begynnelsen", "early", "late", "mid",
    "noon", "midnight", "midnatt", "dato", "date", "betaling",
  ]
  /// Join the noun and the date: "fristen går ut 23. januar", "the deadline will be …".
  static let verbs = endings.union([
    "are", "will", "be", "falls", "ble", "blei", "vart", "vil", "være", "vere", "faller",
  ]).subtracting(["men", "but"])
  /// End the search for the noun. Not the verbs added above: "the deadline for papers to be sent is".
  static let endings = Vocabulary.verbs.union([
    "men", "but",
    "går", "gikk", "gjekk", "ut", "utløper", "utløp", "expires", "expired", "ends", "ended",
    "moved", "extended", "forlenget", "forlengt", "forlenga", "utsatt", "utsett", "flyttet",
    "flytta", "nå", "no", "now",
  ])
  static let articles: Set<String> = ["the", "den", "siste", "last", "final", "din", "your"]
}

private enum Vocabulary {
  static let years = 1900...2100

  static let monthEndings = [
    "s", "da", "ta", "ka", "ga", "dii", "tii", "kii", "gii", "deeda", "teeda", "keeda", "geeda",
  ]
  static let dayEndings: Set<String> = [
    "st", "nd", "rd", "th", "ste", "dje", "de", "te", "e", "da", "ta", "ka", "ga", "dii", "tii",
    "kii", "gii", "deeda", "teeda", "keeda", "geeda", "deedii", "keedii", "aad", "kda",
  ]

  static let somaliOrdinals = [
    "koowaad": 1, "kowaad": 1, "labaad": 2, "saddexaad": 3, "sadexaad": 3, "afraad": 4,
    "shanaad": 5, "lixaad": 6, "toddobaad": 7, "todobaad": 7, "siddeedaad": 8, "sideedaad": 8,
    "sagaalaad": 9, "tobnaad": 10,
  ]

  static let betweenDayAndMonth: Set<String> = [
    "of", "the", "bisha", "bishii", "bil", "ee", "maalinta", "month", "måned",
  ]
  static let betweenMonthAndDay: Set<String> = ["the", "taariikhda", "maalinta", "bisheeda", "ee"]
  static let beforeYear: Set<String> = [
    "of", "ee", "i", "in", "sanadka", "sannadka", "sanadkii", "sannadkii", "year", "året", "the",
  ]
  /// Before a month that is also another word: "in May", never "you may".
  static let monthBefore: Set<String> = [
    "in", "by", "before", "until", "till", "from", "since", "of", "after", "during", "end",
    "early", "late", "mid", "than", "is", "bisha", "bishii",
  ]
  static let capitalMonthBefore: Set<String> = ["for", "next"]

  static let links: Set<String> = [
    "og", "and", "or", "eller", "to", "til", "through", "until", "till", "iyo", "ama", "ilaa",
    "samt", "t", "tom",
  ]
  static let linkFillers: Set<String> = [
    "the", "den", "med", "fram", "frem", "up", "fra", "from", "frå", "on", "på", "o", "m", "laga",
    "taariikhda",
  ]

  /// "The first part" and "the second amount" in Somali.
  static let parts: Set<String> = ["qaybta", "lacagta"]

  static let clockBefore: Set<String> = [
    "kl", "klokken", "klokka", "clock", "saacadda", "saacada", "saacad", "saacaddu",
  ]
  static let clockAfter: Set<String> = [
    "am", "pm", "galabnimo", "subaxnimo", "habeennimo", "habeenimo", "duhurnimo", "barqanimo",
    "aroornimo",
  ]
  static let money: Set<String> = [
    "kr", "kroner", "kronor", "krone", "nok", "karoon", "koroon", "kroon", "euro", "eur", "usd",
    "$", "€", "£",
  ]
  static let units: Set<String> = money.union([
    "prosent", "percent", "pst", "boqolkiiba", "million", "millioner", "millions", "milliarder",
    "tusen", "thousand", "hundre", "hours", "hour", "timer", "timar", "saacadood", "minutter",
    "minutes", "daqiiqo", "km", "kg", "meter", "metres", "liter", "ganger", "gonger", "times",
    "jeer", "år", "years", "sano", "måneder", "månader", "months", "bilood", "dager", "dagar",
    "days", "maalmood", "uker", "veker", "weeks", "toddobaad", "barn", "children", "carruur",
    "personer", "people", "persons", "qof",
  ])
  static let sections: Set<String> = [
    "§", "paragraf", "paragraph", "section", "kapittel", "chapter", "punkt", "point", "pkt",
    "ledd", "artikkel", "article", "side", "page", "bogga", "vedlegg", "attachment", "versjon",
    "version", "rom", "room", "møterom", "qolka", "uke", "veke", "week", "toddobaadka", "trinn",
    "step", "nr", "no", "number", "nummer", "lambar", "lambarka", "saksnr", "sak", "saksnummer",
    "case", "ref", "referanse", "reference", "del", "part", "qaybta", "qodobka",
  ]

  static let verbs: Set<String> = [
    "er", "is", "var", "was", "blir", "vert", "waa", "satt", "sett", "set",
  ]
  static let weekdays: Set<String> = [
    "mandag", "måndag", "tirsdag", "tysdag", "onsdag", "torsdag", "fredag", "lørdag", "laurdag",
    "søndag", "sundag", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday",
    "sunday", "isniin", "isniinta", "talaado", "talaadada", "arbaco", "arbacada", "khamiis",
    "khamiista", "jimco", "jimcaha", "jimce", "sabti", "sabtida", "axad", "axadda",
  ]
  static let dateBefore = weekdays.union(TimeLimit.before).union(TimeLimit.nouns).union([
    "den", "frist", "fristen", "svarfrist", "svarfristen", "betalingsfrist", "betalingsfristen",
    "klagefrist", "klagefristen", "dato", "datoen", "datert", "date", "dated", "on", "taariikhda",
    "hor", "kahor",
  ])

  /// "kr", "%" or a unit stands after token `i`, and does not itself begin "kr 500".
  static func isAmount(after i: Int, in tokens: [Token]) -> Bool {
    if let word = tokens.word(i + 1) {
      return units.contains(word) && !(money.contains(word) && tokens.number(i + 2) != nil)
    }
    return tokens.sign(i + 1).map { $0 == "%" || units.contains(String($0)) } ?? false
  }
}
