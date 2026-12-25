import Foundation

@testable import Redaction

/// The printed forms of pipeline 2.2 and 2.4 that are more than one run of 11 digits, written
/// from the text of the document: a heading between the parts, a box for each digit, the last
/// five digits alone. Holds generated numbers: assert on booleans and counts only.
extension SlowSearch {
  /// Character offsets of everything these forms remove.
  static func printedForms(in text: String) -> Set<Range<Int>> {
    let chars = Array(text)
    return Set(
      partsAroundAHeading(chars) + rowsOfSingleDigits(text, chars) + partsAroundASign(chars)
        + validNumbersAroundASign(chars) + lastFiveAlone(chars))
  }

  // The classes of characters of 2.2, for regular expressions.
  private static let breaks = "\\r\\n\\x0B\\x0C\\x85\\u2028\\u2029"
  private static let space = "[\\t\\p{Zs}]"
  private static let spaceOrBreak = "[\\t\\p{Zs}\(breaks)]"
  private static let lineCharacter = "[|Il!]"
  private static let separator =
    "[\\t\\p{Zs}\(breaks).\\-\\u2013/:\\u2010\\u2011\\u2012\\u2014\\u2212]"
  private static let lineBreak = "(?:\\r\\n|\\r(?!\\n)|[\\n\\x0B\\x0C\\x85\\u2028\\u2029])"
  /// A note in brackets, and a line that has no true digit outside such notes.
  private static let note = "\\([^()\(breaks)]{0,20}\\)"
  private static let words = "(?:\(note)|[^0-9\(breaks)])*"

  // MARK: 2.2, a heading between the parts

  private static func partsAroundAHeading(_ chars: [Character]) -> [Range<Int>] {
    let edge = "\(space)*\(lineCharacter)?\(space)*"
    let between = "\\A\(edge)\(lineBreak)\(words)\(lineBreak)\(edge)\\z"
    let sixes = rows(of: 6, chars).filter { !isTrue($0.lowerBound - 1, chars) }
    let fives = rows(of: 5, chars).filter { !isTrue($0.upperBound, chars) }
    var found: [Range<Int>] = []
    for six in sixes {
      for five in fives where five.lowerBound > six.upperBound {
        let positions = Array(six) + Array(five)
        guard String(chars[six.upperBound..<five.lowerBound]).matches(between),
          positions.filter({ isTrue($0, chars) }).count >= 8,
          NorwegianIDChecksum.isValid(positions.map { value($0, chars)! })
        else { continue }
        found += [six, five]
      }
    }
    return found
  }

  /// Every place where `count` digit-like characters stand in a row, no part of a valid date.
  private static func rows(of count: Int, _ chars: [Character]) -> [Range<Int>] {
    let dates = validDates(chars)
    return chars.indices.dropLast(count - 1).map { $0..<$0 + count }.filter { row in
      row.allSatisfy { value($0, chars) != nil } && !dates.contains { $0.overlaps(row) }
    }
  }

  private static func isTrue(_ i: Int, _ chars: [Character]) -> Bool {
    chars.indices.contains(i) && isTrueDigit(chars[i])
  }

  // MARK: 2.2, one box for each digit

  private static func rowsOfSingleDigits(_ text: String, _ chars: [Character]) -> [Range<Int>] {
    let between = "(?:\(spaceOrBreak)+|\(spaceOrBreak)*\(lineCharacter)\(spaceOrBreak)*)"
    let row = "(?<![0-9])[0-9](?![0-9])(?:\(between)[0-9](?![0-9])){8,}"
    return text.offsets(of: row).compactMap { whole in
      var left = whole.filter { isTrueDigit(chars[$0]) }
      if !hasLabel(before: whole.lowerBound, chars) {
        while true {
          if isDate(left.prefix(8), chars), !isNumber(left.prefix(11), chars) {
            left.removeFirst(8)
          } else if isDate(left.suffix(8), chars), !isNumber(left.suffix(11), chars) {
            left.removeLast(8)
          } else {
            break
          }
        }
      }
      return left.count >= 9 ? left.first!..<left.last! + 1 : nil
    }
  }

