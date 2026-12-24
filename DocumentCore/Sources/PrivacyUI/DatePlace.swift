/// Where a date with a year stands in a text, for drawing alone: "Dato: 12." on one line and
/// "12.2026" on the next is read as another date.
///
/// A date is known by its shape, as "23.01.2027", "12. 12. 2026", "23. januar 2027", "Janaayo 23,
/// 2027" and "2027-01-23". Any word can stand for the month, so that no language is left out. If it
/// is not one, a few words stay together that could have been parted, and nothing else happens.
struct DatePlace: Equatable {
  let range: Range<Int>
  /// The only place where it breaks when a line cannot hold it, if the day and the month have room
  /// on a line: before the year, or after a year that comes first. Always at the start of a part of
  /// a word (`LineBreaks.parts`).
  let atYear: Int

  /// From first to last. None goes over the end of a line of the letter.
  static func places(in characters: [Character]) -> [DatePlace] {
    var places: [DatePlace] = []
    var index = 0
    let reader = Reader(characters: characters)
    while index < characters.count {
      guard characters[index].isAlphanumeric else {
        index += 1
        continue
      }
      let isInside =
        index > 1 && separators.contains(characters[index - 1])
        && characters[index - 2].isAlphanumeric && places.last?.range.upperBound != index - 1
      if let place = reader.date(at: index, isInside: isInside) {
        places.append(place)
        index = place.range.upperBound
      } else {
        while index < characters.count, characters[index].isAlphanumeric { index += 1 }
      }
    }
    return places
  }

  private static let separators: Set<Character> = [".", "/", "-", "\u{2013}"]

  private struct Reader {
    let characters: [Character]

    /// `isInside`: what comes before belongs to it, as in "SAK-12.12.2026". Then it is no date.
    func date(at start: Int, isInside: Bool) -> DatePlace? {
      let place =
        if characters[start].isNumber {
          isInside ? nil : dayMonthYear(at: start) ?? dayWordYear(at: start) ?? yearFirst(at: start)
        } else {
          wordDayYear(at: start)
        }
      guard let place, !isAlphanumeric(at: place.range.upperBound) else { return nil }
      return place
    }

    /// "23.01.2027", "12. 12. 2026" and "23/1/27", with the same mark twice.
    private func dayMonthYear(at start: Int) -> DatePlace? {
      guard let day = number(at: start, in: 1...31), day.end < characters.count,
        case let separator = characters[day.end], separators.contains(separator),
        let month = number(at: afterSpaces(day.end + 1), in: 1...12), month.end < characters.count,
        characters[month.end] == separator
      else { return nil }
      let atYear = afterSpaces(month.end + 1)
      if let year = number(at: atYear, in: years) {
        return DatePlace(range: start..<year.end, atYear: atYear)
      }
      // "3. 2. 10" can be anything.
      guard atYear == month.end + 1, let year = number(at: atYear, in: 0...99),
        year.end == atYear + 2, !(isSeparator(at: year.end) && isAlphanumeric(at: year.end + 1))
      else { return nil }
      return DatePlace(range: start..<year.end, atYear: atYear)
    }

    /// "23. januar 2027", "23 January, 2027".
    private func dayWordYear(at start: Int) -> DatePlace? {
      guard let day = number(at: start, in: 1...31) else { return nil }
      let afterDay = after([".", ","], at: day.end)
      let word = afterSpaces(afterDay)
      guard word > day.end, let end = endOfWord(at: word) else { return nil }
      return year(after: end, from: start)
    }

    /// "Janaayo 23, 2027".
    private func wordDayYear(at start: Int) -> DatePlace? {
      guard let end = endOfWord(at: start) else { return nil }
      let afterWord = after(["."], at: end)
      let atDay = afterSpaces(afterWord)
      guard atDay > afterWord, let day = number(at: atDay, in: 1...31) else { return nil }
      return year(after: day.end, from: start)
    }

    private func year(after end: Int, from start: Int) -> DatePlace? {
      let afterMark = after([".", ","], at: end)
      let atYear = afterSpaces(afterMark)
      guard atYear > afterMark, let year = number(at: atYear, in: years) else { return nil }
      return DatePlace(range: start..<year.end, atYear: atYear)
    }

    /// "2027-01-23".
    private func yearFirst(at start: Int) -> DatePlace? {
      guard let year = number(at: start, in: years), isHyphen(at: year.end),
        let month = number(at: year.end + 1, in: 1...12), isHyphen(at: month.end),
        let day = number(at: month.end + 1, in: 1...31)
      else { return nil }
      return DatePlace(range: start..<day.end, atYear: year.end + 1)
    }

    private var years: ClosedRange<Int> { 1900...2099 }

    /// All of the digits that stand there, four at the most.
    private func number(at start: Int, in values: ClosedRange<Int>) -> (value: Int, end: Int)? {
      var (value, end) = (0, start)
      while end < characters.count, characters[end].isNumber {
        guard end < start + 4, let digit = characters[end].wholeNumberValue, digit < 10 else {
          return nil
        }
        value = value * 10 + digit
        end += 1
      }
      return end > start && values.contains(value) ? (value, end) : nil
    }

    /// Of letters alone, three or more.
    private func endOfWord(at start: Int) -> Int? {
      var end = start
      while end < characters.count, characters[end].isLetter { end += 1 }
      return end >= start + 3 ? end : nil
    }

    private func after(_ marks: Set<Character>, at index: Int) -> Int {
      index < characters.count && marks.contains(characters[index]) ? index + 1 : index
    }

    private func afterSpaces(_ index: Int) -> Int {
      var index = index
      while index < characters.count, characters[index].isBreakingSpace,
        !characters[index].isNewline
      { index += 1 }
      return index
    }

    private func isAlphanumeric(at index: Int) -> Bool {
      index < characters.count && characters[index].isAlphanumeric
    }

    private func isSeparator(at index: Int) -> Bool {
      index < characters.count && separators.contains(characters[index])
    }

    private func isHyphen(at index: Int) -> Bool {
      index < characters.count && characters[index] == "-"
    }
  }
}
