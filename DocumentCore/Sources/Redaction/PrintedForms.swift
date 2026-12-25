import DocumentText

/// The printed forms of an ID number that are not one run of 11 digits (docs/ai-pipeline.md 2.2
/// and 2.4, rulings P98 to P104, P113, P116, P119, P125, P161, P163 and P170): the two parts with a
/// heading between them, a box for each digit, and the last five digits alone. `CandidateScanner`
/// cannot see these.
///
/// What is returned is to be removed: the checksum or the label is already checked. Ranges may
/// overlap.
enum PrintedForms {
  static func ranges(in text: String) -> [Range<String.Index>] {
    let (chars, values, indices) = CandidateScanner.read(text)
    let found =
      partsAroundAHeading(chars, values) + rowsOfSingleDigits(chars, values)
      + partsAroundASign(chars, values) + lastFiveAlone(chars, values)
    return found.map { indices[$0.lowerBound]..<indices[$0.upperBound] }
  }

  private static func isTrueDigit(_ i: Int, _ chars: [Character]) -> Bool {
    chars.indices.contains(i) && CandidateScanner.isTrueDigit(chars[i])
  }

  // MARK: A heading between the parts (P98)

  /// Six digit-like characters at the end of a line and five at the start of the next line but
  /// one, with a valid checksum and no true digit on the line between, but for a note in brackets.
  /// So that line is never a page marker.
  private static func partsAroundAHeading(_ chars: [Character], _ values: [Int?]) -> [Range<Int>] {
    let breaks = chars.indices.filter { chars[$0].isNewline }
    return zip(breaks, breaks.dropFirst()).flatMap { end, start -> [Range<Int>] in
      guard !BracketNote.hasDigitOutside(in: Array(chars[end..<start])) else { return [] }
      let sixes = edges(from: end - 1, by: -1, chars).map { $0 - 5..<$0 + 1 }
        .filter { isPart($0, values) && !isTrueDigit($0.lowerBound - 1, chars) }
      let fives = edges(from: start + 1, by: 1, chars).map { $0..<$0 + 5 }
        .filter { isPart($0, values) && !isTrueDigit($0.upperBound, chars) }
      return sixes.flatMap { six in
        fives.filter { five in
          let number = Array(six) + Array(five)
          return number.filter { isTrueDigit($0, chars) }.count >= 8
            && NorwegianIDChecksum.isValid(number.compactMap { values[$0] })
        }.flatMap { [six, $0] }
      }
    }
  }

  /// Where a part may begin, seen from a line end: past the whitespace there, and also past the
  /// edge of a box. That edge can be a digit read as a line, so both are tried.
  private static func edges(from start: Int, by step: Int, _ chars: [Character]) -> [Int] {
    let first = pastWhitespace(start, by: step, chars)
    guard chars.indices.contains(first), OCRConfusables.isLine(chars[first]) else {
      return [first]
    }
    return [first, pastWhitespace(first + step, by: step, chars)]
  }

  /// The first place from `start` on that holds no whitespace, on the same line.
  private static func pastWhitespace(_ start: Int, by step: Int, _ chars: [Character]) -> Int {
    var i = start
    while chars.indices.contains(i), chars[i].isWhitespace, !chars[i].isNewline { i += step }
    return i
  }

  private static func isPart(_ range: Range<Int>, _ values: [Int?]) -> Bool {
    range.allSatisfy { values.indices.contains($0) && values[$0] != nil }
  }

  // MARK: One box for each digit (P100)

  /// Nine or more single digits, whatever their checksum. Dates at either end are spared.
  private static func rowsOfSingleDigits(_ chars: [Character], _ values: [Int?]) -> [Range<Int>] {
    singleDigits(chars, values).compactMap { row in
      guard row.count >= 9 else { return nil }
      let rest =
        IDLabel.isInWindow(before: row[0], in: chars) ? row[...] : sparingDates(row[...], chars)
      guard rest.count >= 9, let first = rest.first, let last = rest.last else { return nil }
      return first..<last + 1
    }
  }

  /// The places of the single digits, row by row, each row as long as it can be.
  private static func singleDigits(_ chars: [Character], _ values: [Int?]) -> [[Int]] {
    var rows: [[Int]] = []
    var i = 0
    while i < chars.count {
      guard isSingleDigit(i, chars) else {
        i += 1
        continue
      }
      var row = [i]
      while let next = digits(after: row[row.count - 1], chars, values).last,
        isSingleDigit(next, chars)
      { row.append(next) }
      i = row[row.count - 1] + 1
      rows.append(row)
    }
    return rows
  }