  // MARK: P161, P163 and P170, a sign after the sixth digit, one part or both in boxes

  /// d a single digit, a another digit in a box, D that letter, j a line, s whitespace, n a line
  /// break, x anything else. The digits of a boxed date with signs between its parts are x.
  private static func boxKinds(_ chars: [Character]) -> String {
    let kinds = String(
      chars.indices.map { i -> Character in
        func touches(_ beside: Int) -> Bool {
          chars.indices.contains(beside) && (chars[beside].isLetter || chars[beside].isNumber)
        }
        if chars[i].isNewline { return "n" }
        if chars[i].isWhitespace { return "s" }
        if lines.contains(chars[i]) { return "j" }
        if isTrueDigit(chars[i]) { return isTrue(i - 1, chars) || isTrue(i + 1, chars) ? "x" : "d" }
        guard digitOf[chars[i]] != nil, !touches(i - 1), !touches(i + 1) else { return "x" }
        return chars[i] == "D" ? "D" : "a"
      })
    // The same text with the digit of every box and a sign for every separator that is no space.
    let read = String(
      zip(chars, kinds).map { c, kind in
        if "daD".contains(kind) { return Character(String(digitOf[c] ?? c.wholeNumberValue!)) }
        if "jsn".contains(kind) { return kind }
        return (separators.contains(c) ? "-" : "x")
      })
    let day = "(?:0\(boxGap)[1-9]|[12]\(boxGap)[0-9]|3\(boxGap)[01])"
    let month = "(?:0\(boxGap)[1-9]|1\(boxGap)[0-2])"
    let year = "(?:1\(boxGap)9|2\(boxGap)0)\(boxGap)[0-9]\(boxGap)[0-9]"
    let mark = "[sn]*-[sn]*"
    var result = Array(kinds)
    for start in chars.indices {
      let rest = String(Array(read)[start...])
      for date in rest.offsets(of: "\\A\(day)\(mark)\(month)\(mark)\(year)") {
        for i in date where "daD".contains(result[start + i]) { result[start + i] = "x" }
      }
    }
    return String(result)
  }

  private static let separators: Set<Character> = [
    ".", "-", "\u{2013}", "/", ":", "\u{2010}", "\u{2011}", "\u{2012}", "\u{2014}", "\u{2212}",
  ]
  private static let boxGap = "(?:[sn]+|[sn]*j[sn]*(?:j[sn]*j[sn]*)?)"

