import SwiftUI

/// Letter text that cannot be selected or copied, has no menu, and is not turned into links by
/// data detectors.
///
/// It is never shortened with "…", also where it gets less height than it needs. A number or an
/// address breaks only when it is wider than the line by itself: a number then between its digit
/// groups, and an address without a hyphen. So does a word, but the system may end a line at a
/// mark inside it, as in "e-/post", "NAV-/kontoret" and "mandag–/fredag".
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
