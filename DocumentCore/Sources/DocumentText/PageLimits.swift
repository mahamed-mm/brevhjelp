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

  /// The first six digits of an ID number can stand at the end of a line, with a heading below
  /// them and the last five digits under that (pipeline 2.2). The cut may have taken those five,
  /// and then nothing finds the six. They are removed when the last line has no digit; other
  /// figures there stay, such as a date.
  private static func droppingPartAboveHeading(_ lines: [TextLine]) -> [TextLine] {
    guard lines.count >= 2, !lines[lines.count - 1].string.contains(where: isTrueDigit) else {
      return lines
    }
    let above = lines[lines.count - 2]
    var end = Substring(above.string)
    func dropWhitespace() { while let c = end.last, c.isWhitespace { end.removeLast() } }
    func endsInFirstPart() -> Bool {
      let part = end.suffix(6)
      return part.count == 6
        && part.allSatisfy { isTrueDigit($0) || $0 == "D" || OCRConfusables.digitValue($0) != nil }
        && part.count(where: isTrueDigit) >= 3 && !(end.dropLast(6).last.map(isTrueDigit) ?? false)
    }
    dropWhitespace()
    // The edge of a box may follow the digits.
    if !endsInFirstPart(), let edge = end.last, OCRConfusables.digitValue(edge) == 1 {
      end.removeLast()
      dropWhitespace()
    }
    guard endsInFirstPart() else { return lines }
    end.removeLast(6)
    dropWhitespace()
    var lines = lines
    lines[lines.count - 2] = TextLine(
      string: String(end), boundingBox: above.boundingBox, confidence: above.confidence)
    if end.isEmpty { lines.remove(at: lines.count - 2) }
    return lines
  }

  private static func isTrueDigit(_ c: Character) -> Bool { c.isASCII && c.isNumber }
}
