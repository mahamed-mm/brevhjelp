import Foundation

/// Page and size limits for what is sent for explanation. Characters are counted as Unicode
/// scalars, as the proxy counts them.
public enum PageLimits {
  public static let softCap = 6

  // The proxy refuses anything larger, so these must equal `MAX_PAGES`, `MAX_TEXT_CHARS` and
  // `MAX_BODY_BYTES` in proxy/brevhjelp_proxy/request.py (tools/tests/test_request_limits.py).
  public static let hardCap = 10
  public static let maxCharacters = 40_000
  /// Of the whole encoded request body, which only the code that builds the request can check.
  public static let maxBodyBytes = 49_152

  public static func exceedsSoftCap(_ document: RecognizedDocument) -> Bool {
    document.pageCount > softCap
  }

  /// Drops whole pages from the end until both limits hold. A single page
  /// that is still too long is cut at `budget`, and then stepped back past
  /// anything that may be part of a number (see `droppingCutNumber`).
  /// A `budget` below `maxCharacters` leaves room for text that redaction adds
  /// and for characters of several bytes; at 0 or less the result has no text.
  public static func apply(
    _ document: RecognizedDocument, budget: Int = maxCharacters
  ) -> (document: RecognizedDocument, truncated: Bool) {
    var pages = document.pages
    var truncated = false

    func joinedCount(_ pages: [RecognizedPage]) -> Int {
      RecognizedDocument(validatedPages: pages).joinedText.unicodeScalars.count
    }

    while pages.count > 1 && (pages.count > hardCap || joinedCount(pages) > budget) {
      pages.removeLast()
      truncated = true
    }

    if joinedCount(pages) > budget {
      pages = [cut(pages[0], to: budget)]
      truncated = true
    }
    return (RecognizedDocument(validatedPages: pages), truncated)
  }

  private static func cut(_ page: RecognizedPage, to budget: Int) -> RecognizedPage {
    var kept: [TextLine] = []
    var used = 0
    for line in page.lines {
      let string = line.string.precomposedStringWithCanonicalMapping
      let separator = kept.isEmpty ? 0 : 1
      let remaining = budget - used - separator
      if remaining <= 0 { break }
      let length = string.unicodeScalars.count
      if length <= remaining {
        kept.append(
          TextLine(string: string, boundingBox: line.boundingBox, confidence: line.confidence))
        used += separator + length
      } else {
        kept.append(
          TextLine(
            string: prefix(of: string, scalars: remaining), boundingBox: line.boundingBox,
            confidence: line.confidence))
        break
      }
    }
    return RecognizedPage(
      number: page.number, lines: droppingPartAboveHeading(droppingCutNumber(kept)))
  }

  /// The longest prefix of whole characters with at most `limit` scalars.
  private static func prefix(of string: String, scalars limit: Int) -> String {
    var used = 0
    return String(
      string.prefix { character in
        used += character.unicodeScalars.count
        return used <= limit
      })
  }

  /// The cut runs before redaction, so it must not keep part of an ID number: a kept
  /// 10-digit prefix escapes the checksum path and, unlabelled, the label rule (review M1).
  /// Removes trailing whitespace-separated tokens that hold a digit, or no letter but those that
  /// can be digits read as letters (`lO`, `-S`, R45), across line ends, until the last token is
  /// neither. `D` counts as one: it may have stood before a digit that the cut took. A number
  /// that fitted whole is removed too: the safe direction, and only on a page already cut.
  private static func droppingCutNumber(_ lines: [TextLine]) -> [TextLine] {
    var lines = lines
    while let last = lines.last {
      var string = Substring(last.string)
      while true {
        while let c = string.last, c.isWhitespace { string.removeLast() }
        guard !string.isEmpty else { break }
        let tokenStart =
          string.lastIndex(where: \.isWhitespace).map { string.index(after: $0) }
          ?? string.startIndex
        let token = string[tokenStart...]
        guard
          token.contains(where: \.isNumber)
            || token.allSatisfy({
              !$0.isLetter || $0 == "D" || OCRConfusables.digitValue($0) != nil
            })
        else { break }
        string.removeSubrange(tokenStart...)
      }
      if string.isEmpty {
        lines.removeLast()
        continue
      }
      lines[lines.count - 1] = TextLine(
        string: String(string), boundingBox: last.boundingBox, confidence: last.confidence)
      break
    }
    return lines
  }

