/// The printed forms of an ID number that are not one run of 11 digits (docs/ai-pipeline.md 2.2
/// and 2.4, rulings P98 to P100): the two parts with a heading between them, a box for each
/// digit, and the last five digits alone. `CandidateScanner` cannot see these.
///
/// What is returned is to be removed: the checksum or the label is already checked. Ranges may
/// overlap.
enum PrintedForms {
  static func ranges(in text: String) -> [Range<String.Index>] {
    let (chars, values, indices) = CandidateScanner.read(text)
    let found =
      partsAroundAHeading(chars, values) + rowsOfSingleDigits(chars) + lastFiveAlone(chars, values)
    return found.map { indices[$0.lowerBound]..<indices[$0.upperBound] }
  }

  private static func isTrueDigit(_ i: Int, _ chars: [Character]) -> Bool {
    chars.indices.contains(i) && CandidateScanner.isTrueDigit(chars[i])
  }

  private static func isLineBreak(_ c: Character) -> Bool { c == "\n" || c == "\r" || c == "\r\n" }

  private static func isWhitespace(_ c: Character) -> Bool {
    CandidateScanner.separatorKind(c) == .whitespace
  }

  // MARK: A heading between the parts (P98)

  /// Six digit-like characters at the end of a line and five at the start of the next line but
  /// one, with a valid checksum and no true digit on the line between, so never a page marker.
  private static func partsAroundAHeading(_ chars: [Character], _ values: [Int?]) -> [Range<Int>] {
    let breaks = chars.indices.filter { isLineBreak(chars[$0]) }
    return zip(breaks, breaks.dropFirst()).flatMap { end, start -> [Range<Int>] in
      guard !chars[end..<start].contains(where: CandidateScanner.isTrueDigit) else { return [] }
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
    func pastWhitespace(_ i: Int) -> Int {
      var i = i
      while chars.indices.contains(i), isWhitespace(chars[i]), !isLineBreak(chars[i]) { i += step }
      return i
    }
    let first = pastWhitespace(start)
    guard chars.indices.contains(first), CandidateScanner.isLineLike(chars[first]) else {
      return [first]
    }
    return [first, pastWhitespace(first + step)]
  }

  private static func isPart(_ range: Range<Int>, _ values: [Int?]) -> Bool {
    range.allSatisfy { values.indices.contains($0) && values[$0] != nil }
  }

  // MARK: One box for each digit (P100)

  /// Nine or more single digits, whatever their checksum. Dates at either end are spared.
  private static func rowsOfSingleDigits(_ chars: [Character]) -> [Range<Int>] {
    var result: [Range<Int>] = []
    var i = 0
    while i < chars.count {
      guard isSingleDigit(i, chars) else {
        i += 1
        continue
      }
      var row = [i]
      while let next = singleDigit(after: row[row.count - 1], chars) { row.append(next) }
      i = row[row.count - 1] + 1
      guard row.count >= 9 else { continue }
      let rest =
        IDLabel.isInWindow(before: row[0], in: chars) ? row[...] : sparingDates(row[...], chars)
      if rest.count >= 9, let first = rest.first, let last = rest.last {
        result.append(first..<last + 1)
      }
    }
    return result
  }

  private static func isSingleDigit(_ i: Int, _ chars: [Character]) -> Bool {
    isTrueDigit(i, chars) && !isTrueDigit(i - 1, chars) && !isTrueDigit(i + 1, chars)
  }

  /// The next single digit, when only whitespace and at most one line stand before it.
  private static func singleDigit(after i: Int, _ chars: [Character]) -> Int? {
    var next = i + 1
    var lines = 0
    while next < chars.count {
      if CandidateScanner.isLineLike(chars[next]), lines == 0 {
        lines = 1
      } else if !isWhitespace(chars[next]) {
        break
      }
      next += 1
    }
    return isSingleDigit(next, chars) ? next : nil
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

  // MARK: The last five digits alone (P99, P101)

  /// Five digit-like characters directly after a label that names them, or directly after a date
  /// of birth with an ID label before it, whatever the checksum.
  private static func lastFiveAlone(_ chars: [Character], _ values: [Int?]) -> [Range<Int>] {
    let dates = Set(CandidateScanner.dates(in: chars).map(\.upperBound))
    return chars.indices.map { $0..<$0 + 5 }.filter { five in
      guard isPart(five, values), five.filter({ isTrueDigit($0, chars) }).count >= 4,
        !isTrueDigit(five.lowerBound - 1, chars), !isTrueDigit(five.upperBound, chars),
        let end = endOfWhatStands(before: five.lowerBound, chars)
      else { return false }
      return IDLabel.namesLastFiveDigits(endingAt: end, in: chars)
        || dates.contains(end)
          && IDLabel.isInWindow(before: end - CandidateScanner.dateLength, in: chars)
    }
  }

  /// Steps back over separators, one line break and one line at most. Nil when there are more.
  private static func endOfWhatStands(before start: Int, _ chars: [Character]) -> Int? {
    var end = start
    var lineBreaks = 0
    var lines = 0
    while end > 0 {
      let c = chars[end - 1]
      if isLineBreak(c) {
        lineBreaks += 1
      } else if CandidateScanner.isLineLike(c) {
        lines += 1
      } else if !CandidateScanner.isSeparator(c) {
        break
      }
      guard lineBreaks <= 1, lines <= 1 else { return nil }
      end -= 1
    }
    return end
  }
}
