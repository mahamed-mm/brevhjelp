import CoreGraphics
import Testing

@testable import DocumentText

private let height: CGFloat = 0.02

/// Boxes from the top of the page down, one more than there are `gaps`. A gap is given in line
/// heights.
private func column(_ gaps: [CGFloat], x: CGFloat = 0.1, top: CGFloat = 0.95) -> [CGRect] {
  var boxes = [CGRect(x: x, y: top - height, width: 0.8, height: height)]
  for gap in gaps {
    boxes.append(boxes[boxes.count - 1].offsetBy(dx: 0, dy: -(1 + gap) * height))
  }
  return boxes
}

private func laidOut(_ boxes: [CGRect]) -> RecognizedPage {
  RecognizedPage(
    number: 1, lines: boxes.map { TextLine(string: "Linje", boundingBox: $0, confidence: 1) })
}

private func starts(_ boxes: [CGRect]) -> [Int] {
  ParagraphGaps.lineIndices(in: laidOut(boxes))
}

@Test func aLargerGapStartsAParagraph() {
  #expect(starts(column([0.2, 0.2, 1.4, 0.2, 0.2, 1.4, 0.2])) == [3, 6])
  // As many paragraph gaps as line gaps, and the smallest page that can have a paragraph.
  #expect(starts(column([0.2, 1.4, 0.2, 1.4])) == [2, 4])
  #expect(starts(column([1.4, 0.2])) == [1])
  // The step is half a line height, whatever the line spacing.
  for spacing: CGFloat in [-0.1, 0.2, 0.7, 1.4] {
    #expect(starts(column([spacing, spacing, spacing + 0.45, spacing])) == [])
    #expect(starts(column([spacing, spacing, spacing + 0.55, spacing])) == [3])
  }
}

@Test func evenSpacingHasNoParagraphs() {
  // Single, 1.5 and double spacing. Vision's boxes are never quite even.
  for spacing: CGFloat in [0.2, 0.7, 1.4] {
    #expect(starts(column(Array(repeating: spacing, count: 9))) == [])
    let uneven = [0, 0.1, -0.1, 0.15, -0.05, 0.1, 0, -0.15, 0.05].map { spacing + $0 }
    #expect(starts(column(uneven)) == [])
  }
}

@Test func sideBySideLinesAreNotParagraphs() {
  // Every row is a label on the left and a value on the right, a little higher or lower.
  func rows(_ boxes: [CGRect]) -> [CGRect] {
    boxes.enumerated().flatMap { index, box in
      let shift = (index.isMultiple(of: 2) ? 0.3 : -0.3) * height
      return [box, box.offsetBy(dx: 0.5, dy: shift)]
    }
  }
  #expect(starts(rows(column([0.4, 0.4, 0.4, 0.4, 0.4]))) == [])
  // The pairs must not count as gaps: they would pull the median down.
  #expect(starts(rows(column([0.4, 0.4, 0.4, 1.8, 0.4]))) == [8])
  #expect(starts(rows(column([0.4])) + column([0.4, 0.4], top: 0.95 - 2.8 * height)) == [])
}

@Test func aNewColumnStartsAParagraph() {
  let left = column([0.2, 0.2, 0.2, 0.2])
  #expect(starts(left + column([0.2, 0.2], x: 0.55)) == [5])
  // Higher by a line is enough: an address beside a letterhead.
  #expect(starts(left + column([0.2, 0.2], x: 0.55, top: 0.95 - 3.6 * height)) == [5])
}

@Test func tooFewLinesOrFlatBoxesGiveNoGaps() {
  #expect(starts([]) == [])
  #expect(starts(column([])) == [])
  #expect(starts(column([3])) == [])
  #expect(starts(Array(repeating: .zero, count: 5)) == [])
  let flat = column([0.2, 0.2, 1.4, 0.2]).map {
    CGRect(x: $0.minX, y: $0.minY, width: $0.width, height: 0)
  }
  #expect(starts(flat) == [])
}

/// A tilt makes the box of a long line higher than that of a short one, so the gaps between even
/// lines differ.
@Test(arguments: [-1.0, 1.0])
func aSlightlyTiltedPageKeepsItsParagraphs(degrees: Double) {
  let size = CGSize(width: 1240, height: 1754)
  let tilt = CGAffineTransform(rotationAngle: degrees * .pi / 180)
  let widths: [[CGFloat]] = [[1000, 1000, 400], [1000, 980, 1000, 300], [1000, 600]]
  var y: CGFloat = 1600
  var boxes: [CGRect] = []
  for paragraph in widths {
    for width in paragraph {
      let box = CGRect(x: 120, y: y, width: width, height: 36).applying(tilt)
      boxes.append(
        CGRect(
          x: box.minX / size.width, y: box.minY / size.height, width: box.width / size.width,
          height: box.height / size.height))
      y -= 44
    }
    y -= 44
  }
  #expect(starts(boxes) == [3, 7])
}

