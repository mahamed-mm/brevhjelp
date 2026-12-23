import Capture
import DocumentText
import LetterPipeline
import Recognition
import SwiftUI
import Testing

@testable import Brevhjelp

/// The page prompt, Error Unreadable and the sender picker (screens.md 2.5, 2.11). A sheet that is
/// presented cannot be drawn, so these are the pages that the sheets show. ScanCoverTests looks at
/// the sheets themselves.
@MainActor
struct ScanSnapshots {
  private let test: TestDependencies
  private let model: AppModel

  init() throws {
    test = try TestDependencies()
    var dependencies = test.dependencies(recognizer: Texts())
    dependencies.quality = { _ in .blurry }
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    model = AppModel(dependencies: dependencies)
    model.launch()
    model.startScan()
  }

  /// Finds text on the first page only.
  private struct Texts: LetterRecognizing {
    func recognize(
      _ pages: [CapturedPage]
    ) async throws(RecognitionFailure) -> RecognizedDocument {
      let lines = RunningExample.letterWithoutID.split(separator: "\n").map {
        TextLine(string: String($0), boundingBox: .zero, confidence: 1)
      }
      do {
        return try RecognizedDocument(
          pages: pages.map {
            RecognizedPage(number: $0.number, lines: $0.number == 1 ? lines : [])
          })
      } catch {
        throw .visionFailed
      }
    }
  }

  /// The same letter with `count` pages.
  private func session(pages count: Int) throws -> ScanSession {
    let session = try #require(model.session)
    session.scanned((1...count).map(RunningExample.page))
    return session
  }

  private struct Sheet<Page: View>: View {
    @ViewBuilder let page: Page
    var body: some View { SheetPage { page }.background(Color(.surfaceElevated)) }
  }

  // MARK: The page prompt

  private func prompt(_ session: ScanSession) -> some View {
    Sheet { PagesPrompt(model: model, session: session) {} }
  }

  @Test func onePage() throws {
    let session = try session(pages: 1)
    try snapshot("pages.one", .matrix) { _ in prompt(session) }
  }

  @Test func severalPages() throws {
    let session = try session(pages: 3)
    try snapshot("pages.several", .somali) { _ in prompt(session) }
  }

  @Test func moreThanSixPages() throws {
    let session = try session(pages: 7)
    try snapshot("pages.soft_cap", .somali) { _ in prompt(session) }
  }

  @Test func pagesAreRead() async throws {
    let session = try session(pages: 2)
    let reading = Task { await session.read() }
    while session.step == .pages { await Task.yield() }
    // Nothing waits between here and the pictures, so the read cannot end before them.
    #expect(session.step == .reading)
    try snapshot("pages.reading", .somali) { _ in prompt(session) }
    #expect(session.step == .reading)
    await reading.value
  }

  // MARK: Error Unreadable

  /// The card over dark paper, or from AX1, where it is a sheet, that sheet.
  private struct Unreadable: View {
    let screen: UnreadableView
    let l10n: LocalizationController
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
      if dynamicTypeSize.isAccessibilitySize { Sheet { screen.card(l10n).parts } } else { screen }
    }
  }

  @Test func unreadable() async throws {
    let session = try session(pages: 1)
    session.scannerFailed()
    #expect(session.failedReads == 1)
    try snapshot("unread.first", .matrix) { l10n in
      Unreadable(screen: UnreadableView(model: model, session: session), l10n: l10n)
    }
  }

  /// With the fourth tip and, as there are more pages, the names of those that were not read.
  @Test func unreadableAgain() async throws {
    let session = try session(pages: 3)
    await session.read()
    #expect(session.unreadablePages == [2, 3])
    model.retryUnreadable()
    session.scanned([RunningExample.page(2), RunningExample.page(3)])
    await session.read()
    #expect(session.failedReads == 2)
    try snapshot("unread.second", .somali) { l10n in
      Unreadable(screen: UnreadableView(model: model, session: session), l10n: l10n)
    }
  }

  // MARK: The sender picker

  private func picker(_ sender: SenderPage.Sender?) -> some View {
    Sheet { SenderPage(picked: .constant(sender), onContact: {}, onClose: {}) }
  }

  @Test func senders() throws {
    try snapshot("picker.list", .somali) { _ in picker(nil) }
  }

  @Test func senderWithAWebsite() throws {
    try snapshot("picker.contact", .somali) { _ in picker(.nav) }
  }

  @Test func senderWithout() throws {
    try snapshot("picker.fallback", .somali) { _ in picker(.kommune) }
  }
}