  private static func partsAroundASign(_ chars: [Character]) -> [Range<Int>] {
    guard chars.contains(where: boxSigns.contains) else { return [] }
    let kinds = Array(boxKinds(chars))
    let edge = "[sn]*(?:j[sn]*(?:j[sn]*j[sn]*)?)?"
    let dates = validDates(chars)
    func digits(_ places: some Sequence<Int>) -> String {
      places.map { String(digitOf[chars[$0]] ?? chars[$0].wholeNumberValue!) }.joined()
    }
    func isDate(_ places: some Sequence<Int>) -> Bool { digits(places).matches(eightDigitDate) }
    func isSolid(_ range: Range<Int>) -> Bool {
      range.allSatisfy { value($0, chars) != nil } && !dates.contains { $0.overlaps(range) }
    }
    func boxes(_ range: Range<Int>) -> [Int] { range.filter { "daD".contains(kinds[$0]) } }

    return chars.indices.filter { boxSigns.contains(chars[$0]) && !isBehindADate($0, chars) }
      .flatMap { sign -> [Range<Int>] in
        // The places of each reading of the two sides.
        var before = chars.indices.prefix(sign).filter { start in
          start + 6 <= sign && isSolid(start..<start + 6) && !isTrue(start - 1, chars)
            && String(kinds[(start + 6)..<sign]).matches("\\A\(edge)\\z")
        }.map { (places: Array($0..<$0 + 6), isBoxed: false) }
        if let row = String(kinds[..<sign])
          .offsets(of: "(?:[daD]\(boxGap))*[daD]\(edge)\\z").first,
          !isDate(boxes(row).suffix(8))
        {
          var places = boxes(row)
          while isDate(places.prefix(8)) { places.removeFirst(8) }
          before.append((Array(places.drop { kinds[$0] == "D" }), true))
        }
        var behind = chars.indices.dropFirst(sign + 1).filter { start in
          start + 5 <= chars.count && isSolid(start..<start + 5) && !isTrue(start + 5, chars)
            && String(kinds[(sign + 1)..<start]).matches("\\A\(edge)\\z")
        }.map { (places: Array($0..<$0 + 5), isBoxed: false) }
        if let found = String(kinds[(sign + 1)...])
          .offsets(of: "\\A\(edge)[daD](?:\(boxGap)[daD])*").first
        {
          var places = boxes(sign + 1..<sign + 1 + found.upperBound)
          if !beginsWithADate(places, digits(places), chars) {
            while isDate(places.suffix(8)) { places.removeLast(8) }
            while let last = places.last, kinds[last] == "D" { places.removeLast() }
            behind.append((places, true))
          }
        }
        return before.flatMap { before in
          behind.compactMap { behind -> Range<Int>? in
            let (six, five) = (before.places.suffix(6), behind.places.prefix(5))
            guard before.isBoxed || behind.isBoxed, let first = six.first, let last = five.last,
              (six + five).filter({ isTrue($0, chars) }).count >= 8
            else { return nil }
            let areBoxed = before.isBoxed && behind.isBoxed
            let isLabelled =
              areBoxed || !middleSigns.contains(chars[sign])
              ? hasLabel(before: first, chars) : isDirectlyAfterALabel(first, chars)
            if six.count + five.count == 11 {
              let number = digits(six + five).map { $0.wholeNumberValue! }
              return isLabelled || NorwegianIDChecksum.isValid(number) ? first..<last + 1 : nil
            }
            let all = before.places + behind.places
            guard areBoxed, isLabelled, six.count > 3, five.count > 2, six.count + five.count > 8
            else { return nil }
            guard all.count <= 11 else { return first..<last + 1 }
            // A 1 at either end that was read as a letter, a word of its own.
            let start =
              six.count == 6
              ? nil
              : String(chars[..<all[0]]).offsets(of: "(?<=\\A|\(spaceOrBreak))[lI!]\(space)+\\z")
                .first
            let end =
              five.count == 5
              ? nil
              : String(chars[(all.last! + 1)...])
                .offsets(of: "\\A\(space)+[lI!](?=\\z|\(spaceOrBreak))").first
            return (start?.lowerBound ?? all[0])..<all.last! + 1 + (end?.upperBound ?? 0)
          }
        }
      }
  }

  /// `digits` are those at `places`. Counted is the row up to the end of the line, if five or more
  /// stand on one.
  private static func beginsWithADate(
    _ places: [Int], _ digits: String, _ chars: [Character]
  ) -> Bool {
    let line = places.prefix { !chars[places[0]..<$0].contains(where: \.isNewline) }
    let own = digits.prefix(line.count >= 5 ? line.count : places.count)
    let day = "(?:0[1-9]|[12][0-9]|3[01])(?:0[1-9]|1[0-2])"
    return String(own).matches("\\A\(day)(?:[0-9]{2}\\z|(?:19|20)[0-9]{2})")
  }

