import SwiftUI

/// The one sentence at the top of a screen (design-system 6.4).
struct SentenceHeading: View {
  private let text: String

  init(_ text: String) {
    self.text = text
  }

  var body: some View {
    Text(verbatim: text)
      .typeStyle(.title1)
      .foregroundStyle(Color(.textPrimary))
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityAddTraits(.isHeader)
  }
}
