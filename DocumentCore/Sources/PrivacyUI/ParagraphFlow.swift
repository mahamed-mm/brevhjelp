import SwiftUI

/// Letter text set piece by piece. A single `Text` can hold no chip: an attributed range can have
/// neither an edge nor round corners. Nor can it break one number and keep another whole.
struct FlowingText<Chip: View>: View {
  let segments: [RedactedSegment]
  let chipLineSpacing: CGFloat
  let chip: Chip

  @Environment(\.lineSpacing) private var lineSpacing

  var body: some View {
    ParagraphFlow(lineSpacing: lineSpacing, chipLineSpacing: chipLineSpacing) {
      // Gives the layout the width of a space and the height of an empty line.
      Text(verbatim: "\u{A0}")
      ForEach(Array(FlowItem.items(of: segments).enumerated()), id: \.offset) { _, item in
        view(of: item)
          .layoutValue(key: FlowGapKey.self, value: item.gap)
      }
    }
  }

  @ViewBuilder private func view(of item: FlowItem) -> some View {
    switch item.content {
    case .word(let word):
      Text(verbatim: word)
    case .chip(let opening, let closing):
      HStack(alignment: .lastTextBaseline, spacing: 0) {
        // The marks first get what they need, and the chip what is left.
        if !opening.isEmpty { Text(verbatim: opening).fixedSize().layoutPriority(1) }
        chip
        if !closing.isEmpty { Text(verbatim: closing).fixedSize().layoutPriority(1) }
      }
      .layoutValue(key: FlowIsChipKey.self, value: true)
    }
  }
}

/// A word, a part of one or a chip, and what stands before it in the letter.
struct FlowItem {
  enum Content {
    /// As it is drawn (`LineBreaks.drawnParts`).
    case word(String)
    /// With the marks that touch it, as in "(chip),". They never leave it.
    case chip(opening: String, closing: String)
  }

  let content: Content
  let gap: FlowGap

  static func items(of segments: [RedactedSegment]) -> [FlowItem] {
    var items: [FlowItem] = []
    var gap = FlowGap()
    var word = ""
    func endWord() {
      for part in LineBreaks.drawnParts(of: word) {
        items.append(FlowItem(content: .word(part), gap: gap))
        gap = FlowGap(bond: .word)
      }
      if !word.isEmpty { gap = FlowGap() }
      word = ""
    }
    for (index, segment) in segments.enumerated() {
      switch segment {
      case .text(let string):
        var rest = Substring(string)
        if index > 0, segments[index - 1] == .chip {
          // The chip has these already.
          rest = rest.dropFirst(closing(of: string).count)
        }
        let characters = Array(rest)
        for (index, character) in characters.enumerated() {
          if character.isNewline {
            endWord()
            gap = FlowGap(lines: gap.lines + 1)
          } else if character.isBreakingSpace {
            endWord()
            gap.spaces += 1
            if LineBreaks.isSpaceInNumber(characters, index) { gap.bond = .number }
          } else {
            word.append(character)
          }
        }
      case .chip:
        let opening = String(word.reversed().prefix(while: \.opens).reversed())
        word.removeLast(opening.count)
        endWord()
        var closing = ""
        if index + 1 < segments.count, case .text(let next) = segments[index + 1] {
          closing = Self.closing(of: next)
        }
        items.append(FlowItem(content: .chip(opening: opening, closing: closing), gap: gap))
        gap = FlowGap()
      }
    }
    endWord()
    return items
  }

  private static func closing(of text: String) -> String {
    String(text.prefix { $0.isPunctuation && !$0.opens })
  }
}

extension Character {
  /// A bracket or a quotation mark that belongs to what comes after it.
  fileprivate var opens: Bool {
    switch unicodeScalars.first?.properties.generalCategory {
    case .openPunctuation, .initialPunctuation: true
    default: false
    }
  }
}

struct FlowGap: Equatable {
  /// What an item is one piece with. The weakest gives way first.
  enum Bond: Int {
    case none
    /// The digit groups before it, over a space.
    case number
    /// The part of the same word before it.
    case word
  }

  var lines = 0
  /// The spaces after the last line break.
  var spaces = 0
  var bond = Bond.none
}

struct FlowGapKey: LayoutValueKey {
  static let defaultValue = FlowGap()
}

struct FlowIsChipKey: LayoutValueKey {
  static let defaultValue = false
}