  /// P170: the six and the five single digits nearest to a sign, true digits only, whatever stands
  /// beside them, with a valid checksum. Not behind a date, also when a letter was read in it.
  private static func validNumbersAroundASign(_ chars: [Character]) -> [Range<Int>] {
    let kinds = chars.indices.map { i -> Character in
      if chars[i].isWhitespace { return "s" }
      if lines.contains(chars[i]) { return "j" }
      return isTrue(i, chars) && !isTrue(i - 1, chars) && !isTrue(i + 1, chars) ? "d" : "x"
    }
    let gap = "(?:s+|s*js*)"
    return chars.indices.compactMap { sign in
      guard boxSigns.contains(chars[sign]),
        let six = String(kinds[..<sign]).offsets(of: "d(?:\(gap)d){5}s*j?s*\\z").first,
        let row = String(kinds[(sign + 1)...]).offsets(of: "\\As*j?s*d(?:\(gap)d){4,}").first,
        !isBehindADate(sign, chars)
      else { return nil }
      let before = six.filter { kinds[$0] == "d" }
      let behind = row.map { sign + 1 + $0 }.filter { kinds[$0] == "d" }
      let number = (before + behind.prefix(5)).map { chars[$0].wholeNumberValue! }
      guard !beginsWithADate(behind, String(behind.map { chars[$0] }), chars),
        NorwegianIDChecksum.isValid(number), !isBehindAMisreadDate(sign, chars)
      else { return nil }
      return before[0]..<behind[4] + 1
    }
  }

  /// The last eight boxes before `sign` are ddmmyyyy.
  private static func isBehindAMisreadDate(_ sign: Int, _ chars: [Character]) -> Bool {
    let row = String(boxKinds(chars).prefix(sign))
      .offsets(of: "(?:[daD]\(boxGap)){7}[daD][sn]*j?[sn]*\\z").first
    let places = (row ?? 0..<0).filter { digitOf[chars[$0]] != nil || isTrue($0, chars) }
      .filter { !lines.contains(chars[$0]) }
    return places.map { String(digitOf[chars[$0]] ?? chars[$0].wholeNumberValue!) }.joined()
      .matches(eightDigitDate)
  }

  private static let eightDigitDate =
    "\\A(?:0[1-9]|[12][0-9]|3[01])(?:0[1-9]|1[0-2])(?:19|20)[0-9]{2}\\z"

  private static func isDirectlyAfterALabel(_ start: Int, _ chars: [Character]) -> Bool {
    labels(pipelineLabels, in: chars).contains { isDirectlyAfterLabel($0.upperBound, start, chars) }
  }

  /// Only separators, one line break and one line at most stand between a label that ends at `end`
  /// and `start`, and notes in brackets on the line of the label.
  private static func isDirectlyAfterLabel(_ end: Int, _ start: Int, _ chars: [Character]) -> Bool {
    guard end <= start else { return false }
    let gap = String(chars[end..<start])
    let notes = gap.offsets(of: note)
    let rest = gap.enumerated().filter { i, _ in !notes.contains { $0.contains(i) } }.map(\.1)
    let onTheLine = gap.prefix { !$0.isNewline }.count
    return notes.allSatisfy { $0.upperBound <= onTheLine } && rest.filter(\.isNewline).count <= 1
      && String(rest).matches("\\A\(separator)*\(lineCharacter)?\(separator)*\\z")
  }

  /// A date with a four-digit year, in whatever way it is written, ends right before `end`.
  static func isBehindADate(_ end: Int, _ chars: [Character]) -> Bool {
    let mark = "(?:\(separator)|\(lineCharacter))*"
    let digits = ["(?:0", "[1-9]|[12]", "[0-9]|3", "[01])", "(?:0", "[1-9]|1", "[0-2])"]
    let day = digits[..<4].joined(separator: mark)
    let month = digits[4...].joined(separator: mark)
    let year = "(?:1\(mark)9|2\(mark)0)\(mark)[0-9]\(mark)[0-9]"
    return String(chars[..<end])
      .matches("\(day)\(mark)\(month)\(mark)\(year)\(mark)\\z")
  }

