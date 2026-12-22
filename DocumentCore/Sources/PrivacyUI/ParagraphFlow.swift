import SwiftUI

/// A word, a number with its spaces or a chip, and what stands before it in the letter.
struct FlowItem {
  enum Content {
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
      guard !word.isEmpty else { return }
      // Only a number that is wider than the line needs a place to break.
      items.append(FlowItem(content: .word(LineBreaks.betweenDigitGroups(word)), gap: gap))
      gap = FlowGap()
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
          } else if character.isBreakingSpace
            && !LineBreaks.isSpaceInNumber(characters, index)
          {
            endWord()
            gap.spaces += 1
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
  var lines = 0
  /// The spaces after the last line break.
  var spaces = 0
}

struct FlowGapKey: LayoutValueKey {
  static let defaultValue = FlowGap()
}

struct FlowIsChipKey: LayoutValueKey {
  static let defaultValue = false
}

/// Sets words and chips in lines as a paragraph, on a common baseline. A piece that is wider than
/// the paragraph gets all of its width and shares its lines with nothing.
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
        proposal: ProposedViewSize(item.size))
    }
  }

  private struct Line {
    var items: [(x: CGFloat, size: CGSize, baseline: CGFloat)] = []
    var hasChip = false
    /// Holds a piece that is wider than the paragraph.
    var isFull = false

    var width: CGFloat { items.last.map { $0.x + $0.size.width } ?? 0 }
    var ascent: CGFloat { items.map(\.baseline).max() ?? 0 }
    var descent: CGFloat { items.map { $0.size.height - $0.baseline }.max() ?? 0 }
  }

  private func arrange(
    _ subviews: Subviews, width: CGFloat
  ) -> (size: CGSize, items: [(origin: CGPoint, size: CGSize)]) {
    let space = subviews[0].sizeThatFits(.unspecified)
    var lines: [(line: Line, emptyLinesAbove: Int)] = [(Line(), 0)]
    for subview in subviews.dropFirst() {
      let gap = subview[FlowGapKey.self]
      var size = subview.dimensions(in: .unspecified)
      let isTooWide = size.width > width
      if isTooWide { size = subview.dimensions(in: ProposedViewSize(width: width, height: nil)) }
      var last = lines[lines.count - 1].line
      var x = last.width + CGFloat(gap.spaces) * space.width
      let needsNewLine = isTooWide || last.isFull || x + size.width > width || gap.lines > 0
      if !last.items.isEmpty && needsNewLine {
        lines.append((Line(), max(gap.lines - 1, 0)))
        last = Line()
        x = 0
      } else if last.items.isEmpty {
        x = 0
      }
      last.items.append(
        (
          x: x, size: CGSize(width: size.width, height: size.height),
          baseline: size[VerticalAlignment.lastTextBaseline]
        ))
      last.hasChip = last.hasChip || subview[FlowIsChipKey.self]
      last.isFull = isTooWide
      lines[lines.count - 1].line = last
    }

    var placed: [(origin: CGPoint, size: CGSize)] = []
    var y: CGFloat = 0
    var above: Line?
    for (line, emptyLinesAbove) in lines {
      if let above {
        y += lineSpacing + CGFloat(emptyLinesAbove) * (space.height + lineSpacing)
        if line.hasChip || above.hasChip { y += chipLineSpacing }
      }
      for item in line.items {
        placed.append((CGPoint(x: item.x, y: y + line.ascent - item.baseline), item.size))
      }
      y += line.ascent + line.descent
      above = line
    }
    return (CGSize(width: lines.map(\.line.width).max() ?? 0, height: y), placed)
  }
}
