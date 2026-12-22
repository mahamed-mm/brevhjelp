import CoreGraphics
import Foundation

/// Where the paragraphs of a recognised page start, read from the positions of its lines. Boxes
/// are Vision's: 0 to 1, with the origin at the bottom left.
public enum ParagraphGaps {
  /// The indices of the lines that a paragraph gap comes before, in order: a gap that is larger
  /// than the page's median gap by more than half a line, or a step up to a new column.
  ///
  /// None when the page has fewer than three lines or a box has no height, and none beside a line
  /// without text, which is an empty line already.
  ///
  /// Where most paragraphs are a single line, the median is itself a paragraph gap and none is
  /// found: the page stays one block. The lower quartile would find them, but it would take the
  /// text of a short letter apart line by line when the address above it is set more tightly.
  public static func lineIndices(in page: RecognizedPage) -> [Int] {
    let boxes = page.lines.map(\.boundingBox)
    guard boxes.count >= 3, boxes.allSatisfy({ $0.height > 0 }) else { return [] }
    let halfLine = median(boxes.map(\.height)) / 2
    let isBlank = page.lines.map { $0.string.allSatisfy(\.isWhitespace) }

    // Lines side by side are in neither list: their gap says nothing about the line spacing.
    var columns: [Int] = []
    var below: [(index: Int, gap: CGFloat)] = []
    for index in 1..<boxes.count {
      let (last, next) = (boxes[index - 1], boxes[index])
      let step = last.midY - next.midY
      if step <= -halfLine {
        columns.append(index)
      } else if step >= halfLine {
        below.append((index, last.minY - next.maxY))
      }
    }
    let usual = below.isEmpty ? 0 : median(below.map(\.gap))
    let starts = columns + below.filter { $0.gap > usual + halfLine }.map(\.index)
    return starts.filter { !isBlank[$0 - 1] && !isBlank[$0] }.sorted()
  }

  /// The line ends that a paragraph gap follows: UTF-8 offsets of their line feeds in
  /// `document.joinedText`, in order. Never one beside a page marker.
  public static func lineEnds(in document: RecognizedDocument) -> [Int] {
    var ends: [Int] = []
    var offset = 0
    for page in document.pages {
      if page.number > 1 { offset += "\n\(PageMarker.literal(page: page.number))\n".utf8.count }
      let starts = Set(lineIndices(in: page))
      for (index, line) in page.lines.enumerated() {
        if starts.contains(index) { ends.append(offset) }
        if index > 0 { offset += 1 }
        // In NFC, as the joined text is. No character composes across a line feed.
        offset += line.string.precomposedStringWithCanonicalMapping.utf8.count
      }
    }
    return ends
  }

  /// Of an even number of values the lower middle one, so that a page with as many paragraph
  /// gaps as line gaps still has its paragraphs. `values` is not empty.
  private static func median(_ values: [CGFloat]) -> CGFloat {
    values.sorted()[(values.count - 1) / 2]
  }
}
