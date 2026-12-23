import SwiftUI
import Testing

@testable import Brevhjelp

struct SmokeTests {
  /// The bundle is hosted in the app and can lay out its views.
  @MainActor @Test func rootViewLaysOut() throws {
    let test = try TestDependencies()
    let model = AppModel(dependencies: test.dependencies())
    let size = UIHostingController(rootView: RootView(model: model))
      .sizeThatFits(in: CGSize(width: 402, height: 874))
    #expect(size.width > 0 && size.height > 0)
  }
}
