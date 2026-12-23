import SwiftUI

@main
struct BrevhjelpApp: App {
  #if DEBUG
    private static let debug = DebugLaunch(environment: ProcessInfo.processInfo.environment)
  #endif
  @State private var model: AppModel

  init() {
    #if DEBUG
      let dependencies = Self.debug.dependencies(from: .live())
    #else
      let dependencies = Dependencies.live()
    #endif
    let model = AppModel(dependencies: dependencies)
    model.launch()
    _model = State(initialValue: model)
  }

  var body: some Scene {
    WindowGroup {
      RootView(model: model)
        #if DEBUG
          .scanner(of: Self.debug)
        #endif
    }
  }
}
