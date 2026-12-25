import CoreGraphics

/// Where the items of a paragraph stand, from their sizes alone.
///
/// The system measures a paragraph in the room there is, and then places it in the size it said.
/// A line that comes out only the second time has no room, and is printed over what follows. So
/// arranging in `size.width` gives the same lines as arranging in the width it came from (P66):
/// - Where a line ends is added up once. That number is compared with the width, and the largest
///   of them is the width of the paragraph.
/// - Both widths are whole points. The system may move an edge to a pixel, and half a point more
///   or less, the largest pixel there is, still rounds to the same width.
/// - An item that is wider than the paragraph makes it as wide as it can be, and so it gets the
///   same width again.
struct ParagraphArrangement: Equatable {
  struct Size: Equatable {
    var width: CGFloat
    var height: CGFloat
    /// From the top to the last baseline.
    var baseline: CGFloat
  }

  struct Item {
    let gap: FlowGap
    let isChip: Bool
    /// What it takes when it gets all the room it wants.
    let size: Size
  }

  struct Place: Equatable {
    /// The number of its first line.
    let line: Int
    let origin: CGPoint
    /// The width it gets when it is wider than the paragraph by itself, and otherwise nil.
    let offered: CGFloat?
  }

  /// What does not depend on the items.
  struct Style {
    /// Of one space, and of an empty line.
    let space: CGSize
    let lineSpacing: CGFloat
    let chipLineSpacing: CGFloat
    let isRightToLeft: Bool
  }

  let size: CGSize
  let places: [Place]

  private struct PlacedItem {
    var x: CGFloat
    let size: Size
    let offered: CGFloat?
    let bond: FlowGap.Bond
  }

  private struct Line {
    let emptyLinesAbove: Int
    var items: [PlacedItem] = []
    var hasChip = false
    /// Holds an item that is wider than the paragraph.
    var isFull = false
    var end: CGFloat = 0

    var ascent: CGFloat { items.map(\.size.baseline).max() ?? 0 }
    var descent: CGFloat { items.map { $0.size.height - $0.size.baseline }.max() ?? 0 }

    /// Turns around the order of the items in each number and address.
    mutating func reverseBonded() {
      var start = 0
      for end in items.indices where end + 1 == items.count || items[end + 1].bond == .none {
        let edges = items[start].x + items[end].x + items[end].size.width
        for index in start...end {
          items[index].x = edges - items[index].x - items[index].size.width
        }
        start = end + 1
      }
    }
  }

  /// `wrapped` tells the size of an item when it gets no more than that width.
  init(
    _ items: [Item], width: CGFloat, style: Style, wrapped: (_ item: Int, CGFloat) -> Size
  ) {
    // When it is not whole, a line can end up to half a point outside it.
    let width = width.rounded()
    var lines = [Line(emptyLinesAbove: 0)]

    func place(_ piece: Range<Int>, onNewLine: Bool = false) {
      var offsets: [CGFloat] = []
      var own: CGFloat = 0
      for index in piece {
        if index > piece.lowerBound { own += spaces(before: index) }
        offsets.append(own)
        own += items[index].size.width
      }
      let isTooWide = own > width
      if isTooWide, let weakest = piece.dropFirst().map({ items[$0].gap.bond.rawValue }).min() {
        let isOnNewLine = onNewLine || weakest == FlowGap.Bond.year.rawValue
        for part in Self.split(piece, where: { items[$0].gap.bond.rawValue == weakest }) {
          place(part, onNewLine: isOnNewLine && part.lowerBound == piece.lowerBound)
        }
        return
      }
      let gap = items[piece.lowerBound].gap
      var start: CGFloat = 0
      if let last = lines.last, !last.items.isEmpty {
        start = last.end + spaces(before: piece.lowerBound)
        if gap.lines > 0 || onNewLine || last.isFull || start + own > width {
          lines.append(Line(emptyLinesAbove: max(gap.lines - 1, 0)))
          start = 0
        }
      }
      var line = lines.removeLast()
      for (index, offset) in zip(piece, offsets) {
        line.items.append(
          PlacedItem(
            x: start + offset, size: isTooWide ? wrapped(index, width) : items[index].size,
            offered: isTooWide ? width : nil, bond: items[index].gap.bond))
        line.hasChip = line.hasChip || items[index].isChip
      }
      line.isFull = isTooWide
      line.end = isTooWide ? width : start + own
      lines.append(line)
    }

    func spaces(before index: Int) -> CGFloat {
      CGFloat(items[index].gap.spaces) * style.space.width
    }

    for piece in Self.split(items.indices, where: { items[$0].gap.bond == .none }) { place(piece) }
    if style.isRightToLeft {
      // The system mirrors the whole layout, and a number runs from left to right in it too.
      for index in lines.indices { lines[index].reverseBonded() }
    }

    var places: [Place] = []
    var y: CGFloat = 0
    for (number, line) in lines.enumerated() {
      if number > 0 {
        y += style.lineSpacing
        y += CGFloat(line.emptyLinesAbove) * (style.space.height + style.lineSpacing)
        if line.hasChip || lines[number - 1].hasChip { y += style.chipLineSpacing }
      }
      for item in line.items {
        places.append(
          Place(
            line: number, origin: CGPoint(x: item.x, y: y + line.ascent - item.size.baseline),
            offered: item.offered))
      }
      y += line.ascent + line.descent
    }
    self.places = places
    size = CGSize(width: (lines.map(\.end).max() ?? 0).rounded(.up), height: y)
  }

  /// `range` in pieces that each start where `startsPiece` says so.
  private static func split(
    _ range: Range<Int>, where startsPiece: (Int) -> Bool
  ) -> [Range<Int>] {
    let starts = range.filter { $0 == range.lowerBound || startsPiece($0) }
    return zip(starts, starts.dropFirst() + [range.upperBound]).map { $0..<$1 }
  }
}
