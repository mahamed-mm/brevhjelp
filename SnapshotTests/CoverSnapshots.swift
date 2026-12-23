import SwiftUI
import Testing

@testable import Brevhjelp

@MainActor
struct CoverSnapshots {
  /// The whole app as it is while it is not in use. It also covers the first screen.
  @Test func cover() throws {
    let test = try TestDependencies()
    let model = AppModel(dependencies: test.dependencies())
    try snapshot("cover", .somali) { _ in
      RootView(model: model).environment(\.scenePhase, .inactive)
    }
  }
}