  private static func isSingleDigit(_ i: Int, _ chars: [Character]) -> Bool {
    isTrueDigit(i, chars) && !isTrueDigit(i - 1, chars) && !isTrueDigit(i + 1, chars)
  }

  /// The digit-like characters that can be the next digit after `i`: only whitespace and at most
  /// one line stand before them. A line can itself be a digit, so there can be more than one. A
  /// true digit is the last.
  private static func digits(after i: Int, _ chars: [Character], _ values: [Int?]) -> [Int] {
    var found: [Int] = []
    var next = i + 1
    var lines = 0
    while next < chars.count {
      if values[next] != nil { found.append(next) }
      if OCRConfusables.isLine(chars[next]), lines == 0 {
        lines = 1
      } else if !chars[next].isWhitespace {
        break
      }
      next += 1
    }
    return found
  }

  /// What is left without the dates at both ends: a deadline in boxes must stay readable. Eight
  /// digits that begin or end a valid number are no date: a number with 19 or 20 for the year of
  /// birth begins like `ddmm19yy`.
  private static func sparingDates(_ row: ArraySlice<Int>, _ chars: [Character]) -> ArraySlice<Int>
  {
    func isSpared(_ eight: ArraySlice<Int>, in eleven: ArraySlice<Int>) -> Bool {
      func digits(_ positions: ArraySlice<Int>) -> [Int] {
        positions.compactMap { chars[$0].wholeNumberValue }
      }
      return CandidateScanner.isDate(digits(eight)) && !NorwegianIDChecksum.isValid(digits(eleven))
    }
    var row = row
    while true {
      if isSpared(row.prefix(8), in: row.prefix(11)) {
        row.removeFirst(8)
      } else if isSpared(row.suffix(8), in: row.suffix(11)) {
        row.removeLast(8)
      } else {
        return row
      }
    }
  }

  // MARK: A sign after the sixth digit, both parts or one of them in boxes (P161, P163, P170)

  /// The six and the five single digits nearest to a sign, true digits only, with a valid checksum.
  /// The rows are read as they stand: digits of a number can be a date together with what stands
  /// beside it, so `partsAroundASign` may cut off a part of the number with that date. A label is
  /// not enough here: beside a row with a digit missing it would take a part of a real date.
  /// `endsAMisreadDate` is true for the last place of a date with look-alikes. No number hides
  /// behind such a date either: the century would be its month.
  private static func validNumbersAroundASign(
    _ chars: [Character], _ values: [Int?], endsAMisreadDate: (Int) -> Bool
  ) -> [Range<Int>] {
    func digits(_ places: some Sequence<Int>) -> [Int] {
      places.compactMap { chars[$0].wholeNumberValue }
    }
    let rows = singleDigits(chars, values)
    return zip(rows, rows.dropFirst()).compactMap { before, behind in
      let six = before.suffix(6)
      let five = behind.prefix(5)
      guard let first = six.first, let sixth = six.last, let next = five.first,
        let last = five.last,
        NorwegianIDChecksum.isValid(digits(six + five)), isASign(sixth + 1..<next, chars),
        !CandidateScanner.endsADate(at: sixth + 1, in: chars), !endsAMisreadDate(sixth),
        !beginsWithADate(behind, digits(behind), chars)
      else { return nil }
      return first..<last + 1
    }
  }

  /// One sign and nothing else but whitespace, and one line at most on either side of it.
  private static func isASign(_ gap: Range<Int>, _ chars: [Character]) -> Bool {
    let sides = chars[gap].filter { !$0.isWhitespace }
      .split(omittingEmptySubsequences: false, whereSeparator: isSign)
    return sides.count == 2
      && sides.allSatisfy { $0.count <= 1 && $0.allSatisfy(OCRConfusables.isLine) }
  }

  /// One side of a sign: the six digits before it or the five behind it, and for boxes whatever
  /// else stands in their row.
  private struct Part {
    let places: [Int]
    let isInBoxes: Bool
  }

