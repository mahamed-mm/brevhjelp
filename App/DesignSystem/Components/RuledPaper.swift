import SwiftUI

extension View {
  /// Paper with a rule along its leading edge, inside the round corners: a Source Quote Block
  /// (design-system 6.9) and the uncertain Deadline Banner (6.8).
  func ruledPaper(
    radius: CGFloat, fill: ColorToken, rule: ColorToken, ruleWidth: CGFloat
  ) -> some View {
    let paper = RoundedRectangle(cornerRadius: radius)
    return background {
      paper.fill(Color(fill))
      paper.subtracting(paper.offset(x: ruleWidth))
        .fill(Color(rule))
        .flipsForRightToLeftLayoutDirection(true)
    }
  }
}
