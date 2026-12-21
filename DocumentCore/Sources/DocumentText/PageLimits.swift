import Foundation

/// Page and size limits for what is sent for explanation.
public enum PageLimits {
  public static let softCap = 6
  public static let hardCap = 10
  public static let maxCharacters = 40_000

  public static func exceedsSoftCap(_ document: RecognizedDocument) -> Bool {
    document.pageCount > softCap
  }

  /// Drops whole pages from the end until both limits hold. A single page
  /// that is still too long is cut at `maxCharacters`, and then stepped back
  /// past anything that may be part of a number (see `droppingCutNumber`).
  public static func apply(_ document: RecognizedDocument) -> (
    document: RecognizedDocument, truncated: Bool
  ) {
    var pages = document.pages
    var truncated = false

    func joinedCount(_ pages: [RecognizedPage]) -> Int {
      RecognizedDocument(validatedPages: pages).joinedText.count
    }

    while pages.count > 1 && (pages.count > hardCap || joinedCount(pages) > maxCharacters) {
      pages.removeLast()
      truncated = true
    }

    if joinedCount(pages) > maxCharacters {
      pages = [cut(pages[0])]
      truncated = true
    }
    return (RecognizedDocument(validatedPages: pages), truncated)
  }

  private static func cut(_ page: RecognizedPage) -> RecognizedPage {
    var kept: [TextLine] = []
    var used = 0
    for line in page.lines {
      let string = line.string.precomposedStringWithCanonicalMapping
      let separator = kept.isEmpty ? 0 : 1
      let remaining = maxCharacters - used - separator
      if remaining <= 0 { break }
      if string.count <= remaining {
        kept.append(
          TextLine(string: string, boundingBox: line.boundingBox, confidence: line.confidence))
        used += separator + string.count
      } else {
        kept.append(
          TextLine(
            string: String(string.prefix(remaining)), boundingBox: line.boundingBox,
            confidence: line.confidence))
        break
      }
    }
    return RecognizedPage(number: page.number, lines: droppingCutNumber(kept))
  }

  /// The cut runs before redaction, so it must not keep part of an ID number: a kept
  /// 10-digit prefix escapes the checksum path and, unlabelled, the label rule (review M1).
  /// Removes trailing whitespace-separated tokens that hold a digit, hold no letter at all
  /// (separators such as `-` or `.`), or are made only of OCR confusables (`lO`, `S`: digits
  /// read as letters, R45), across line ends, until the last token is none of these. A number that fitted whole is removed too: the safe direction, and only
  /// on a page already cut.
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
          token.contains(where: \.isNumber) || !token.contains(where: \.isLetter)
            || token.allSatisfy({ OCRConfusables.digitValue($0) != nil })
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
}