  /// Six digits, one sign and five digits, with a valid checksum or an ID label. With an ID label
  /// in the window of two rows of boxes, one digit or two may be missing. No part of a date is
  /// taken, whether it ends at the sign, begins behind it or stands beside the number.
  private static func partsAroundASign(_ chars: [Character], _ values: [Int?]) -> [Range<Int>] {
    let boxes = digitsInBoxes(chars)
    let rows = boxRows(boxes, chars)
    let rowEnding = Dictionary(uniqueKeysWithValues: rows.map { ($0[$0.count - 1], $0) })
    let rowStarting = Dictionary(uniqueKeysWithValues: rows.map { ($0[0], $0) })
    let notes = noteStarts(chars)

    func isDate(_ places: some Sequence<Int>) -> Bool {
      CandidateScanner.isDate(places.compactMap { boxes[$0] })
    }
    func partsBefore(_ sign: Int) -> [Part] {
      neighbours(of: sign, by: -1, chars).flatMap { end -> [Part] in
        var parts: [Part] = []
        if end >= 5, isPart(end - 5..<end + 1, values), !isTrueDigit(end - 6, chars) {
          parts.append(Part(places: Array(end - 5...end), isInBoxes: false))
        }
        if var row = rowEnding[end]?[...], !isDate(row.suffix(8)) {
          while isDate(row.prefix(8)) { row.removeFirst(8) }
          // `D` is a 0 only between digits.
          parts.append(Part(places: Array(row.drop { chars[$0] == "D" }), isInBoxes: true))
        }
        return parts
      }
    }
    func partsBehind(_ sign: Int) -> [Part] {
      neighbours(of: sign, by: 1, chars).flatMap { start -> [Part] in
        var parts: [Part] = []
        if isPart(start..<start + 5, values), !isTrueDigit(start + 5, chars) {
          parts.append(Part(places: Array(start..<start + 5), isInBoxes: false))
        }
        if let whole = rowStarting[start],
          !beginsWithADate(whole, whole.compactMap { boxes[$0] }, chars)
        {
          var row = whole[...]
          while isDate(row.suffix(8)) { row.removeLast(8) }
          while let last = row.last, chars[last] == "D" { row.removeLast() }
          parts.append(Part(places: Array(row), isInBoxes: true))
        }
        return parts
      }
    }
    func number(_ before: Part, _ sign: Int, _ behind: Part) -> Range<Int>? {
      let six = before.places.suffix(6)
      let five = behind.places.prefix(5)
      guard before.isInBoxes || behind.isInBoxes, let first = six.first, let last = five.last,
        (six + five).count(where: { isTrueDigit($0, chars) }) >= 8
      else { return nil }
      let isInBoxes = before.isInBoxes && behind.isInBoxes
      // Two rows of boxes are no list and no sentence, whatever sign stands between them.
      let isLabelled =
        isInBoxes || !CandidateScanner.isMiddleSign(chars[sign])
        ? IDLabel.isInWindow(before: first, in: chars)
        : isDirectlyBehindALabel(first, notes, chars)
      if six.count == 6, five.count == 5 {
        let digits = (six + five).compactMap { boxes[$0] ?? values[$0] }
        return isLabelled || NorwegianIDChecksum.isValid(digits) ? first..<last + 1 : nil
      }
      // So at least four stand before the sign and three behind it.
      guard isInBoxes, isLabelled, six.count + five.count >= 9 else { return nil }
      if before.places.count + behind.places.count > 11 { return first..<last + 1 }
      let start = six.count < 6 ? pastAMisreadOne(before.places[0], by: -1, chars) : nil
      let end = five.count < 5 ? pastAMisreadOne(behind.places.last ?? last, by: 1, chars) : nil
      return (start ?? before.places[0])..<(end ?? behind.places.last ?? last) + 1
    }
    let valid = validNumbersAroundASign(chars, values) { place in
      rowEnding[place].map { isDate($0.suffix(8)) } ?? false
    }
    return valid
      + chars.indices.filter { isSign(chars[$0]) }.flatMap { sign -> [Range<Int>] in
        let before = partsBefore(sign)
        guard !before.isEmpty, !CandidateScanner.endsADate(at: sign, in: chars) else { return [] }
        let behind = partsBehind(sign)
        return before.flatMap { before in behind.compactMap { number(before, sign, $0) } }
      }
  }

  private static func isSign(_ c: Character) -> Bool {
    CandidateScanner.isMiddleSign(c)
      || CandidateScanner.isSeparator(c) && !c.isWhitespace && c != "/" && c != ":"
  }

