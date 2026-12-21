import SwiftUI

/// Letter text that cannot be selected, copied through a context menu, or
/// turned into links by data detectors.
public struct SensitiveText: View {
  private let string: String

  public init(_ string: String) {
    self.string = string
  }

  public var body: some View {
    Text(verbatim: string)
      .textSelection(.disabled)
      .contextMenu {}
      .environment(\.openURL, OpenURLAction { _ in .discarded })
  }
}