  private static func isDate(_ positions: ArraySlice<Int>, _ chars: [Character]) -> Bool {
    String(positions.map { chars[$0] })
      .matches("\\A(0[1-9]|[12][0-9]|3[01])(0[1-9]|1[0-2])(19|20)[0-9]{2}\\z")
  }

  private static func isNumber(_ positions: ArraySlice<Int>, _ chars: [Character]) -> Bool {
    NorwegianIDChecksum.isValid(positions.map { chars[$0].wholeNumberValue! })
  }

  // MARK: 2.2, a valid date

  private static let validDate =
    "(?<![0-9])(?:0[1-9]|[12][0-9]|3[01])\\.(?:0[1-9]|1[0-2])\\.(?:19|20)[0-9]{2}(?![0-9])"

  /// Character offsets of every valid date.
  static func validDates(_ chars: [Character]) -> [Range<Int>] {
    String(chars).offsets(of: validDate)
  }

  // MARK: 2.4, the last five digits alone

  private static func lastFiveAlone(_ chars: [Character]) -> [Range<Int>] {
    let fives = rows(of: 5, chars).filter { five in
      five.filter { isTrue($0, chars) }.count >= 4 && !isTrue(five.lowerBound - 1, chars)
        && !isTrue(five.upperBound, chars) && chars[five.lowerBound] != "|"
        && chars[five.upperBound - 1] != "|"
    }
    let labels = labels(lastFiveLabels, in: chars)
    let dates = validDates(chars)

    /// `five` stands directly after what ends at `end`.
    func isDirectlyAfter(_ end: Int, _ five: Range<Int>) -> Bool {
      guard end <= five.lowerBound else { return false }
      let gap = chars[end..<five.lowerBound]
      return gap.filter(\.isNewline).count <= 1
        && String(gap).matches("\\A\(separator)*\(lineCharacter)?\(separator)*\\z")
    }
    func isDirectlyAfterLabel(_ end: Int, _ start: Int) -> Bool {
      Self.isDirectlyAfterLabel(end, start, chars)
    }
    let labelled = labels.flatMap { label in
      chars.indices.dropFirst(label.upperBound)
        .filter { value($0, chars) != nil && isDirectlyAfterLabel(label.upperBound, $0) }
        .flatMap { splitFives(from: $0, chars) }
    }
    let inBrackets = fives.filter { five in
      guard let open = chars[..<five.lowerBound].lastIndex(of: "(") else { return false }
      return String(chars[open..<five.lowerBound]).matches("\\A\\(\(space)*\\z")
        && String(chars[five.upperBound...]).matches("\\A\(space)*\\)")
        && labels.contains { isDirectlyAfterLabel($0.upperBound, open) }
    }
    let eightDigits = String(chars).offsets(
      of: "(?<![0-9])(?:0[1-9]|[12][0-9]|3[01])(?:0[1-9]|1[0-2])(?:19|20)[0-9]{2}(?![0-9])")
    let dated = fives.filter { five in
      (dates + eightDigits).contains {
        isDirectlyAfter($0.upperBound, five) && hasLabel(before: $0.lowerBound, chars)
      }
    }
    let idLabels = Self.labels(pipelineLabels, in: chars)
    let labelledDates = (dates + eightDigits).filter { date in
      idLabels.contains {
        isDirectlyAfterLabel($0.upperBound, date.lowerBound)
          && !chars[$0.upperBound..<date.lowerBound].contains(where: \.isNewline)
      }
    }
    let splitBehindADate = labelledDates.flatMap { date in
      chars.indices.dropFirst(date.upperBound)
        .filter { value($0, chars) != nil && isDirectlyAfter(date.upperBound, $0..<$0 + 1) }
        .flatMap { splitFives(from: $0, chars) }
    }

    // Above their heading.
    let breaks = chars.indices.filter { chars[$0].isNewline }
    let lines = zip([-1] + breaks, breaks + [chars.count]).map { $0 + 1..<$1 }
    let edge = "\(space)*\(lineCharacter)?\(space)*"
    let above = fives.filter { five in
      let own = lines.firstIndex {
        $0.lowerBound <= five.lowerBound && five.upperBound <= $0.upperBound
      }!
      let before = String(chars[lines[own].lowerBound..<five.lowerBound])
      let after = String(chars[five.upperBound..<lines[own].upperBound])
      let gap = "\(separator)*\(lineCharacter)?\(separator)*"
      guard before.matches("\\A\(edge)(?:\(validDate)\(gap))?\\z"), after.matches("\\A\(edge)\\z")
      else { return false }
      let words = lines.dropFirst(own + 1).prefix(2).prefix { line in
        String(chars[line]).matches("\\A\(words)\\z")
      }
      return words.contains { line in
        let readings = labels.filter {
          line.lowerBound <= $0.lowerBound && $0.upperBound <= line.upperBound
        }
        // Readings that begin at one place are one label.
        return Dictionary(grouping: readings, by: \.lowerBound).values.contains { label in
          !label.contains { reading in
            fives.contains { isDirectlyAfterLabel(reading.upperBound, $0.lowerBound) }
          }
        }
      }
    }
    // The label ends the line above, and nothing else stands with the date and the five.
    let belowALabel = (dates + eightDigits).filter { date in
      let start = (chars[..<date.lowerBound].lastIndex(where: \.isNewline) ?? -1) + 1
      return String(chars[start..<date.lowerBound]).matches(
        "\\A\(space)*\(lineCharacter)?\(space)*\\z")
        && idLabels.contains {
          isDirectlyAfterLabel($0.upperBound, date.lowerBound)
            && chars[$0.upperBound..<date.lowerBound].contains(where: \.isNewline)
        }
    }.flatMap { date in
      chars.indices.dropFirst(date.upperBound).filter { start in
        let gap = chars[date.upperBound..<start]
        return value(start, chars) != nil && gap.filter(\.isNewline).count <= 1
          && String(gap).matches("\\A\(spaceOrBreak)*\(lineCharacter)?\(spaceOrBreak)*\\z")
      }.flatMap { splitFives(from: $0, chars) }.filter { five in
        let isBoxes = !String(chars[five]).matches("[0-9]{2}")
        return (isBoxes || !chars[five].contains(where: \.isNewline))
          && String(chars[five.upperBound...].prefix { !$0.isNewline })
            .matches("\\A\(space)*\(lineCharacter)?\(space)*\\z")
      }
    }
    let split = (labelled + splitBehindADate + belowALabel)
      .filter { five in !dates.contains { $0.overlaps(five) } }
    return split + inBrackets + dated + above
  }

