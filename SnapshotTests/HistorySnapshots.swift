import LetterPipeline
import LetterSchema
import SwiftUI
import Testing

@testable import Brevhjelp

/// The list of saved letters (screens.md 2.12). The letters are those of the mockup 09b, and one
/// that could not be explained.
@MainActor
struct HistorySnapshots {
  private let test: TestDependencies

  init() throws { test = try TestDependencies() }

  private func model() async -> AppModel {
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    settings.historyEnabled = true
    let model = AppModel(dependencies: test.dependencies())
    await model.history.retryPending()
    return model
  }

  private static let letters: [(saved: String, explanation: LetterExplanation?)] = [
    ("2026-10-12", nil),
    (
      "2026-10-15",
      RunningExample.with {
        $0.sender = "UDI"
        $0.letterType = .innkalling
        $0.letterDate = "2026-10-14"
      }
    ),
    (
      "2026-11-06",
      RunningExample.with {
        $0.sender = "Skatteetaten"
        $0.letterType = .informasjon
        $0.letterDate = "2026-11-03"
      }
    ),
    (
      "2026-11-30",
      RunningExample.with {
        $0.letterDate = "2026-11-28"
        $0.confidence = .low
      }
    ),
    ("2026-12-20", RunningExample.explanation),
  ]

  private func modelWithLetters() async throws -> AppModel {
    let model = await model()
    let letter = LetterPipeline.prepare(try RunningExample.document([RunningExample.letter]))
    for (saved, explanation) in Self.letters {
      test.now = try Date(saved + "T12:00:00Z", strategy: .iso8601)
      _ = await model.history.save(letter, LetterResult(alreadyGuarded: explanation))
    }
    try #require(model.history.rows.count == Self.letters.count)
    return model
  }

  private func screen(_ model: AppModel, _ l10n: LocalizationController) -> some View {
    model.l10n.setLanguage(l10n.language)
    return NavigationStack { HistoryView(model: model) }
  }

  @Test func empty() async throws {
    let model = await model()
    try snapshot("history.empty", .somali) { screen(model, $0) }
  }

  @Test func list() async throws {
    let model = try await modelWithLetters()
    try snapshot("history.list", .matrix) { screen(model, $0) }
  }

  @Test func listWithMoreContrast() async throws {
    let model = try await modelWithLetters()
    try snapshot("contrast.history.list", .single(rtl: false, contrast: true)) {
      screen(model, $0)
    }
  }

  private func saved(
    _ explanation: LetterExplanation
  ) throws -> some View {
    let record = HistoryRecord(
      id: UUID(), savedAt: Date(timeIntervalSince1970: 1_797_163_200),
      letter: LetterPipeline.prepare(try RunningExample.document([RunningExample.letter])),
      result: LetterResult(alreadyGuarded: explanation))
    return NavigationStack {
      SavedLetterPage(
        record: record, onAISheetClosed: {}, onLetterText: {}, onLeave: {}, onDelete: {})
    }
  }

  @Test func savedCopy() throws {
    let page = try saved(RunningExample.explanation)
    try snapshot("result.saved_copy", .somali) { _ in page }
  }

  @Test func savedCopyNotSure() throws {
    let page = try saved(RunningExample.with { $0.confidence = .low })
    try snapshot("low.a.saved", .somali) { _ in page }
  }

  /// The text alone: no photo is ever saved.
  @Test func savedText() throws {
    let text = FullText(saved: try RunningExample.redacted([RunningExample.letter]).value)
    try snapshot("fulltext.saved", .somali) { _ in
      FullTextView(text: text) {}.background(Color(.surfaceElevated))
    }
  }

  /// What saving means, before it is turned on (2.13).
  @Test func sheet() throws {
    try snapshot("history.sheet", .somali) { _ in
      HistorySheetView(onTurnOn: {}, onClose: {}).background(Color(.surfaceElevated))
    }
  }
}
