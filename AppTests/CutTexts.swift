import SwiftUI
import Testing

@testable import Brevhjelp

/// For each text that is drawn in the width of a screen with margins, whether it is cut ("…").
/// Without a `height` the content takes what it wants.
@available(iOS 18, *)
@MainActor func cutTexts(
  height: CGFloat?, textSize: DynamicTypeSize, @ViewBuilder _ content: () -> some View
) throws -> [Bool] {
  let shown = ShownLayouts()
  let renderer = ImageRenderer(
    content: content()
      .frame(width: 362, height: height)
      .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
        let _ = shown.store(layouts.map(\.layout))
        Color.clear
      }
      .dynamicTypeSize(textSize)
      .localized(by: LocalizationController(language: .so)))
  renderer.scale = 3
  _ = try #require(renderer.cgImage)
  return shown.layouts.map(\.isTruncated)
}

@available(iOS 18, *)
private final class ShownLayouts {
  private(set) var layouts: [Text.Layout] = []
  func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
}
