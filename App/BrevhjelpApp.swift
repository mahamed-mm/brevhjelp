import SwiftUI

@main
struct BrevhjelpApp: App {
  @State private var model: AppModel

  init() {
    let model = AppModel(dependencies: .live())
    model.launch()
    _model = State(initialValue: model)
  }

  var body: some Scene {
    WindowGroup {
      RootView(model: model)
    }
  }
}