  /// The digit in each box: a single digit, or a look-alike letter that touches no letter and no
  /// digit. A look-alike of a line is none: it counts as a missing digit. The digits of a date with
  /// a sign between its parts, `d d . d d . d d d d`, are left out.
  private static func digitsInBoxes(_ chars: [Character]) -> [Int?] {
    func isPartOfAWord(_ i: Int) -> Bool {
      chars.indices.contains(i) && (chars[i].isLetter || chars[i].isNumber)
    }
    var boxes = chars.indices.map { i -> Int? in
      if isSingleDigit(i, chars) { return chars[i].wholeNumberValue }
      guard !isTrueDigit(i, chars), !OCRConfusables.isLine(chars[i]), !isPartOfAWord(i - 1),
        !isPartOfAWord(i + 1)
      else { return nil }
      return chars[i] == "D" ? 0 : OCRConfusables.digitValue(chars[i])
    }
    let places = chars.indices.filter { boxes[$0] != nil }
    let dates = places.indices.dropLast(7).map { places[$0..<$0 + 8] }.filter { date in
      CandidateScanner.isDate(date.compactMap { boxes[$0] })
        && zip(date, date.dropFirst()).enumerated().allSatisfy { i, pair in
          let gap = chars[pair.0 + 1..<pair.1]
          guard i == 1 || i == 3 else { return isGap(gap) }
          let marks = gap.filter { !$0.isWhitespace }
          return marks.count == 1 && marks.allSatisfy(CandidateScanner.isSeparator)
        }
    }
    for place in dates.joined() { boxes[place] = nil }
    return boxes
  }

  /// The places of the boxes, row by row, each row as long as it can be.
  private static func boxRows(_ boxes: [Int?], _ chars: [Character]) -> [[Int]] {
    var rows: [[Int]] = []
    for place in boxes.indices where boxes[place] != nil {
      if let last = rows.last?.last, isGap(chars[last + 1..<place]) {
        rows[rows.count - 1].append(place)
      } else {
        rows.append([place])
      }
    }
    return rows
  }

  /// Between two boxes stand whitespace and at most one line, or three: a 1 that was read as a line,
  /// and the edges of its box.
  private static func isGap(_ gap: ArraySlice<Character>) -> Bool {
    let lines = gap.filter { !$0.isWhitespace }
    return (lines.count <= 1 || lines.count == 3) && lines.allSatisfy(OCRConfusables.isLine)
  }

  /// The places nearest to a sign, seen past the same as between two boxes.
  private static func neighbours(of sign: Int, by step: Int, _ chars: [Character]) -> [Int] {
    var found: [Int] = []
    var lines = 0
    var i = sign + step
    while chars.indices.contains(i) {
      if !chars[i].isWhitespace {
        if lines != 2 { found.append(i) }
        guard OCRConfusables.isLine(chars[i]), lines < 3 else { break }
        lines += 1
      }
      i += step
    }
    return found
  }

  /// The place of a 1 at the end of a row that was read as `l`, `I` or `!`, a word of its own.
  private static func pastAMisreadOne(_ end: Int, by step: Int, _ chars: [Character]) -> Int? {
    let one = pastWhitespace(end + step, by: step, chars)
    guard one != end + step, chars.indices.contains(one), chars[one] != "|",
      OCRConfusables.isLine(chars[one]),
      !chars.indices.contains(one + step) || chars[one + step].isWhitespace
    else { return nil }
    return one
  }

  /// The first eight digits of `row` are ddmmyyyy, or it is the six of ddmmyy. `digits` are the
  /// digits at its places. A line break ends the row when five digits or more stand on one line
  /// before it: a list number can follow.
  private static func beginsWithADate(
    _ row: [Int], _ digits: [Int], _ chars: [Character]
  ) -> Bool {
    let firstBreak = row.indices.dropLast()
      .first { chars[row[$0]..<row[$0 + 1]].contains(where: \.isNewline) }
    let onOneLine = firstBreak.map { $0 >= 4 ? $0 + 1 : row.count } ?? row.count
    let digits = digits.prefix(min(onOneLine, 8))
    return CandidateScanner.isDate(Array(digits))
      || onOneLine == 6 && CandidateScanner.isDate(digits.prefix(4) + [2, 0, 0, 0])
  }

  // MARK: Labels

  /// The start of each note in brackets by its end.
  private static func noteStarts(_ chars: [Character]) -> [Int: Int] {
    Dictionary(
      uniqueKeysWithValues: BracketNote.ranges(in: chars).map { ($0.upperBound, $0.lowerBound) })
  }

  /// The places in `starts` that stand directly behind an ID label (2.4).
  static func directlyBehindALabel(_ starts: [Int], _ chars: [Character]) -> [Int] {
    let notes = noteStarts(chars)
    return starts.filter { isDirectlyBehindALabel($0, notes, chars) }
  }