/// Sets words and chips in lines as a paragraph, on a common baseline.
///
/// Items with a bond stay on one line when the paragraph is wide enough for all of them, whatever
/// else it holds. An item that is wider than the paragraph by itself gets all of its width and
/// shares its lines with nothing.
struct ParagraphFlow: Layout {
  let lineSpacing: CGFloat
  let chipLineSpacing: CGFloat

  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    arrange(subviews, width: proposal.width ?? .infinity).size
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    let placed = arrange(subviews, width: bounds.width).items
    subviews[0].place(at: bounds.origin, proposal: .unspecified)
    for (subview, item) in zip(subviews.dropFirst(), placed) {
      subview.place(
        at: CGPoint(x: bounds.minX + item.origin.x, y: bounds.minY + item.origin.y),
        proposal: item.proposal)
    }
  }

  private struct Item {
    var x: CGFloat
    let size: CGSize
    let baseline: CGFloat
    let proposal: ProposedViewSize
    let bond: FlowGap.Bond
  }

  private struct Line {
    var items: [Item] = []
    var hasChip = false
    /// Holds a piece that is wider than the paragraph.
    var isFull = false

    var width: CGFloat { items.map { $0.x + $0.size.width }.max() ?? 0 }
    var ascent: CGFloat { items.map(\.baseline).max() ?? 0 }
    var descent: CGFloat { items.map { $0.size.height - $0.baseline }.max() ?? 0 }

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

  private func arrange(
    _ subviews: Subviews, width: CGFloat
  ) -> (size: CGSize, items: [(origin: CGPoint, proposal: ProposedViewSize)]) {
    let space = subviews[0].sizeThatFits(.unspecified)
    let gaps = subviews.map { $0[FlowGapKey.self] }
    let sizes = subviews.map { $0.dimensions(in: .unspecified) }
    var lines: [(line: Line, emptyLinesAbove: Int)] = [(Line(), 0)]

    func place(_ piece: Range<Int>) {
      let own = piece.reduce(0) { sum, index in
        let spaces = index == piece.lowerBound ? 0 : gaps[index].spaces
        return sum + CGFloat(spaces) * space.width + sizes[index].width
      }
      if own > width, let weakest = piece.dropFirst().map({ gaps[$0].bond.rawValue }).min() {
        for part in split(piece, where: { gaps[$0].bond.rawValue == weakest }) { place(part) }
        return
      }
      let gap = gaps[piece.lowerBound]
      let last = lines[lines.count - 1].line
      let end = last.width + CGFloat(gap.spaces) * space.width + own
      if !last.items.isEmpty && (gap.lines > 0 || last.isFull || end > width) {
        lines.append((Line(), max(gap.lines - 1, 0)))
      }
      for index in piece { append(index, isTooWide: own > width) }
    }

    func append(_ index: Int, isTooWide: Bool) {
      var line = lines[lines.count - 1].line
      // What fits gets no limit: a width that was rounded down would cut the word.
      let proposal =
        isTooWide ? ProposedViewSize(width: width, height: nil) : ProposedViewSize.unspecified
      let size = isTooWide ? subviews[index].dimensions(in: proposal) : sizes[index]
      let x =
        line.items.isEmpty ? 0 : line.width + CGFloat(gaps[index].spaces) * space.width
      line.items.append(
        Item(
          x: x, size: CGSize(width: size.width, height: size.height),
          baseline: size[VerticalAlignment.lastTextBaseline], proposal: proposal,
          bond: gaps[index].bond))
      line.hasChip = line.hasChip || subviews[index][FlowIsChipKey.self]
      line.isFull = isTooWide
      lines[lines.count - 1].line = line
    }

    for piece in split(1..<subviews.count, where: { gaps[$0].bond == .none }) { place(piece) }
    if subviews.layoutDirection == .rightToLeft {
      // The system mirrors the whole layout, and a number runs from left to right in it too.
      for index in lines.indices { lines[index].line.reverseBonded() }
    }

    var placed: [(origin: CGPoint, proposal: ProposedViewSize)] = []
    var y: CGFloat = 0
    var above: Line?
    for (line, emptyLinesAbove) in lines {
      if let above {
        y += lineSpacing + CGFloat(emptyLinesAbove) * (space.height + lineSpacing)
        if line.hasChip || above.hasChip { y += chipLineSpacing }
      }
      for item in line.items {
        placed.append((CGPoint(x: item.x, y: y + line.ascent - item.baseline), item.proposal))
      }
      y += line.ascent + line.descent
      above = line
    }
    return (CGSize(width: lines.map(\.line.width).max() ?? 0, height: y), placed)
  }

  /// `range` in pieces that each start where `startsPiece` says so.
  private func split(_ range: Range<Int>, where startsPiece: (Int) -> Bool) -> [Range<Int>] {
    let starts = range.filter { $0 == range.lowerBound || startsPiece($0) }
    return zip(starts, starts.dropFirst() + [range.upperBound]).map { $0..<$1 }
  }
}