  /// Five digits that begin at `start`, in a row or split, but no amount (`12 345`).
  private static func splitFives(from start: Int, _ chars: [Character]) -> [Range<Int>] {
    // d a true digit, a another digit, i a line that is read as a digit, b that for `|`, j a line
    // that is no digit, s whitespace.
    let kinds = String(
      chars.indices.map { i -> Character in
        if isTrueDigit(chars[i]) { return "d" }
        let isLine = lines.contains(chars[i])
        if value(i, chars) != nil { return !isLine ? "a" : chars[i] == "|" ? "b" : "i" }
        return isLine ? "j" : chars[i].isWhitespace ? "s" : "x"
      })
    let gap = "s*[ibj]?s*"
    let five = "\\A[dai](?:\(gap)[daib]){3}\(gap)[dai]\\z"
    let amount = "\\A[daib]{2}s+[daib]{3}\\z"
    /// One more single digit follows, on the same line if the five stand on one line.
    func goesOn(_ range: Range<Int>) -> Bool {
      let isOnOneLine = !chars[range].contains(where: \.isNewline)
      let rest = chars[range.upperBound...].prefix { !isOnOneLine || !$0.isNewline }.indices
      return String(Array(kinds)[rest]).matches("\\A\(gap)d(?!d)")
    }
    guard !isTrue(start - 1, chars) else { return [] }
    let ends = (start...chars.count).prefix { end in
      (start..<end).count(where: { isTrue($0, chars) }) <= 5
    }
    return ends.map { start..<$0 }.filter { range in
      let seen = String(Array(kinds)[range])
      return seen.count(where: { $0 == "d" }) >= 4 && !isTrue(range.upperBound, chars)
        && seen.matches(five) && !seen.matches(amount) && !(range.count > 5 && goesOn(range))
    }
  }

