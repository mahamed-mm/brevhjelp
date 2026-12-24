import Observation
import SwiftUI
import UIKit

/// Makes the model as soon as the settings can be read, and only once.
///
/// The system can run the app before the phone has been unlocked for the first time after a
/// restart. `UserDefaults` then reads as empty and tells of no error: the app would show its first
/// launch, and write over what the user has chosen. So nothing is read, written or deleted before.
@MainActor @Observable final class AppStart {
  /// nil while the settings cannot be read.
  private(set) var model: AppModel?

  @ObservationIgnored private let isProtectedDataAvailable: @MainActor () -> Bool
  /// Reads the settings and launches the model.
  @ObservationIgnored private let makeModel: @MainActor () -> AppModel

  init(
    notifications: NotificationCenter = .default,
    isProtectedDataAvailable: @escaping @MainActor () -> Bool,
    makeModel: @escaping @MainActor () -> AppModel
  ) {
    self.isProtectedDataAvailable = isProtectedDataAvailable
    self.makeModel = makeModel
    notifications.addObserver(
      self, selector: #selector(begin),
      name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
  }

  /// Call it when the app is launched, and when it comes to the front without a model.
  ///
  /// The answer is also no while the phone is locked again after its first unlock. The settings
  /// could be read then, but nobody is looking either.
  func tryNow() {
    if isProtectedDataAvailable() { begin() }
  }

  @objc private func begin() {
    if model == nil { model = makeModel() }
  }
}

/// The app, or the plain background until there is a model.
struct StartView<Content: View>: View {
  let start: AppStart
  @ViewBuilder let content: (AppModel) -> Content

  @Environment(\.scenePhase) private var scenePhase

  var body: some View {
    if let model = start.model {
      content(model)
    } else {
      Color(.bg).ignoresSafeArea()
        .onChange(of: scenePhase, initial: true) {
          if scenePhase == .active { start.tryNow() }
        }
    }
  }
}