/// Paragraphs of so many lines, one below the other: the gaps, and where each paragraph starts.
private func text(_ paragraphs: [Int], spacing: CGFloat) -> (gaps: [CGFloat], starts: [Int]) {
  var gaps: [CGFloat] = []
  var starts: [Int] = []
  for lines in paragraphs {
    if !starts.isEmpty { gaps.append(1 + 2 * spacing) }
    starts.append(gaps.count)
    gaps += Array(repeating: spacing, count: lines - 1)
  }
  return (gaps, starts)
}

/// An address of four lines in single spacing above a text in 1.5 or double spacing. The usual
/// gap must be that of the text, also when the letter is short.
@Test(arguments: [[3, 2], [4, 3], [3, 4, 2], [5, 4, 6, 3]])
func aTightAddressLeavesTheTextWhole(paragraphs: [Int]) {
  for spacing: CGFloat in [0.7, 1.4] {
    let body = text(paragraphs, spacing: spacing)
    let page = column([0.1, 0.1, 0.1, 1 + 2 * spacing] + body.gaps)
    #expect(starts(page) == body.starts.map { $0 + 4 })
  }
}

@Test func aLargeHeadingLeavesTheTextWhole() {
  let body = text([4, 3, 5], spacing: 0.2)
  let heading = CGRect(x: 0.1, y: 0.95, width: 0.6, height: 2.5 * height)
  let below = column(body.gaps, top: 0.95 - 1.4 * height)
  #expect(starts([heading] + below) == [1, 5, 8])
}

/// Two paragraphs, ten rows of two cells and one more paragraph.
@Test func aTableLeavesTheTextWhole() {
  func page(rowGap: CGFloat) -> [CGRect] {
    let above = column([0.2, 0.2, 1.4, 0.2])
    let rows = column(Array(repeating: rowGap, count: 9), top: above[4].minY - 1.4 * height)
    let cells = rows.flatMap { [$0, $0.offsetBy(dx: 0.5, dy: 0.1 * height)] }
    return above + cells + column([0.2, 0.2], top: rows[9].minY - 1.4 * height)
  }
  #expect(starts(page(rowGap: 0.2)) == [3, 5, 25])
  // Rows far apart outnumber the lines of the text. No paragraph is found, and none falls apart.
  #expect(starts(page(rowGap: 1)) == [])
}

/// The known limit of the median, met in fixture L20: the page stays one block.
@Test func mostlyOneLineParagraphsStayOneBlock() {
  #expect(starts(column(text([1, 1, 1, 2, 3, 2, 2, 2, 2, 2], spacing: 0.2).gaps)) == [])
  #expect(starts(column(text([1, 1, 2, 1, 1], spacing: 0.2).gaps)) == [])
}

/// An empty line that the recogniser returned is one already.
@Test func aLineWithoutTextIsNotSetApart() {
  let boxes = column([1.4, 0.2, 0.2, 1.4, 1.4, 0.2, 0.2, 1.4])
  let strings = [" ", "a", "b", "c", "", "d", "e", "f", ""]
  let page = RecognizedPage(
    number: 1,
    lines: zip(strings, boxes).map { TextLine(string: $0, boundingBox: $1, confidence: 1) })
  #expect(ParagraphGaps.lineIndices(in: page) == [])
}

/// Letters of two bytes, one that is composed in the joined text, and a page marker before them.
@Test func lineEndsPointIntoTheJoinedText() throws {
  func page(_ number: Int, _ strings: [String]) -> RecognizedPage {
    RecognizedPage(
      number: number,
      lines: zip(strings, column([0.2, 1.4, 0.2])).map {
        TextLine(string: $0, boundingBox: $1, confidence: 1)
      })
  }
  let document = try RecognizedDocument(pages: [
    page(1, ["Få", "a\u{030A} lese", "Ny del", "slutt"]), page(2, ["Øl", "blåbær", "Åse", "eple"]),
  ])
  let text = document.joinedText
  let ends = ParagraphGaps.lineEnds(in: document)
  let after = ends.map { text[text.utf8.index(text.utf8.startIndex, offsetBy: $0)...].prefix(4) }
  #expect(after == ["\nNy ", "\nÅse"])
}