  private static func isDirectlyBehindALabel(
    _ start: Int, _ notes: [Int: Int], _ chars: [Character]
  ) -> Bool {
    endsOfWhatStands(before: start, notes: notes, chars)
      .contains { IDLabel.stands(endingAt: $0, in: chars) }
  }

  // MARK: The last five digits alone (P99, P101, P104, P113, P116, P119, P125)

  /// Five digit-like characters directly after a label that names them, directly after a date of
  /// birth with an ID label before it, or above their heading, whatever the checksum. They may be
  /// split behind their label, and behind a date with an ID label directly before it: on its line,
  /// or on the line above when nothing else stands with them. In brackets they count behind their
  /// label only.
  private static func lastFiveAlone(_ chars: [Character], _ values: [Int?]) -> [Range<Int>] {
    let notes = noteStarts(chars)
    let dates = CandidateScanner.dates(in: chars)
    let ends = Set(dates.map(\.upperBound))
    let births = dates + CandidateScanner.datesInEightDigits(in: chars)
    let startOfBirth = Dictionary(
      uniqueKeysWithValues: births.map { ($0.upperBound, $0.lowerBound) })
    var found: [Range<Int>] = []
    var inARow: [Range<Int>] = []
    /// Where a label ends that has five digits in a row directly after it.
    var followed: Set<Int> = []
    for start in chars.indices {
      let fives = fives(from: start, chars, values)
      guard !fives.isEmpty else { continue }
      func labelEnds(before start: Int) -> [Int] {
        endsOfWhatStands(before: start, notes: notes, chars)
          .filter { IDLabel.namesLastFiveDigits(endingAt: $0, in: chars) }
      }
      let labels = labelEnds(before: start)
      if !labels.isEmpty { found += fives }
      for end in endsOfWhatStands(before: start, chars) {
        guard let date = startOfBirth[end] else { continue }
        let labels = endsOfWhatStands(before: date, notes: notes, chars)
          .filter { IDLabel.stands(endingAt: $0, in: chars) }
        if labels.contains(where: { !chars[$0..<date].contains(where: \.isNewline) }) {
          found += fives
        } else if !labels.isEmpty {
          found += fives.filter { isAlone($0, with: date..<end, chars) }
        }
      }
      if let five = fives.first(where: { $0.count == 5 }) {
        if let bracket = bracket(around: five, chars), !labelEnds(before: bracket).isEmpty {
          found.append(five)
        }
        inARow.append(five)
        followed.formUnion(labels)
      }
    }
    return found
      + inARow.filter { five in
        let before = endsOfWhatStands(before: five.lowerBound, chars)
        return before.compactMap { startOfBirth[$0] }
          .contains { IDLabel.isInWindow(before: $0, in: chars) }
          || isAlone(five, after: before.filter(ends.contains), chars)
            && isAboveItsHeading(five, followed, chars)
      }
  }

  /// Where the brackets begin that hold `five` and nothing else.
  private static func bracket(around five: Range<Int>, _ chars: [Character]) -> Int? {
    let open = pastWhitespace(five.lowerBound - 1, by: -1, chars)
    let close = pastWhitespace(five.upperBound, by: 1, chars)
    guard open >= 0, close < chars.count, chars[open] == "(", chars[close] == ")" else {
      return nil
    }
    return open
  }

  /// Five digits that begin at `start`, at least four of them true, in a row or split as in boxes
  /// for single digits. An amount (`12 345`) is none, and neither is the start of a longer row of
  /// boxes, such as a deadline. A `|` at either end is the edge of a box.
  private static func fives(
    from start: Int, _ chars: [Character], _ values: [Int?]
  ) -> [Range<Int>] {
    guard values[start] != nil, chars[start] != "|", !isTrueDigit(start - 1, chars) else {
      return []
    }
    var readings = [[start]]
    for _ in 1..<5 {
      readings = readings.flatMap { places in
        digits(after: places[places.count - 1], chars, values).map { places + [$0] }
      }
    }
    let ends = readings.filter { places in
      places.count(where: { isTrueDigit($0, chars) }) >= 4 && chars[places[4]] != "|"
        && !isTrueDigit(places[4] + 1, chars) && !isAmount(places, chars)
        && !goesOn(places, chars, values)
    }.map { $0[4] + 1 }
    return Set(ends).map { start..<$0 }
  }

