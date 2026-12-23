import Capture
import DocumentText
import LetterPipeline
import Recognition
import Redaction
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The viewer for the letter's text: with the photos for a letter in work, without for a saved one.
@MainActor @Suite(.timeLimit(.minutes(2)))
struct FullTextTests {
  private static let chip = "Lambarka aqoonsiga waa la saaray"
  private static let panel = "Qoraalka warqadda, sidii aan u akhrinnay"
  private static let canary = "CANARY-7Q4Z-NOT-LETTER"

  private func heading(_ page: Int, _ total: Int) -> String {
    "Qoraalka warqadda, bogga \(page) ee \(total)"
  }

  /// "nb" for "nb-Latn-NO", in the order they are heard.
  private func languages(_ element: HostedView.Element) -> [String] {
    element.spokenLanguages.map { String($0.prefix(2)) }
  }

  private func photos(_ count: Int) -> [CapturedPage] { (1...count).map(RunningExample.page) }

  // MARK: The two forms

  private static let paragraphs = RunningExample.letter
    .replacing(RedactedText.token, with: chip).components(separatedBy: "\n\n")

  /// Title, Close, the letter word for word, and its photo last.
  @Test func aLetterInWorkHasItsTextAndThenItsPhoto() async throws {
    let text = FullText(
      redacted: try RunningExample.redacted([RunningExample.letter]), photos: photos(1))
    let shown = try await HostedView { FullTextView(text: text) {} }.elements
    #expect(
      shown.map(\.label)
        == [heading(1, 1), "Xir", Self.panel] + Self.paragraphs + ["Sawirka bogga 1"])
    let photo = try #require(shown.last)
    #expect(photo.traits.contains(.image))
    #expect(!photo.traits.contains(.button))
    #expect(languages(photo) == ["so"])
    let lastWords = try #require(shown.dropLast().last)
    #expect(photo.frame.minY > lastWords.frame.maxY)
    // As wide as the panel of the text, and all of the paper.
    #expect(photo.frame.minX == 20)
    #expect(photo.frame.width == 362)
    #expect(abs(photo.frame.height - 362 * 877 / 620) < 1)
  }

  /// No photo is ever saved, so nothing says that there is one.
  @Test func aSavedLetterHasItsTextAlone() async throws {
    let shown = try await HostedView {
      FullTextView(text: FullText(saved: RunningExample.letter)) {}
    }.elements
    #expect(shown.map(\.label) == [heading(1, 1), "Xir", Self.panel] + Self.paragraphs)
    #expect(!shown.contains { $0.traits.contains(.image) })
  }

  /// The letter is Norwegian and the rest is in the app's language, also inside a paragraph.
  @Test func theLetterIsSpokenAsNorwegian() async throws {
    let letter = "NAV\n\nSaken gjelder \(RedactedText.token)."
    let live = FullText(redacted: try RunningExample.redacted([letter]), photos: photos(1))
    for text in [live, FullText(saved: letter)] {
      let shown = try await HostedView { FullTextView(text: text) {} }
      #expect(try languages(shown.element(heading(1, 1))) == ["so"])
      #expect(try languages(shown.element("Xir")) == ["so"])
      #expect(try languages(shown.element("NAV")) == ["nb"])
      #expect(try languages(shown.element("Saken gjelder \(Self.chip).")) == ["nb", "so", "nb"])
      #expect(!shown.elements.contains { $0.label.contains(RedactedText.token) })
    }
  }

  /// On Text Review nothing has been removed yet. The pages come as they were read, with the
  /// paragraphs that the preview will have.
  @Test func aLetterUnderReviewIsShownAsItWasRead() async throws {
    func line(_ text: String, y: CGFloat) -> TextLine {
      TextLine(
        string: text, boundingBox: CGRect(x: 0.1, y: y, width: 0.5, height: 0.02), confidence: 1)
    }
    let document = try RecognizedDocument(pages: [
      RecognizedPage(
        number: 1,
        lines: [
          line("NAV", y: 0.9), line("Dato: 12.12.2026", y: 0.87), line("Vedtak", y: 0.78),
          line("Hei Hodan", y: 0.75),
        ]),
      RecognizedPage(number: 2, lines: [line("Hilsen NAV", y: 0.9)]),
    ])
    let text = FullText(read: document, photos: photos(2))
    #expect(text.pages == ["NAV\nDato: 12.12.2026\n\nVedtak\nHei Hodan", "Hilsen NAV"])
    let shown = try await HostedView { FullTextView(text: text) {} }
    #expect(
      shown.elements.map(\.label) == [
        heading(1, 2), "Xir", "Bogga 1", "Bogga 2", Self.panel, "NAV\nDato: 12.12.2026",
        "Vedtak\nHei Hodan", "Sawirka bogga 1",
      ])
  }

  // MARK: Pages

  @Test(arguments: [true, false])
  func pagesAreShownOneAtATime(isSaved: Bool) async throws {
    let pages = ["NAV\nVedtak", "Side to", "Vedlegg"]
    let live = try RunningExample.redacted(pages)
    let text = isSaved ? FullText(saved: live.value) : FullText(redacted: live, photos: photos(3))
    #expect(text.pages == pages)
    let shown = try await HostedView { FullTextView(text: text) {} }
    let rows = ["Bogga 1", "Bogga 2", "Bogga 3"]
    for number in [1, 3, 2, 1] {
      try shown.element("Bogga \(number)").activate()
      try await HostedView.wait(for: "page \(number)") {
        shown.elements.first?.label == heading(number, 3)
      }
      let elements = shown.elements
      #expect(
        elements.map(\.label)
          == [heading(number, 3), "Xir"] + rows + [Self.panel, pages[number - 1]]
          + (isSaved ? [] : ["Sawirka bogga \(number)"]))
      #expect(
        elements.filter { $0.traits.contains(.selected) }.map(\.label) == ["Bogga \(number)"])
      for row in elements where rows.contains(row.label) {
        #expect(row.traits.contains(.button))
        #expect(row.identifier == "page.marker")
        #expect(row.frame.height.rounded() >= 56)
        #expect(languages(row) == ["so"])
      }
    }
  }

  private func scrollView(in view: UIView) -> UIScrollView? {
    view as? UIScrollView ?? view.subviews.lazy.compactMap(scrollView).first
  }

  /// A new page is read from its first word: it starts right under the rows, which stay where
  /// they were under the reader's finger.
  @Test func aNewPageBeginsAtItsTop() async throws {
    let text = FullText(
      redacted: try RunningExample.redacted([RunningExample.letter, RunningExample.letter]),
      photos: photos(2))
    let holder = Holder(text)
    let host = try await HostedView { Opener(holder: holder) }
    try await HostedView.wait(for: "the sheet") { isOpen(host) }
    let page = try #require(host.sheet.flatMap { scrollView(in: $0.view) })
    page.contentOffset.y = 40
    let row = try host.element("Bogga 2").frame
    try host.element("Bogga 2").activate()
    try await HostedView.wait(for: "page 2") {
      host.elements.contains { $0.label == heading(2, 2) }
    }
    #expect(page.contentOffset.y == 40)
    #expect(try host.element("Bogga 2").frame == row)
    let panel = try host.element(Self.panel).frame
    #expect(panel.minY > row.maxY && panel.minY < row.maxY + 60)
  }

  /// Split where `LetterText` marks a page, and nothing of the letter is lost or added.
  @Test(arguments: LetterFixtures.ids)
  func thePagesAreTheWholeLetter(id: String) throws {
    let letter = try LetterFixtures.load(id).text
    let pages = FullText(saved: letter).pages
    #expect(pages.count == (id == "L05" ? 2 : 1))
    var blocks: [LetterText.Block] = []
    for (index, page) in pages.enumerated() {
      if index > 0 { blocks.append(.page(index + 1)) }
      blocks += LetterText.Block.blocks(of: page)
    }
    #expect(blocks == LetterText.Block.blocks(of: letter))
  }

  /// A letter over the page limit is sent without its last page, and a result shows what was sent.
  @Test func aCutLetterHasThePagesThatWereSent() async throws {
    let letter = LetterPipeline.prepare(
      try RunningExample.document((1...11).map { "Side nummer \($0)" }))
    #expect(letter.wasTruncated)
    let text = FullText(redacted: letter.text, photos: photos(11))
    #expect(text.pages.count == 10)
    let shown = try await HostedView { FullTextView(text: text) {} }
    #expect(!shown.elements.contains { $0.label == "Bogga 11" })
    try shown.element("Bogga 10").activate()
    try await HostedView.wait(for: "page 10") { shown.elements.first?.label == heading(10, 10) }
    #expect(
      shown.elements.suffix(3).map(\.label) == [Self.panel, "Side nummer 10", "Sawirka bogga 10"])
  }

  /// The back of a sheet of paper. Its photo shows that it is blank.
  @Test func aPageWithoutTextStillHasItsPlace() async throws {
    let text = FullText(
      redacted: try RunningExample.redacted(["NAV", "", "Vedlegg"]), photos: photos(3))
    #expect(text.pages == ["NAV", "", "Vedlegg"])
    let shown = try await HostedView { FullTextView(text: text) {} }
    try shown.element("Bogga 2").activate()
    try await HostedView.wait(for: "page 2") { shown.elements.first?.label == heading(2, 3) }
    #expect(shown.elements.suffix(2).map(\.label) == [Self.panel, "Sawirka bogga 2"])
  }

  // MARK: As a sheet

  @Observable final class Holder {
    var text: FullText?
    var isShown = true
    init(_ text: FullText?) { self.text = text }
  }

  private struct Opener: View {
    @Bindable var holder: Holder

    var body: some View {
      Text(verbatim: "Behind").fullTextSheet(isShown: $holder.isShown, text: holder.text)
    }
  }

  private func isOpen(_ host: HostedView) -> Bool {
    host.elements.contains { $0.label == Self.panel } && host.sheet?.isBeingPresented == false
  }

  @Test func closeAndTheScrubBothCloseIt() async throws {
    let holder = Holder(FullText(saved: "NAV"))
    let host = try await HostedView { Opener(holder: holder) }
    try await HostedView.wait(for: "the sheet") { isOpen(host) }
    #expect(try host.element("Xir").identifier == "fulltext.close")
    #expect(try host.element(heading(1, 1)).identifier == "fulltext.heading")
    #expect(try host.element(heading(1, 1)).traits.contains(.header))
    try host.element("Xir").activate()
    try await HostedView.wait(for: "it to close") { host.sheet == nil }
    #expect(!holder.isShown)

    holder.isShown = true
    try await HostedView.wait(for: "the sheet again") { isOpen(host) }
    // The way of the swipe.
    #expect(try host.element(heading(1, 1)).escape())
    try await HostedView.wait(for: "it to close again") { host.sheet == nil }
    #expect(!holder.isShown)
  }

  @Test func itOpensAtTheFirstPageEachTime() async throws {
    let holder = Holder(FullText(saved: "NAV\n\u{2014} Page 2 \u{2014}\nHilsen"))
    let host = try await HostedView { Opener(holder: holder) }
    try await HostedView.wait(for: "the sheet") { isOpen(host) }
    try host.element("Bogga 2").activate()
    try await HostedView.wait(for: "page 2") {
      host.elements.contains { $0.label == heading(2, 2) }
    }
    try host.element("Xir").activate()
    try await HostedView.wait(for: "it to close") { host.sheet == nil }
    holder.isShown = true
    try await HostedView.wait(for: "the sheet again") { isOpen(host) }
    #expect(host.elements.contains { $0.label == heading(1, 2) })
  }

  // MARK: Privacy

  /// On Text Review the text and the photo can both show an ID number. The app's cover is above
  /// the sheet, so nothing of either is in the picture that the system takes.
  @Test func theCoverHidesTheTextAndThePhoto() async throws {
    let paper = CGRect(x: 0, y: 0, width: 620, height: 300)
    let picture = UIGraphicsImageRenderer(bounds: paper).image { context in
      UIColor.white.setFill()
      context.fill(paper)
      (Self.canary as NSString).draw(
        at: CGPoint(x: 40, y: 120), withAttributes: [.font: UIFont.systemFont(ofSize: 40)])
    }
    let page = CapturedPage(number: 1, image: try #require(picture.cgImage))
    let text = FullText(
      read: try RunningExample.document(["Vedtak om dagpenger"]), photos: [page])

    let scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let l10n = LocalizationController(language: .so)
    let window = UIWindow(windowScene: scene)
    window.windowLevel = .normal + 1
    window.rootViewController = UIHostingController(
      rootView: Opener(holder: Holder(text)).localized(by: l10n))
    window.isHidden = false
    try await HostedView.wait(for: "the sheet") {
      guard let sheet = window.rootViewController?.presentedViewController else { return false }
      return sheet.view.window != nil && !sheet.isBeingPresented
    }

    /// The scene as the system pictures it: every window, the highest last.
    func pictured() -> CGImage {
      let windows = scene.windows.filter { !$0.isHidden }.sorted { $0.windowLevel < $1.windowLevel }
      return UIGraphicsImageRenderer(bounds: scene.coordinateSpace.bounds).image { _ in
        for window in windows {
          window.drawHierarchy(in: window.frame, afterScreenUpdates: true)
        }
      }.cgImage!
    }
    func words(in picture: CGImage) async throws -> String {
      try await TextRecognizer().recognize([CapturedPage(number: 1, image: picture)]).joinedText
    }
    let center = NotificationCenter()
    let source = NSObject()
    let cover = PrivacyCoverController(center: center, ignoreSnapshot: {})
    cover.observe(object: source, scene: scene, style: .brevhjelp(l10n))

    let open = pictured()
    center.post(name: UIScene.willDeactivateNotification, object: source)
    let covered = pictured()
    center.post(name: UIScene.didActivateNotification, object: source)

    // The same reader finds both when nothing covers them.
    let seen = try await words(in: open)
    #expect(seen.contains("CANARY"))
    #expect(seen.contains("dagpenger"))
    let left = try await words(in: covered)
    #expect(left.trimmingCharacters(in: .whitespacesAndNewlines) == "Brevhjelp")
  }

  /// A screen of a letter as the callers build it.
  private struct LetterScreen: View {
    let model: AppModel
    @State private var isShown = false

    private var text: FullText? {
      guard let session = model.session else { return nil }
      if let document = session.document { return FullText(read: document, photos: session.pages) }
      return session.letter.map { FullText(redacted: $0.text, photos: session.pages) }
    }

    var body: some View {
      Group {
        if model.session == nil { Color(.bg) } else { LetterTextPill { isShown = true } }
      }
      .fullTextSheet(isShown: $isShown, text: text)
    }
  }

  private struct Stack: View {
    @Bindable var model: AppModel

    var body: some View {
      NavigationStack(path: $model.path) {
        Text(verbatim: "Start").navigationDestination(for: Route.self) { _ in
          LetterScreen(model: model)
        }
      }
    }
  }

  /// The letter goes while its text is open, and with it the screen that opened it.
  @Test(arguments: [ScanSession.Step.review, .finished])
  func nothingStaysWhenTheLetterEnds(step: ScanSession.Step) async throws {
    let driver = try ModelDriver()
    let model = try await driver.model(in: step)
    let host = try await HostedView { Stack(model: model) }
    try await HostedView.wait(for: "the screen") {
      host.elements.contains { $0.label == "Qoraalka warqadda" }
    }
    try host.element("Qoraalka warqadda").activate()
    try await HostedView.wait(for: "the sheet") { isOpen(host) }
    let words = ModelDriver.letter.components(separatedBy: "\n")
    func isLetterShown() -> Bool {
      host.elements.contains { element in
        element.traits.contains(.image) || words.contains { element.label.contains($0) }
      }
    }
    #expect(isLetterShown())

    model.endSession()
    // In one turn of the main queue, and not when the sheet has slid away.
    try await Task.sleep(for: .milliseconds(1))
    var samples: [Bool] = []
    try await HostedView.wait(for: "the start screen") {
      samples.append(isLetterShown())
      return host.sheet == nil && host.elements.contains { $0.label == "Start" }
    }
    #expect(!samples.contains(true))
    #expect(model.path == [])
    driver.answerAll()
  }

  /// Opened when there is no letter any more, it closes by itself.
  @Test func withoutALetterItCloses() async throws {
    let holder = Holder(nil)
    let host = try await HostedView { Opener(holder: holder) }
    try await HostedView.wait(for: "it to close") { !holder.isShown && host.sheet == nil }
    #expect(host.elements.map(\.label) == ["Behind"])
  }

  private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isRaised: Bool { lock.withLock { value } }
    func raise() { lock.withLock { value = true } }
  }

  /// White paper that raises the flag when its memory is freed.
  private func photo(raising flag: Flag) throws -> CGImage {
    let bytes = 20 * 30 * 4
    let memory = UnsafeMutableRawPointer.allocate(byteCount: bytes, alignment: 4)
    memory.initializeMemory(as: UInt8.self, repeating: 255, count: bytes)
    let provider = try #require(
      CGDataProvider(
        dataInfo: Unmanaged.passRetained(flag).toOpaque(), data: memory, size: bytes
      ) { info, data, _ in
        UnsafeMutableRawPointer(mutating: data).deallocate()
        Unmanaged<Flag>.fromOpaque(info!).takeRetainedValue().raise()
      })
    return try #require(
      CGImage(
        width: 20, height: 30, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 80,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
  }

  /// The viewer keeps nothing: when the letter is gone, so is the memory of its photo.
  @Test func thePhotoIsLetGo() async throws {
    let isFreed = Flag()
    let holder = Holder(nil)
    try autoreleasepool {
      holder.text = FullText(
        redacted: try RunningExample.redacted(["NAV"]),
        photos: [CapturedPage(number: 1, image: try photo(raising: isFreed))])
    }
    let host = try await HostedView { Opener(holder: holder) }
    try await HostedView.wait(for: "the sheet") { isOpen(host) }
    #expect(!isFreed.isRaised)
    holder.text = nil
    try await HostedView.wait(for: "the photo to go") { isFreed.isRaised && host.sheet == nil }
  }

  @Test func itDoesNotTellTheLetter() throws {
    let pages = [Self.canary, "NAV"]
    let texts = [
      FullText(read: try RunningExample.document(pages), photos: []),
      FullText(redacted: try RunningExample.redacted(pages), photos: []),
      FullText(saved: try RunningExample.redacted(pages).value),
    ]
    for text in texts {
      var dumped = ""
      dump(text, to: &dumped)
      for told in ["\(text)", String(reflecting: text), dumped] {
        #expect(!told.contains("CANARY"))
        #expect(told.contains("pages: 2"))
      }
    }
  }

  @Test func nothingCanBeCopied() async throws {
    let text = FullText(
      redacted: try RunningExample.redacted(["NAV", "Side to"]), photos: photos(2))
    let shown = try await HostedView { FullTextView(text: text) {} }
    #expect(shown.elements.count == 7)
    let names = shown.interactions.map { String(describing: type(of: $0)) }
    let ways = ["Menu", "Selection", "TextInteraction", "Drag", "ImageAnalysis"]
    #expect(names.filter { name in ways.contains { name.contains($0) } } == [])
  }

  // MARK: Every size

  /// Nothing is cut, printed over something else or outside the margins, at 375 to 440 pt.
  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func everyLineHasItsPlace(size: DynamicTypeSize, language: AppLanguage) throws {
    let live = FullText(
      redacted: try RunningExample.redacted([RunningExample.letterWithTwoIDs, "Vedlegg"]),
      photos: photos(2))
    let saved = FullText(saved: RunningExample.letter)
    for screen in Letter.screens {
      for (name, text) in [("live", live), ("saved", saved)] {
        let place = "\(name), \(screen) at \(size)"
        let page = FullTextPage(text: text, number: .constant(1)) {}
          .dynamicTypeSize(size).localized(by: LocalizationController(language: language))
        let lines = TextLines(width: screen - 40) { page }
        #expect(lines.boxes.count > 10, "\(place)")
        #expect(lines.overprints == [], "\(place)")
        #expect(lines.boxes.allSatisfy { $0.minX >= -1 && $0.maxX <= screen - 39 }, "\(place)")
        let cut = cutTexts(width: screen - 40) { page }
        #expect(!cut.isEmpty && !cut.contains(true), "\(place)")
      }
    }
  }

  @available(iOS 18, *)
  private final class CutTexts { var cut: [Bool] = [] }

  /// `cutTexts(height:textSize:)` for every width, and without drawing.
  @available(iOS 18, *)
  private func cutTexts(width: CGFloat, @ViewBuilder _ content: () -> some View) -> [Bool] {
    let texts = CutTexts()
    let renderer = ImageRenderer(
      content: content().frame(width: width)
        .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
          let _ = { texts.cut = layouts.map(\.layout.isTruncated) }()
          Color.clear
        })
    renderer.scale = 3
    renderer.render(rasterizationScale: 3) { _, _ in }
    return texts.cut
  }

  /// On a small phone with the largest text: one above the other, inside the margins.
  @Test func theLargestTextOnASmallPhone() async throws {
    let text = FullText(
      redacted: try RunningExample.redacted([RunningExample.letter, "Vedlegg"]), photos: photos(2))
    let small = HostedView.Screen(size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
    let shown = try await HostedView(textSize: .accessibilityExtraExtraExtraLarge, on: small) {
      FullTextView(text: text) {}
    }.elements
    #expect(shown.first?.label == heading(1, 2))
    #expect(shown.last?.label == "Sawirka bogga 1")
    #expect(shown.last?.frame.width == 335)
    for element in shown {
      #expect(element.frame.minX >= 20 && element.frame.maxX <= 355, "\(element.label)")
    }
    // From the first row of the switcher on: Close stands above the title at this size.
    let below = shown.dropFirst(2)
    for (upper, lower) in zip(below, below.dropFirst()) {
      #expect(upper.frame.maxY <= lower.frame.minY + 1, "\(lower.label)")
    }
  }
}
