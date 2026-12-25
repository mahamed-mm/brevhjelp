import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import SwiftUI
import Testing
import UIKit
import os

@testable import Brevhjelp

/// A letter of its own text in a model, on the screens the test gives it. It starts where the
/// reader is asked whether it was read right.
@MainActor final class LetterOnScreen {
  let driver: ModelDriver
  let model: AppModel
  private var shown: HostedView?

  /// `pages` as they were read. Without an `explainer` each send waits in `calls`.
  init(
    _ pages: [String] = [RunningExample.letterWithoutID], language: AppLanguage = .so,
    explainer: (any LetterExplaining)? = nil
  ) async throws {
    driver = try ModelDriver()
    let settings = AppSettings(defaults: driver.test.defaults)
    settings.language = language
    settings.promiseSeen = true
    model = AppModel(
      dependencies: driver.test.dependencies(
        recognizer: driver.recognizer, explainer: explainer ?? driver.explainer))
    model.launch()
    model.startScan()
    let session = try #require(model.session)
    session.scanned((1...pages.count).map(RunningExample.page))
    let reading = Task { await session.read() }
    try await driver.recognizer.calls.next().answer(.success(RunningExample.document(pages)))
    await reading.value
    try #require(session.step == .review)
  }

  var session: ScanSession { get throws { try #require(model.session) } }
  var calls: HeldCalls<HeldExplainer.Input, HeldResult> { driver.explainer.calls }
  typealias HeldResult = Result<LetterResult, ExplainFailure>

  /// The whole app, or the screens that `content` makes of the model.
  func show(
    textSize: UIContentSizeCategory = .large, on screen: HostedView.Screen = .iPhone17,
    @ViewBuilder _ content: (AppModel) -> some View
  ) async throws {
    let content = content(model)
    shown = try await HostedView(language: model.l10n.language, textSize: textSize, on: screen) {
      content.environment(\.scenePhase, .active)
    }
    try await settled()
  }

  func show(
    textSize: UIContentSizeCategory = .large, on screen: HostedView.Screen = .iPhone17
  ) async throws {
    try await show(textSize: textSize, on: screen) { RootView(model: $0) }
  }

  var host: HostedView { get throws { try #require(shown) } }

  /// Until the system shows the screen the model says, and nothing slides.
  func settled() async throws {
    let host = try host
    try await HostedView.wait(for: "\(model.path)") {
      host.navigation?.viewControllers.count == model.path.count + 1
        && host.navigation?.transitionCoordinator == nil
    }
  }

  /// What VoiceOver can stop at on the screen, without the system's grabber of a sheet.
  var elements: [HostedView.Element] {
    get throws { try host.elements.filter { $0.label != "Sheet Grabber" } }
  }

  /// The same without the Back button at the top.
  var labels: [String] {
    get throws { try elements.filter { !isBackAtTheTop($0) }.map(\.label) }
  }

  func text(_ key: L10nKey, _ arguments: any CVarArg...) -> String {
    model.l10n.text(key, arguments: arguments)
  }

  /// The element with the words of `key`, once it is there.
  func element(
    _ key: L10nKey, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws -> HostedView.Element {
    let host = try host
    func found() -> HostedView.Element? {
      host.elements.first { $0.label == text(key) && !isBackAtTheTop($0) }
    }
    try await HostedView.wait(for: key.rawValue, sourceLocation: sourceLocation) { found() != nil }
    return try #require(found())
  }

  func tap(_ key: L10nKey, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    #expect(try await element(key, sourceLocation: sourceLocation).activate())
  }

  /// VoiceOver's two-finger scrub on the element with the words of `key`. A window that has just
  /// been made shows its screen a frame before the system says so, and the scrub begins then.
  func scrub(_ key: L10nKey, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let element = try await element(key, sourceLocation: sourceLocation)
    try await HostedView.wait(for: "the scrub", sourceLocation: sourceLocation) { element.escape() }
  }

  func isShown(_ key: L10nKey) throws -> Bool { try labels.contains(text(key)) }

  /// The bar's button and the one at the end of the preview have the same word.
  private func isBackAtTheTop(_ element: HostedView.Element) -> Bool {
    element.label == text(.navBack) && element.identifier != L10nKey.redactBack.rawValue
  }

  var backAtTheTop: HostedView.Element {
    get throws { try #require(try elements.first(where: isBackAtTheTop)) }
  }

  func wait(for step: ScanSession.Step) async throws {
    try await HostedView.wait(for: "\(step)") { model.session?.step == step }
  }

  /// Ends the calls that still wait.
  func end() { driver.answerAll() }
}

/// Fails at once, before anything else can happen, and keeps the bodies it was given.
struct FailingAtOnce: LetterExplaining {
  let bodies = OSAllocatedUnfairLock<[Data]>(initialState: [])

  func explain(
    _ letter: PreparedLetter, onBodySent: @escaping @Sendable () -> Void
  ) async throws(ExplainFailure) -> LetterResult {
    let body = letter.request.body
    bodies.withLock { $0.append(body) }
    throw .service
  }
}

/// The text in a request's body, read with nothing of the app.
func sentText(_ body: Data) throws -> String {
  let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
  return try #require(object["text"] as? String)
}
