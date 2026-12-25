import SwiftUI

extension View {
  /// Takes the height it needs, also where a stack or a screen offers less. A `Text` that gets too
  /// little height ends in "…", and what that hides may be a date, a number or the word that says
  /// whose sentence it is.
  func neverCut() -> some View {
    fixedSize(horizontal: false, vertical: true)
  }
}
