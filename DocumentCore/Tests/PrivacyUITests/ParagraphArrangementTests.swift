import CoreGraphics
import Testing

@testable import PrivacyUI

/// The system asks a layout for its size in the room there is, and later places it in that size.
/// If the lines are not the same both times, the last one is drawn over what follows (P66).
@Suite struct ParagraphArrangementTests {
  /// Always the same numbers, so that a failure can be repeated.
  private struct Numbers {
    var state: UInt64
    mutating func next(_ range: ClosedRange<Int>) -> Int {
      state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return range.lowerBound + Int((state >> 33) % UInt64(range.count))
    }
  }

  /// A paragraph as a screen with `scale` pixels to a point measures it: in halves or thirds.
  private struct Paragraph {
    var items: [ParagraphArrangement.Item] = []
    let style: ParagraphArrangement.Style
    let scale: CGFloat

    init(number: Int, scale: CGFloat) {
      var numbers = Numbers(state: UInt64(number + 1) &* 7919)
      func points(_ pixels: Int) -> CGFloat { CGFloat(pixels) / scale }
      let hasChip = number % 2 == 0
      self.scale = scale
      style = ParagraphArrangement.Style(
        space: CGSize(width: points(numbers.next(9...27)), height: points(61)),
        lineSpacing: 3, chipLineSpacing: 2, isRightToLeft: number % 5 == 0)
      for index in 0..<numbers.next(6...30) {
        var gap = FlowGap(spaces: 1)
        switch numbers.next(0...11) {
        case 0: gap = FlowGap(lines: numbers.next(1...2))
        case 1...3: gap = FlowGap(spaces: 1, bond: .number)
        case 4...6: gap = FlowGap(bond: .word)
        case 7: gap = FlowGap(spaces: 1, bond: .year)
        default: break
        }
        let isChip = hasChip && numbers.next(0...7) == 0
        // One in ten is wider than a narrow paragraph.
        let isLong = isChip || numbers.next(0...9) == 0
        let width = points(isLong ? numbers.next(240...1000) : numbers.next(12...330))
        items.append(
          ParagraphArrangement.Item(
            gap: index == 0 || isChip ? FlowGap(spaces: index == 0 ? 0 : 1) : gap, isChip: isChip,
            size: ParagraphArrangement.Size(
              width: width, height: points(isChip ? 85 : 61), baseline: points(isChip ? 61 : 49))))
      }
    }

    func arranged(in width: CGFloat) -> ParagraphArrangement {
      ParagraphArrangement(items, width: width, style: style) { index, offered in
        // As a text: it gets higher, and takes only what its longest line needs.
        let size = items[index].size
        let longest = max((offered * 0.93 * scale).rounded(.down) / scale, 1)
        let lines = (size.width / longest).rounded(.up)
        return ParagraphArrangement.Size(
          width: longest, height: size.height * lines,
          baseline: size.height * (lines - 1) + size.baseline)
      }
    }
  }

  @Test(arguments: [3, 2] as [CGFloat])
  func aParagraphIsPlacedAsItIsMeasured(scale: CGFloat) {
    var faults: [String] = []
    var (wrapped, tooWide, count) = (0, 0, 0)
    for number in 0..<60 {
      let paragraph = Paragraph(number: number, scale: scale)
      for step in 0..<60 {
        // Halves, thirds, and what is left when a screen is divided.
        let width = 70 + CGFloat(step) * [16 / 3, 5.5, 5.2][step % 3]
        let measured = paragraph.arranged(in: width)
        count += 1
        if (measured.places.last?.line ?? 0) > 0 { wrapped += 1 }
        if measured.places.contains(where: { $0.offered != nil }) { tooWide += 1 }
        // The system may move an edge to a pixel, so it can be off by almost one.
        let pixel = 0.98 / scale
        for off in [0, pixel, -pixel] {
          let placed = paragraph.arranged(in: measured.size.width + off)
          if placed != measured {
            faults.append(
              """
              paragraph \(number) in \(width): \(measured.places.last?.line ?? 0) lines and \
              \(measured.size), placed \(off) off: \(placed.places.last?.line ?? 0) and \
              \(placed.size)
              """)
          }
        }
      }
    }
    #expect(faults.isEmpty, "\(faults.count) of \(count * 3), as \(faults.prefix(3))")
    // The cases that matter are there.
    #expect(wrapped > count / 2 && tooWide > count / 4)
  }

  /// Words that fill the room exactly stay on one line, and one more pixel is too much.
  @Test func aLineIsFullWhenNothingIsLeft() {
    func lines(_ widths: [CGFloat], in width: CGFloat) -> [Int] {
      ParagraphArrangement(
        widths.enumerated().map { index, width in
          ParagraphArrangement.Item(
            gap: FlowGap(spaces: index == 0 ? 0 : 1), isChip: false,
            size: ParagraphArrangement.Size(width: width, height: 20, baseline: 16))
        }, width: width,
        style: ParagraphArrangement.Style(
          space: CGSize(width: 14 / 3, height: 20), lineSpacing: 0, chipLineSpacing: 0,
          isRightToLeft: false)
      ) { _, width in ParagraphArrangement.Size(width: width, height: 40, baseline: 36) }
      .places.map(\.line)
    }
    // 100 1/3 + 4 2/3 + 95 = 200
    #expect(lines([301 / 3, 95], in: 200) == [0, 0])
    #expect(lines([301 / 3, 96], in: 200) == [0, 1])
    #expect(lines([200], in: 200) == [0])
  }

  /// "fra 12.12.2026 til": the date is 110 pt wide.
  @Test(arguments: [
    (160, [0, 0, 0, 0, 0]), (135, [0, 0, 0, 0, 1]), (134, [0, 1, 1, 1, 2]), (110, [0, 1, 1, 1, 2]),
    // Too wide: on its own line, and broken at the year. "fra 12.12." would have had room.
    (109, [0, 1, 1, 2, 2]), (85, [0, 1, 1, 2, 2]),
    // The day and the month are too wide as well. "fra 12." would have had room.
    (55, [0, 1, 2, 3, 4]),
  ])
  func aDateStartsOnANewLineRatherThanBreak(width: Int, lines: [Int]) {
    let items: [(CGFloat, FlowGap)] = [
      (20, FlowGap()), (30, FlowGap(spaces: 1)), (30, FlowGap(bond: .word)),
      (50, FlowGap(bond: .year)), (20, FlowGap(spaces: 1)),
    ]
    let places = ParagraphArrangement(
      items.map { width, gap in
        ParagraphArrangement.Item(
          gap: gap, isChip: false,
          size: ParagraphArrangement.Size(width: width, height: 20, baseline: 16))
      }, width: CGFloat(width),
      style: ParagraphArrangement.Style(
        space: CGSize(width: 5, height: 20), lineSpacing: 0, chipLineSpacing: 0,
        isRightToLeft: false)
    ) { _, width in ParagraphArrangement.Size(width: width, height: 40, baseline: 36) }.places
    #expect(places.map(\.line) == lines)
  }
}
