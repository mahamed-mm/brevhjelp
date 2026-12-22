import SwiftUI

/// Views side by side, all equally wide. It asks for the width that gives the widest of them room
/// on one line, so in a `ViewThatFits` it is passed over where one of them would wrap.
struct EqualColumns: Layout {
  let spacing: CGFloat

  func sizeThatFits(
    proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) -> CGSize {
    let width = proposal.width ?? widthOnOneLine(subviews)
    let column = ProposedViewSize(width: columnWidth(in: width, subviews.count), height: nil)
    return CGSize(
      width: width, height: subviews.map { $0.sizeThatFits(column).height }.max() ?? 0)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void
  ) {
    let column = columnWidth(in: bounds.width, subviews.count)
    for (index, subview) in subviews.enumerated() {
      subview.place(
        at: CGPoint(x: bounds.minX + CGFloat(index) * (column + spacing), y: bounds.minY),
        proposal: ProposedViewSize(width: column, height: bounds.height))
    }
  }

  private func widthOnOneLine(_ subviews: Subviews) -> CGFloat {
    let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
    // A point to spare in each: the system moves the edges to whole pixels.
    return CGFloat(subviews.count) * (widest.rounded(.up) + 1 + spacing) - spacing
  }

  private func columnWidth(in width: CGFloat, _ count: Int) -> CGFloat {
    max((width + spacing) / CGFloat(max(count, 1)) - spacing, 0)
  }
}
