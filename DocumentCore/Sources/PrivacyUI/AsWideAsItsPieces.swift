import SwiftUI

/// Draws its first view in the space it is offered. `ViewThatFits` asks how wide it wants to be,
/// and the answer is the widest of the others: so it is chosen when each of those has room on one
/// line. They are only measured, and the caller hides them.
///
/// It is placed as it is measured, also when the system has moved an edge to a pixel: every width
/// is a whole point, as in `ParagraphArrangement`.
public struct AsWideAsItsPieces: Layout {
  public init() {}

  public func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    guard let width = proposal.width else {
      let widest = subviews.dropFirst().map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
      let needed = widest.rounded(.up)
      // It fits in every width that is rounded to what it needs.
      return CGSize(width: max(needed - 0.5, 0), height: size(of: subviews[0], in: needed).height)
    }
    return size(of: subviews[0], in: width)
  }

  public func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    for subview in subviews {
      subview.place(
        at: bounds.origin, proposal: ProposedViewSize(width: bounds.width.rounded(), height: nil))
    }
  }

  private func size(of view: LayoutSubview, in width: CGFloat) -> CGSize {
    let size = view.sizeThatFits(ProposedViewSize(width: width.rounded(), height: nil))
    return CGSize(width: size.width.rounded(.up), height: size.height)
  }
}
