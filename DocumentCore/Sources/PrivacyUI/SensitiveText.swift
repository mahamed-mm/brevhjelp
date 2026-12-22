import SwiftUI

/// Letter text that cannot be selected or copied, has no menu, and is not turned into links by
/// data detectors.
///
/// It is never shortened with "…", also where it gets less height than it needs. A number in it
/// stays on one line when the line can hold it, and otherwise breaks between its digit groups.
public struct SensitiveText: View {
  private let string: String

  public init(_ string: String) {
    self.string = string
  }

  public var body: some View {
    let pieces = LineBreaks.piecesToKeepWhole(in: string)
    ViewThatFits(in: .horizontal) {
      AsWideAsItsPieces {
        Text(verbatim: LineBreaks.forAWideLine(string))
        ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
          Text(verbatim: piece).hidden()
        }
      }
      Text(verbatim: LineBreaks.forANarrowLine(string))
    }
    .fixedSize(horizontal: false, vertical: true)
    .textSelection(.disabled)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: string))
    .accessibilityAddTraits(.isStaticText)
    .environment(\.openURL, OpenURLAction { _ in .discarded })
  }
}

/// Draws its first view in the space it is offered. `ViewThatFits` asks how wide it wants to be,
/// and the answer is the widest of the others, which are not seen.
private struct AsWideAsItsPieces: Layout {
  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    guard let width = proposal.width else {
      let widest = subviews.dropFirst().map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
      return subviews[0].sizeThatFits(ProposedViewSize(width: widest, height: nil))
    }
    return subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    for subview in subviews {
      subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
  }
}
