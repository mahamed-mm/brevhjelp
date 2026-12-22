import SwiftUI

/// Draws its first view in the space it is offered. `ViewThatFits` asks how wide it wants to be,
/// and the answer is the widest of the others: so it is chosen when each of those has room on one
/// line. They are only measured, and the caller hides them.
public struct AsWideAsItsPieces: Layout {
  public init() {}

  public func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    guard let width = proposal.width else {
      let widest = subviews.dropFirst().map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
      return subviews[0].sizeThatFits(ProposedViewSize(width: widest, height: nil))
    }
    return subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
  }

  public func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    for subview in subviews {
      subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
  }
}
