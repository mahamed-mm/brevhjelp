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
    // Where the word starts in its text, and the dates there that are not behind it.
    var start = 0
    var dates: ArraySlice<DatePlace> = []
    func endWord(isLast: Bool = false) {
      var dateBefore: DatePlace?
      let drawnParts = LineBreaks.drawnParts(of: word, isLast: isLast)
      for (part, drawn) in zip(LineBreaks.parts(of: word), drawnParts) {
        let range = start..<start + part.count
        dates = dates.drop { $0.range.upperBound <= range.lowerBound }
        let date = dates.first.flatMap { $0.range.overlaps(range) ? $0 : nil }
        if date?.atYear == range.lowerBound {
          gap.bond = .year
        } else if gap.bond == .word, gap.spaces == 0, date != dateBefore {
          // The two dates of "12.12.2026–23.01.2027" are parted before one of them is.
          gap.bond = .number
        }
        items.append(FlowItem(content: .word(drawn), gap: gap))
        gap = FlowGap(bond: .word)
        dateBefore = date
        start = range.upperBound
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
        dates = DatePlace.places(in: characters)[...]
        let end = characters.lastIndex { !$0.isWhitespace } ?? -1
        let isLastText = index == segments.count - 1
        for (index, character) in characters.enumerated() {
          if character.isNewline {
            endWord(isLast: isLastText && index > end)
            gap = FlowGap(lines: gap.lines + 1)
          } else if character.isBreakingSpace {
            endWord(isLast: isLastText && index > end)
            gap.spaces += 1
            dates = dates.drop { $0.range.upperBound <= index }
            if dates.first?.range.contains(index) == true {
              gap.bond = .word
            } else if LineBreaks.isSpaceInNumber(characters, index) {
              gap.bond = .number
            }
          } else {
            if word.isEmpty { start = index }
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
    endWord(isLast: true)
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
    /// The digit groups before it, over a space, or a date beside it in the same word.
    case number
    /// The day and the month before the year. They give way only on a line of their own.
    case year
    /// The part of the same word or date before it.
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
/// else it holds. A date that is wider starts on a new line and breaks at its year. An item that is
/// wider than the paragraph by itself gets all of its width and shares its lines with nothing.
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
    let places = arrange(subviews, width: bounds.width).places
    subviews[0].place(at: bounds.origin, proposal: .unspecified)
    for (subview, place) in zip(subviews.dropFirst(), places) {
      subview.place(
        at: CGPoint(x: bounds.minX + place.origin.x, y: bounds.minY + place.origin.y),
        // What fits gets no limit: a width that was rounded down would cut the word.
        proposal: ProposedViewSize(width: place.offered, height: nil))
    }
  }

  /// The first view is a space, and the others are the items.
  private func arrange(_ subviews: Subviews, width: CGFloat) -> ParagraphArrangement {
    func size(_ index: Int, offered: CGFloat?) -> ParagraphArrangement.Size {
      let size = subviews[index].dimensions(in: ProposedViewSize(width: offered, height: nil))
      return ParagraphArrangement.Size(
        width: size.width, height: size.height, baseline: size[VerticalAlignment.lastTextBaseline])
    }
    let space = size(0, offered: nil)
    return ParagraphArrangement(
      (1..<subviews.count).map { index in
        ParagraphArrangement.Item(
          gap: subviews[index][FlowGapKey.self], isChip: subviews[index][FlowIsChipKey.self],
          size: size(index, offered: nil))
      },
      width: width,
      style: ParagraphArrangement.Style(
        space: CGSize(width: space.width, height: space.height), lineSpacing: lineSpacing,
        chipLineSpacing: chipLineSpacing,
        isRightToLeft: subviews.layoutDirection == .rightToLeft)
    ) { item, width in size(item + 1, offered: width) }
  }
}