  /// One more single digit follows split digits as their next. Where they stand on one line, a
  /// line break ends the row: what follows it is another figure.
  private static func goesOn(_ places: [Int], _ chars: [Character], _ values: [Int?]) -> Bool {
    let isSplit = places[4] > places[0] + 4
    guard isSplit, let next = digits(after: places[4], chars, values).last,
      isTrueDigit(next, chars), !isTrueDigit(next + 1, chars)
    else { return false }
    func holdsALineBreak(_ range: Range<Int>) -> Bool {
      chars[range].contains(where: \.isNewline)
    }
    return holdsALineBreak(places[0]..<places[4]) || !holdsALineBreak(places[4]..<next)
  }

  /// Two digits, whitespace and three digits.
  private static func isAmount(_ places: [Int], _ chars: [Character]) -> Bool {
    let gap = chars[places[1] + 1..<places[2]]
    return places[1] == places[0] + 1 && places[4] == places[2] + 2 && !gap.isEmpty
      && gap.allSatisfy(\.isWhitespace)
  }

  /// Where the text ends that `start` stands directly after: back over separators, one line break
  /// and one line at most. That line can also be the last letter of a misread label, so there
  /// can be more places than one. `notes` gives the start of each note in brackets by its end:
  /// these are passed over too, on the line of what is looked for.
  private static func endsOfWhatStands(
    before start: Int, notes: [Int: Int] = [:], _ chars: [Character]
  ) -> [Int] {
    var ends: [Int] = []
    var end = start
    var lineBreaks = 0
    var lines = 0
    var isPastANote = false
    while end > 0 {
      if let note = notes[end] {
        end = note
        isPastANote = true
        continue
      }
      let c = chars[end - 1]
      if c.isNewline {
        guard !isPastANote else { return ends }
        lineBreaks += 1
      } else if OCRConfusables.isLine(c) {
        ends.append(end)
        lines += 1
      } else if !CandidateScanner.isSeparator(c) {
        break
      }
      guard lineBreaks <= 1, lines <= 1 else { return ends }
      end -= 1
    }
    return ends + [end]
  }

  /// Nothing else stands on the line of `five` but the edges of a box, and a date before it that
  /// ends at one of `dates`.
  private static func isAlone(_ five: Range<Int>, after dates: [Int], _ chars: [Character]) -> Bool
  {
    let starts =
      dates.filter { !chars[$0..<five.lowerBound].contains(where: \.isNewline) }
      .map { $0 - CandidateScanner.dateLength } + [five.lowerBound]
    return isEdge(from: five.upperBound, by: 1, chars)
      && starts.contains { isEdge(from: $0 - 1, by: -1, chars) }
  }

  /// Nothing but the edges of boxes stands with `date` and `five` on their lines, so this is a form
  /// and no sentence. Digits on more lines than one are single digits, each in its box: `1200` and
  /// a digit below it are two figures.
  private static func isAlone(_ five: Range<Int>, with date: Range<Int>, _ chars: [Character])
    -> Bool
  {
    isEdge(from: date.lowerBound - 1, by: -1, chars) && isEdge(from: five.upperBound, by: 1, chars)
      && chars[date.upperBound..<five.lowerBound].allSatisfy {
        $0.isWhitespace || OCRConfusables.isLine($0)
      }
      && (!chars[five].contains(where: \.isNewline)
        || !five.dropLast().contains { isTrueDigit($0, chars) && isTrueDigit($0 + 1, chars) })
  }

  /// Only whitespace, and one line at most, stand between `start` and the end of its line.
  private static func isEdge(from start: Int, by step: Int, _ chars: [Character]) -> Bool {
    var i = start
    var lines = 0
    while chars.indices.contains(i), !chars[i].isNewline {
      if OCRConfusables.isLine(chars[i]), lines == 0 {
        lines = 1
      } else if !chars[i].isWhitespace {
        return false
      }
      i += step
    }
    return true
  }

  /// The next line, or the one after it, holds a label for `five`. No line down to there holds a
  /// true digit outside a note in brackets, so none is a page marker. A label that ends in
  /// `followed` has five digits in a row directly after it and means those.
  private static func isAboveItsHeading(
    _ five: Range<Int>, _ followed: Set<Int>, _ chars: [Character]
  ) -> Bool {
    var end = five.upperBound
    while end < chars.count, !chars[end].isNewline { end += 1 }
    for _ in 1...2 where end < chars.count {
      let start = end + 1
      end = start
      while end < chars.count, !chars[end].isNewline { end += 1 }
      if BracketNote.hasDigitOutside(in: Array(chars[start..<end])) { return false }
      if IDLabel.namesLastFiveDigits(in: start..<end, notEndingAt: followed, chars) { return true }
    }
    return false
  }
}
