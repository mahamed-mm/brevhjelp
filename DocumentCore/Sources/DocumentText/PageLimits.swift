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
  /// that is still too long is cut at `maxCharacters`.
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
    return RecognizedPage(number: page.number, lines: kept)
  }
}
