import Capture
import CoreGraphics
import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import Recognition
import Testing

@testable import Brevhjelp

/// Takes an `AppModel` to any step of a letter. Keep it for as long as the model is used.
@MainActor struct ModelDriver {
  static let letter = """
    NAV
    Dato: 12.12.2026
    Vedtak om dagpenger
    Vi har behandlet søknaden din om dagpenger. Klagefristen er 6 uker fra datoen på dette brevet.
    """
  static let result = LetterResult(alreadyGuarded: RunningExample.explanation)

  let test: TestDependencies
  let recognizer = HeldRecognizer()
  let explainer = HeldExplainer()

  init() throws { test = try TestDependencies() }

  /// As on a phone that has the settings of `test`. Without a `camera` it is the one of `test`.
  func model(camera: (any CameraPermission)? = nil) -> AppModel {
    var dependencies = test.dependencies(recognizer: recognizer, explainer: explainer)
    if let camera { dependencies.camera = camera }
    return AppModel(dependencies: dependencies, clearWebsiteData: {})
  }

  /// Launched by someone who has been through the first launch.
  func readyModel(camera: (any CameraPermission)? = nil) -> AppModel {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    let model = model(camera: camera)
    model.launch()
    #expect(model.stage == .main)
    return model
  }

  /// With a letter of one page. `.reading` and `.sending` wait for `answerAll()`.
  func model(in step: ScanSession.Step) async throws -> AppModel {
    let model = readyModel()
    model.startScan()
    try await advance(model, to: step)
    #expect(model.session?.step == step)
    return model
  }

  /// From `.scanning`.
  func advance(_ model: AppModel, to step: ScanSession.Step) async throws {
    let session = try #require(model.session)
    if step == .scanning { return }
    session.scanned([page()])
    if step == .pages { return }
    let reading = Task { await session.read() }
    try await recognizer.calls.arrived()
    if step == .reading { return }
    let text = step == .unreadable ? "NAV" : Self.letter
    try await recognizer.calls.next().answer(.success(try document(text)))
    await reading.value
    if step == .review || step == .unreadable { return }
    session.confirmText()
    switch step {
    case .sending:
      Task { await model.send() }
      try await explainer.calls.arrived()
    case .failed: try await send(model, answer: .failure(.service))
    case .finished: try await send(model, answer: .success(Self.result))
    default: break
    }
  }

  func send(_ model: AppModel, answer: Result<LetterResult, ExplainFailure>) async throws {
    let sending = Task { await model.send() }
    try await explainer.calls.next().answer(answer)
    await sending.value
  }

  /// Ends the calls that are still waiting.
  func answerAll() {
    recognizer.calls.answerAll(.failure(.cancelled))
    explainer.calls.answerAll(.failure(.cancelled))
  }

  func page() -> CapturedPage {
    let context = CGContext(
      data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    return CapturedPage(number: 1, image: context.makeImage()!)
  }

  /// A letter of one page.
  func document(_ text: String) throws -> RecognizedDocument {
    try RecognizedDocument(pages: [
      RecognizedPage(
        number: 1,
        lines: text.split(separator: "\n").map {
          TextLine(string: String($0), boundingBox: .zero, confidence: 1)
        })
    ])
  }
}
