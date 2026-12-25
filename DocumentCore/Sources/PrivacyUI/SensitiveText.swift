import SwiftUI

/// Letter text that cannot be selected or copied, has no menu, and is not turned into links by
/// data detectors.
///
/// It is never shortened with "…", also where it gets less height than it needs. A number or an
/// address breaks only when it is wider than the line by itself: a number then between its digit
/// groups, a date before its year if the day and the month have room on a line, and an address
/// without a hyphen. So does a word, but the system may end a line at a mark inside it, as in
/// "e-/post", "NAV-/kontoret" and "mandag–/fredag".
public struct SensitiveText: View {
  private let string: String
  private let linesInOneText: Int

  public init(_ string: String) {
    self.init(string, linesInOneText: 500)
  }

  /// A text with more lines is drawn as several (`LineBreaks.drawnBlocks`). It looks the same.
  init(_ string: String, linesInOneText: Int) {
    self.string = string
    self.linesInOneText = linesInOneText
  }

  public var body: some View {
    let blocks = LineBreaks.drawnBlocks(of: string, lines: linesInOneText)
    let pieces = LineBreaks.piecesToKeepWhole(in: string)
    ViewThatFits(in: .horizontal) {
      AsWideAsItsPieces {
        if blocks.count == 1 {
          Text(verbatim: LineBreaks.forAWideLine(string))
        } else {
          UnderEachOther {
            Text(verbatim: "A").hidden()
            Text(verbatim: "A\nA").hidden()
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
              Text(verbatim: LineBreaks.forAWideLine(block))
            }
          }
        }
        // One text is as wide as its widest line, and much faster than a text for each piece.
        if !pieces.isEmpty { Text(verbatim: pieces.joined(separator: "\n")).hidden() }
      }
      FlowingText(segments: [.text(string)], chipLineSpacing: 0, chip: EmptyView())
    }
    .fixedSize(horizontal: false, vertical: true)
    .textSelection(.disabled)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: string))
    .accessibilityAddTraits(.isStaticText)
    .environment(\.openURL, OpenURLAction { _ in .discarded })
  }
}

/// Sets texts under each other as if they were one. The first two views are one line and two lines,
/// and only measured: they tell how far two lines are apart, which the font decides, and at the
/// largest sizes it is less than nothing.
private struct UnderEachOther: Layout {
  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    let sizes = subviews.dropFirst(2).map { $0.sizeThatFits(proposal) }
    return CGSize(
      width: sizes.map(\.width).max() ?? 0,
      height: sizes.map(\.height).reduce(0, +) + gap(subviews) * CGFloat(sizes.count - 1))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    for subview in subviews.prefix(2) { subview.place(at: bounds.origin, proposal: .unspecified) }
    let gap = gap(subviews)
    var y = bounds.minY
    for subview in subviews.dropFirst(2) {
      subview.place(at: CGPoint(x: bounds.minX, y: y), proposal: proposal)
      y += subview.sizeThatFits(proposal).height + gap
    }
  }

  private func gap(_ subviews: Subviews) -> CGFloat {
    subviews[1].sizeThatFits(.unspecified).height - 2
      * subviews[0].sizeThatFits(.unspecified).height
  }
}
