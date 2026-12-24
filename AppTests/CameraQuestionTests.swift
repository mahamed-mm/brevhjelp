import LetterPipeline
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// While the system asks for the camera, the user has to see the sentence with the word to tap, so
/// no cover hides Camera Primer then. When in doubt, the cover comes.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct CameraQuestionTests {
  private let driver: ModelDriver
  private let camera = HeldCamera()
  private let app: ShownApp
  private var model: AppModel { app.model }
  private let window = PrivacyCoverController.shared
  /// The windows a cover closes. The scene still lists the cover's own for a moment when it is gone.
  private let windows: [UIWindow]

  init() throws {
    driver = try ModelDriver()
    app = try ShownApp(driver.readyModel(camera: camera))
    windows = app.scene.windows
    model.settings.historyEnabled = true
  }

  /// To the cover's window, as the scene itself would tell it.
  private func post(_ name: Notification.Name) {
    NotificationCenter.default.post(name: name, object: app.scene)
  }

  private var openTrees: [Bool] { windows.map { !$0.accessibilityElementsHidden } }

  /// The scene is inactive for as long as `check` runs.
  private func inactive(_ check: () throws -> Void) rethrows {
    post(UIScene.willDeactivateNotification)
    defer { post(UIScene.didActivateNotification) }
    try check()
  }

  /// "Scan a letter" for the first time. Returns when nothing but Camera Primer is on the screen.
  private func ask() async throws -> HeldCalls<Void, Bool>.Call {
    model.startScan()
    let call = try await camera.calls.next()
    #expect(model.isAskingForCamera)
    try await HostedView.wait(for: "the question over Camera Primer alone") {
      var isOpen = false
      inactive { isOpen = !window.isCoverVisible }
      return isOpen
    }
    return call
  }

  /// Until the cover in the views has stayed away for a while.
  private func uncovered(_ what: String) async throws {
    var turns = 0
    try await HostedView.wait(for: what) {
      turns = app.isCovered ? 0 : turns + 1
      return turns == 30
    }
  }

  @Test(arguments: [true, false])
  func theCoverInTheViewsLeavesTheQuestionAlone(isAllowed: Bool) async throws {
    app.scenePhase = .inactive
    try await HostedView.wait(for: "the cover at any other time") { app.isCovered }
    app.scenePhase = .active
    try await HostedView.wait(for: "the app in use") { !app.isCovered }

    let call = try await ask()
    app.scenePhase = .inactive
    try await uncovered("the sentence behind the question")
    app.scenePhase = .background
    try await HostedView.wait(for: "the cover in the background") { app.isCovered }
    app.scenePhase = .inactive
    try await uncovered("the question again")
    call.answer(isAllowed)
    try await HostedView.wait(for: "the cover after the answer") { app.isCovered }
  }

  @Test(arguments: [true, false])
  func theCoverInAWindowLeavesTheQuestionAlone(isAllowed: Bool) async throws {
    let before = openTrees
    #expect(before.contains(true))
    let call = try await ask()
    post(UIScene.willDeactivateNotification)
    #expect(!window.isCoverVisible)
    // VoiceOver can still read what is behind the question.
    #expect(openTrees == before)

    // The user leaves the app while the question is open, and comes back to it.
    post(UIScene.didEnterBackgroundNotification)
    #expect(window.isCoverVisible)
    #expect(!openTrees.contains(true))
    post(UIScene.willEnterForegroundNotification)
    #expect(!window.isCoverVisible)
    #expect(openTrees == before)
    post(UIScene.didActivateNotification)

    let request = model.cameraRequest
    call.answer(isAllowed)
    await request?.value
    inactive {
      #expect(window.isCoverVisible)
      #expect(!openTrees.contains(true))
    }
    #expect(!window.isCoverVisible)
  }

  enum WayBack: CaseIterable { case scanAgain, fromTheSavedLetter, fromTheList }

  /// The question can come while a saved letter, or the list of them, still slides out over Camera
  /// Primer.
  @Test(arguments: WayBack.allCases)
  func aScreenThatSlidesOutIsCovered(way: WayBack) async throws {
    model.open(.history)
    try await app.settled()
    // A list that goes before it was drawn once does not slide. No user is that fast.
    try await Task.sleep(for: .milliseconds(300))
    if way != .fromTheList {
      let letter = LetterPipeline.prepare(try driver.document(ModelDriver.letter))
      let id = try #require(await model.history.save(letter, ModelDriver.result))
      model.open(.saved(id))
      try await app.settled()
    }
    if way == .scanAgain {
      model.scanAgain()
    } else {
      model.path = []
      model.startScan()
    }
    inactive { #expect(window.isCoverVisible) }
    let call = try await camera.calls.next()
    #expect(model.isAskingForCamera)
    try await HostedView.wait(for: "the slide") { app.isMoving }
    inactive { #expect(window.isCoverVisible) }
    app.scenePhase = .inactive
    try await HostedView.wait(for: "the cover over the slide") { app.isCovered }
    #expect(app.isMoving)

    // Later nothing of it is left on the screen, and the question is still there.
    try await uncovered("the sentence behind the question")
    #expect(!app.isMoving)
    inactive { #expect(!window.isCoverVisible) }
    call.answer(false)
  }
  // MARK: The question comes or goes while the scene is inactive

  /// The scene is inactive until `check` returns, and says so.
  private func staysInactive(_ check: () async throws -> Void) async throws {
    try await withSceneState(.foregroundInactive) {
      post(UIScene.willDeactivateNotification)
      defer { post(UIScene.didActivateNotification) }
      try await check()
    }
  }

  /// The answer opens the camera or another screen before the scene is active again.
  @Test(arguments: [true, false])
  func theWindowCoverComesWhenTheQuestionGoes(isAllowed: Bool) async throws {
    let call = try await ask()
    try await staysInactive {
      #expect(!window.isCoverVisible)
      call.answer(isAllowed)
      try await HostedView.wait(for: "the cover after the answer") { window.isCoverVisible }
      #expect(!openTrees.contains(true))
    }
    #expect(!window.isCoverVisible)
  }

  /// The question came while a letter still slid out. When that is gone, the word to tap shows.
  @Test func theWindowCoverGoesWhenOnlyTheQuestionIsLeft() async throws {
    model.open(.history)
    try await app.settled()
    try await Task.sleep(for: .milliseconds(300))
    model.path = []
    model.startScan()
    let call = try await camera.calls.next()
    try await staysInactive {
      #expect(window.isCoverVisible)
      try await HostedView.wait(for: "the sentence behind the question") { !window.isCoverVisible }
      #expect(!app.isMoving)
    }
    call.answer(false)
  }
}
