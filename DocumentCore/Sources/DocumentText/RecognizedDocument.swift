import CoreGraphics
import Foundation

/// One recognised line of text with its position on the page.
public struct TextLine: Sendable, Equatable {
  public let string: String
  public let boundingBox: CGRect
  public let confidence: Float

  public init(string: String, boundingBox: CGRect, confidence: Float) {
    self.string = string
    self.boundingBox = boundingBox
    self.confidence = confidence
  }
}

/// One recognised page. `number` is 1-based.
public struct RecognizedPage: Sendable, Equatable {
  public let number: Int
  public let lines: [TextLine]

  public init(number: Int, lines: [TextLine]) {
    self.number = number
    self.lines = lines
  }

  /// The lines joined with a line feed.
  public var text: String {
    lines.map(\.string).joined(separator: "\n")
  }
}

public enum DocumentTextFailure: Error, Sendable, Equatable {
  case invalidPageNumbers
}

/// All recognised pages of a letter. Holds letter content: not Codable, and
/// its description gives counts only.
public struct RecognizedDocument: Sendable, Equatable, CustomStringConvertible,
  CustomDebugStringConvertible
{
  public let pages: [RecognizedPage]

  /// Pages must be numbered 1...n consecutively, in order. An empty array is invalid.
  public init(pages: [RecognizedPage]) throws(DocumentTextFailure) {
    guard !pages.isEmpty, pages.enumerated().allSatisfy({ $0.element.number == $0.offset + 1 })
    else { throw .invalidPageNumbers }
    self.pages = pages
  }

  /// For callers that have already guaranteed valid numbering.
  init(validatedPages pages: [RecognizedPage]) {
    self.pages = pages
  }

  public var pageCount: Int { pages.count }

  /// Page texts joined as `A\n— Page 2 —\nB` (no marker before page 1), in NFC.
  public var joinedText: String {
    var out = ""
    for (index, page) in pages.enumerated() {
      if index > 0 {
        out += "\n" + PageMarker.literal(page: page.number) + "\n"
      }
      out += page.text
    }
    return out.precomposedStringWithCanonicalMapping
  }

  public var description: String {
    "RecognizedDocument(pages: \(pageCount), characters: \(joinedText.count))"
  }

  public var debugDescription: String { description }
}
