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
    #if DEBUG
      if Self.debug.opensScanner { model.startScan() }
    #endif
    _model = State(initialValue: model)
  }

  var body: some Scene {
    WindowGroup {
      #if DEBUG
        Self.root(model, launch: Self.debug)
      #else
        RootView(model: model)
      #endif
    }
  }

  #if DEBUG
    /// Not in `body`, because a test cannot show a scene.
    static func root(_ model: AppModel, launch: DebugLaunch) -> some View {
      RootView(model: model).scanner(of: launch)
    }
  #endif
}