  /// Part of an ID number can stand above a heading that the cut has taken, whole or in part, and
  /// then nothing finds it (pipeline 2.2 and 2.4): the first six digits at the end of a line,
  /// with the last five under the heading, or the last five alone, with up to two lines of words
  /// below. They are removed when no line below them has a digit outside a note in brackets.
  /// Other figures stay, such as a date.
  private static func droppingPartAboveHeading(_ lines: [TextLine]) -> [TextLine] {
    let words = lines.indices.reversed().prefix { i in
      // The cut may have taken the end of a note.
      let end = i == lines.count - 1 ? ")" : ""
      return !BracketNote.hasDigitOutside(in: Array(lines[i].string + end))
    }.count
    guard words == 1 || words == 2, lines.count > words else { return lines }
    let index = lines.count - words - 1
    let above = lines[index].string
    var rest = words == 1 ? textBefore(6, trueDigits: 3, endingLine: above) : nil
    if rest == nil, let text = textBefore(5, trueDigits: 4, endingLine: above), isEdgeOrDate(text) {
      rest = text
    }
    guard var rest else { return lines }
    var lines = lines
    let taken = above.dropFirst(rest.count).count { !$0.isWhitespace && !OCRConfusables.isLine($0) }
    // Five digits can be the end of a whole number: without them no rule finds its first six.
    if taken <= 5 {
      if rest.contains(where: isTrueDigit) {
        rest = textBeforeDatePart(rest) ?? rest
      } else if index > 0, let start = textBeforeDatePart(lines[index - 1].string[...]) {
        replace(index, with: rest, in: &lines)
        replace(index - 1, with: start, in: &lines)
        return lines
      } else if index > 1, !BracketNote.hasDigitOutside(in: Array(lines[index - 1].string)),
        let start = textBefore(6, trueDigits: 3, endingLine: lines[index - 2].string)
      {
        replace(index, with: rest, in: &lines)
        replace(index - 2, with: start, in: &lines)
        return lines
      }
    }
    replace(index, with: rest, in: &lines)
    return lines
  }

  /// Gives the line at `index` the text `text`, or removes it when that is empty.
  private static func replace(_ index: Int, with text: Substring, in lines: inout [TextLine]) {
    let line = lines.remove(at: index)
    guard !text.isEmpty else { return }
    lines.insert(
      TextLine(string: String(text), boundingBox: line.boundingBox, confidence: line.confidence),
      at: index)
  }

  /// What stands before the last `count` characters of `line`, when these can all be digits and
  /// no further digit is glued to them. The edge of a box may follow them.
  private static func textBefore(
    _ count: Int, trueDigits: Int, endingLine line: String
  ) -> Substring? {
    var end = trimmed(line[...])
    func endsInPart() -> Bool {
      let part = end.suffix(count)
      return part.count == count
        && part.allSatisfy(canBeDigit)
        && part.count(where: isTrueDigit) >= trueDigits
        && !(end.dropLast(count).last.map(isTrueDigit) ?? false)
    }
    if !endsInPart(), let edge = end.last, OCRConfusables.isLine(edge) {
      end = trimmed(end.dropLast())
    }
    return endsInPart() ? trimmed(end.dropLast(count)) : nil
  }

  /// What stands before the first six digits of a number at the end of `text`: `ddmmyy`, or
  /// pairs with one space or mark between, as in `dd.mm.yy`. The edge of a box or a mark may
  /// follow them. `dd.mm.yyyy` has no such end.
  private static func textBeforeDatePart(_ text: Substring) -> Substring? {
    func withoutMarks(_ text: Substring) -> Substring {
      text[
        ..<(text.lastIndex { $0.isLetter || canBeDigit($0) }.map(text.index(after:))
          ?? text.startIndex)]
    }
    let end = withoutMarks(text)
    var ends = [end]
    if let edge = end.last, OCRConfusables.isLine(edge) {
      ends.append(withoutMarks(end.dropLast()))
    }
    for end in ends {
      for (count, marks) in [(6, []), (8, [2, 5])] {
        let part = Array(end.suffix(count))
        guard part.count == count, part.count(where: isTrueDigit) >= 3,
          !(end.dropLast(count).last.map(isTrueDigit) ?? false),
          part.indices.allSatisfy({
            marks.contains($0) ? !part[$0].isLetter && !part[$0].isNumber : canBeDigit(part[$0])
          })
        else { continue }
        return trimmed(end.dropLast(count))
      }
    }
    return nil
  }

  /// Nothing but the edge of a box, or that and one `dd.mm.yyyy`.
  private static func isEdgeOrDate(_ text: Substring) -> Bool {
    func isEdge(_ text: Substring) -> Bool {
      text.allSatisfy { $0.isWhitespace || OCRConfusables.isLine($0) }
        && text.count(where: OCRConfusables.isLine) <= 1
    }
    guard let lastDigit = text.lastIndex(where: isTrueDigit) else { return isEdge(text) }
    let date = text[...lastDigit].suffix(10)
    return date.count == 10 && date.map { isTrueDigit($0) ? "9" : $0 } == Array("99.99.9999")
      && isEdge(text[..<date.startIndex])
      && text[date.endIndex...].allSatisfy { !$0.isLetter || OCRConfusables.isLine($0) }
  }

  private static func trimmed(_ text: Substring) -> Substring {
    var text = text
    while let c = text.last, c.isWhitespace { text.removeLast() }
    return text
  }

  private static func canBeDigit(_ c: Character) -> Bool {
    isTrueDigit(c) || c == "D" || OCRConfusables.digitValue(c) != nil
  }

  private static func isTrueDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }
}