  // MARK: 2.4, labels

  private static let lastFiveLabels = [
    "personnummer", "personnummeret", "personnr", "pers.nr", "p.nr", "pnr", "pers. nr", "pers nr",
    "person nr", "p. nr",
  ]

  /// An ID label ends in the 40 characters before `start`, on the same or the previous line.
  static func hasLabel(before start: Int, _ chars: [Character]) -> Bool {
    let breaks = chars[..<start].indices.filter { chars[$0].isNewline }
    let from = breaks.count < 2 ? 0 : breaks[breaks.count - 2] + 1
    return labels(pipelineLabels, in: chars).contains {
      $0.lowerBound >= from && $0.upperBound <= start && $0.upperBound > start - 40
    }
  }

  /// Every place where one of `labels` stands as a word, exact or misread. The same place can be
  /// read in more ways than one.
  static func labels(_ labels: [String], in chars: [Character]) -> [Range<Int>] {
    let starts = chars.indices.filter {
      $0 == 0 || chars[$0 - 1].isWhitespace || "(/.,;!?|:".contains(chars[$0 - 1])
    }
    return labels.flatMap { label in
      let isLong = label.count >= 12 && label.allSatisfy(\.isLetter)
      let spelling = "\\A(?i:\(isLong ? misread(label) : pattern(label)))\\z"
      return starts.flatMap { start in
        (isLong ? [-1, 0, 1] : [0]).map { start..<start + label.count + $0 }
          .filter { $0.upperBound <= chars.count && String(chars[$0]).matches(spelling) }
      }
    }
  }

  private static func pattern(_ label: some StringProtocol) -> String {
    NSRegularExpression.escapedPattern(for: String(label))
      .replacingOccurrences(of: "ø", with: "[øo0ö]").replacingOccurrences(of: " ", with: space)
  }

  /// One character wrong, missing or extra, at every place in turn. It begins and ends with a
  /// letter.
  private static func misread(_ label: String) -> String {
    let forms = (0...label.count).flatMap { i -> [String] in
      let (before, after) = (pattern(label.prefix(i)), label.dropFirst(i))
      let next = pattern(after.dropFirst())
      return [before + "." + next, before + next, before + "." + pattern(after)]
    }
    return "(?=\\p{L})(?:\(forms.joined(separator: "|")))(?<=\\p{L})"
  }
}

extension String {
  fileprivate func matches(_ pattern: String) -> Bool { !offsets(of: pattern).isEmpty }

  /// Character offsets of all matches.
  fileprivate func offsets(of pattern: String) -> [Range<Int>] {
    SlowPatterns.expression(pattern).matches(
      in: self, range: NSRange(startIndex..., in: self)
    ).compactMap {
      Range($0.range, in: self).map {
        distance(
          from: startIndex, to: $0.lowerBound)..<distance(from: startIndex, to: $0.upperBound)
      }
    }
  }
}

/// Compiling a pattern takes longer than using it.
private enum SlowPatterns {
  nonisolated(unsafe) private static let cache = NSCache<NSString, NSRegularExpression>()

  static func expression(_ pattern: String) -> NSRegularExpression {
    if let known = cache.object(forKey: pattern as NSString) { return known }
    let new = try! NSRegularExpression(pattern: pattern)
    cache.setObject(new, forKey: pattern as NSString)
    return new
  }
}
