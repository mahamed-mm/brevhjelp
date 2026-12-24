import DiagnosticLog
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
  @ObservationIgnored private let clock: any Clock<Duration>
  @ObservationIgnored private var hasWaited = false

  init(
    notifications: NotificationCenter = .default, clock: any Clock<Duration> = ContinuousClock(),
    isProtectedDataAvailable: @escaping @MainActor () -> Bool,
    makeModel: @escaping @MainActor () -> AppModel
  ) {
    self.isProtectedDataAvailable = isProtectedDataAvailable
    self.makeModel = makeModel
    self.clock = clock
    notifications.addObserver(
      self, selector: #selector(begin),
      name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
  }

  /// Call it when the app is launched, and whenever its scene changes without a model.
  ///
  /// The answer is also no while the phone is locked again after its first unlock. The settings
  /// could be read then, but nobody is looking either.
  func tryNow() {
    if isProtectedDataAvailable() { begin() } else { noteWaiting() }
  }

  /// Call it while the scene is active without a model, and cancel it when that ends. The answer
  /// can come late, and the notification too. Somebody has unlocked the phone and looks at an empty
  /// screen, so after three seconds the app starts whatever the answer is (P171).
  func waitInFront() async {
    for _ in 0..<12 {
      do { try await clock.sleep(for: .milliseconds(250)) } catch { return }
      tryNow()
      if model != nil { return }
    }
    if !Task.isCancelled { begin() }
  }

  /// For the test on a phone, which cannot see otherwise that the case has occurred.
  private func noteWaiting() {
    #if DEBUG
      if !hasWaited { Log(category: "AppStart").event("start waited for protected data") }
    #endif
    hasWaited = true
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
        .onChange(of: scenePhase, initial: true) { start.tryNow() }
        .task(id: scenePhase) {
          if scenePhase == .active { await start.waitInFront() }
        }
    }
  }
}
