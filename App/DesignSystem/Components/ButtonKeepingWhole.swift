import PrivacyUI
import SwiftUI

/// A button with a number or an address in its title, which breaks only where it is wider than a
/// line of the button.
struct ButtonKeepingWhole<Button: View>: View {
  /// A title, and the pieces of it that must each have room on one line for it to be used.
  typealias Form = (title: String, pieces: [String])

  /// The first that fits is used.
  let forms: [Form]
  /// For a button where none does.
  let lastTitle: String
  @ViewBuilder let button: (String) -> Button

  var body: some View {
    ViewThatFits(in: .horizontal) {
      ForEach(Array(forms.enumerated()), id: \.offset) { _, form in
        AsWideAsItsPieces {
          button(form.title)
          // The same button around the piece alone, to be measured and not seen.
          ForEach(Array(form.pieces.enumerated()), id: \.offset) { _, piece in
            button(piece).hidden()
          }
        }
      }
      button(lastTitle)
    }
  }
}
