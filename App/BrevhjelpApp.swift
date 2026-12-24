import SwiftUI
import UIKit

@main
struct BrevhjelpApp: App {
  #if DEBUG
    private static let debug = DebugLaunch(environment: ProcessInfo.processInfo.environment)
  #endif
  @UIApplicationDelegateAdaptor private var delegate: AppDelegate

  fileprivate static func makeModel() -> AppModel {
    #if DEBUG
      let dependencies = debug.dependencies(from: .live())
    #else
      let dependencies = Dependencies.live()
    #endif
    let model = AppModel(dependencies: dependencies)
    model.launch()
    #if DEBUG
      if debug.opensScanner { model.startScan() }
    #endif
    return model
  }

  var body: some Scene {
    WindowGroup {
      StartView(start: delegate.start) { model in
        #if DEBUG
          Self.root(model, launch: Self.debug)
        #else
          RootView(model: model)
        #endif
      }
    }
  }

  #if DEBUG
    /// Not in `body`, because a test cannot show a scene.
    static func root(_ model: AppModel, launch: DebugLaunch) -> some View {
      RootView(model: model).scanner(of: launch)
    }
  #endif
}

/// Starts the app when the system has finished launching it. `App.init` is too early: there is no
/// `UIApplication` yet to ask whether the settings can be read, and the system may run it long
/// before the user opens the app.
final class AppDelegate: NSObject, UIApplicationDelegate {
  let start: AppStart

  /// The system's way. A test gives a start of its own.
  override convenience init() {
    self.init(
      start: AppStart(
        isProtectedDataAvailable: { UIApplication.shared.isProtectedDataAvailable },
        makeModel: BrevhjelpApp.makeModel))
  }

  init(start: AppStart) {
    self.start = start
  }

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    start.tryNow()
    return true
  }
}
