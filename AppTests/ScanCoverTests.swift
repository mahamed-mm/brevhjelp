import Capture
import DocumentText
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The screens of the scan in the app itself, where the system's sheets come and go. Only the camera
/// is a stand-in.
@MainActor @Suite(.serialized, .timeLimit(.minutes(1)))
struct ScanCoverTests {
  private let driver: ModelDriver
  private let model: AppModel
  private let scanner = TestScanner()
  @MainActor private final class Notices { var all: [VoiceOverNotice] = [] }
  private let notices = Notices()

  init() throws {
    driver = try ModelDriver()
    model = driver.readyModel()
    model.startScan()
  }

  private var session: ScanSession { get throws { try #require(model.session) } }

  private func text(_ key: L10nKey, _ arguments: any CVarArg...) -> String {
    model.l10n.text(key, arguments: arguments)
  }

  /// The whole app with the scanner open.
  private func app(textSize: UIContentSizeCategory = .large) async throws -> HostedView {
    let host = try await HostedView(textSize: textSize) {
      RootView(model: model)
        .environment(\.scenePhase, .active)
        .environment(\.documentScanner, scanner.view)
        .environment(\.tellVoiceOver) { [notices] in notices.all.append($0) }
    }
    try await shows(host, .scanner)
    return host
  }

  private func labels(_ host: HostedView) -> [String] {
    host.elements.map(\.label).filter { $0 != "Sheet Grabber" }
  }

  private enum Place { case scanner, prompt, card }

  /// Until this is all there is, the sheets of before are gone, and nothing moves any more.
  private func shows(
    _ host: HostedView, _ place: Place, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    let titles = [
      Place.scanner: TestScanner.label, .prompt: text(.multipageQuestion),
      .card: text(.unreadHeading),
    ]
    try await HostedView.wait(for: "the \(place)", sourceLocation: sourceLocation) {
      let isLarge = host.sheet?.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
      let isSheet = place == .prompt || place == .card && isLarge == true
      return labels(host).filter(titles.values.contains) == [titles[place]]
        && (sheet(host) != nil) == isSheet && sheet(host)?.presentedViewController == nil
        && !isMoving(host)
    }
  }

  /// Until the scan cover is gone.
  private func closed(
    _ host: HostedView, sourceLocation: SourceLocation = #_sourceLocation
  ) async throws {
    try await HostedView.wait(for: "the end of the cover", sourceLocation: sourceLocation) {
      host.sheet == nil
    }
  }

  private func isMoving(_ host: HostedView) -> Bool {
    var next = host.sheet
    while let controller = next {
      if controller.isBeingPresented || controller.isBeingDismissed { return true }
      next = controller.presentedViewController
    }
    return false
  }

  /// The sheet over the scan cover.
  private func sheet(_ host: HostedView) -> UIViewController? {
    host.sheet?.presentedViewController
  }

  /// By its identifier: more than one control is called "Close" in Somali.
  private func tap(
    _ host: HostedView, _ key: L10nKey, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    let controls = host.elements.filter { $0.identifier == key.rawValue }
    try #require(controls.count == 1, "\(key.rawValue)", sourceLocation: sourceLocation)
    controls[0].activate()
  }

  private func page(_ color: UIColor = .white) -> CapturedPage {
    let image = UIGraphicsImageRenderer(size: CGSize(width: 30, height: 40)).image { context in
      color.setFill()
      context.fill(CGRect(x: 0, y: 0, width: 30, height: 40))
    }
    return CapturedPage(number: 1, image: image.cgImage!)
  }

  private func answer(_ texts: [String]) async throws {
    try await driver.recognizer.calls.next().answer(.success(RecognizedDocument(texts: texts)))
  }

  /// Longer than the system takes to close a cover and tell of it.
  private func later() async throws { try await Task.sleep(for: .milliseconds(1500)) }

  /// "Remove this page" counts only when the dialog has been open for a second.
  private func remove(_ host: HostedView) async throws {
    try await Task.sleep(for: .milliseconds(1100))
    try host.element(text(.pageactionsRemove)).activate()
  }

  // MARK: The way through

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func fromTheCameraToTheText(textSize: UIContentSizeCategory) async throws {
    let host = try await app(textSize: textSize)
    scanner.calls?.onFinish([page()])
    try await shows(host, .prompt)
    #expect(scanner.calls == nil)

    // One more page. The letter stays where it is.
    try tap(host, .multipageAdd)
    try await shows(host, .scanner)
    #expect(try session.step == .pages)
    let second = try #require(scanner.calls)
    second.onFinish([page()])
    second.onFinish([page()])
    try await shows(host, .prompt)
    #expect(try session.pages.count == 2)

    // The same, and no photo is taken.
    try tap(host, .multipageAdd)
    try await shows(host, .scanner)
    scanner.calls?.onCancel()
    try await shows(host, .prompt)
    #expect(try session.pages.count == 2)

    try tap(host, .multipageDone)
    try await answer([ModelDriver.letter, ""])
    try await closed(host)
    #expect(model.path == [.review])
    #expect(scanner.openings == 3)
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func anUnreadablePageIsTakenAgain(textSize: UIContentSizeCategory) async throws {
    let host = try await app(textSize: textSize)
    scanner.calls?.onFinish([page()])
    try await shows(host, .prompt)
    try tap(host, .multipageDone)
    // From one sheet to the other.
    try await answer(["NAV"])
    try await shows(host, .card)
    try tap(host, .unreadRetry)
    try await shows(host, .scanner)

    // No photo: the page still waits (P74).
    scanner.calls?.onCancel()
    try await shows(host, .card)
    try tap(host, .unreadRetry)
    try await shows(host, .scanner)
    scanner.calls?.onFinish([page()])
    try await shows(host, .prompt)
    #expect(try session.pages.count == 1)

    // Nobody knows the page after a failed camera: back to the prompt, sheet to sheet again.
    try tap(host, .multipageAdd)
    try await shows(host, .scanner)
    scanner.calls?.onFailure()
    try await shows(host, .card)
    try tap(host, .unreadRetry)
    try await shows(host, .prompt)
    try tap(host, .pageactionsCancel)
    try await closed(host)
    #expect(model.session == nil && model.path == [])
  }

  @Test func cancelInTheScanner() async throws {
    let host = try await app()
    scanner.calls?.onCancel()
    try await closed(host)
    #expect(model.session == nil && model.path == [])
  }

  /// A scan without a photo is a cancelled one. It leaves nobody in front of an empty screen.
  @Test func aScanWithoutPhotos() async throws {
    let host = try await app()
    scanner.calls?.onFinish([])
    try await closed(host)
    #expect(model.session == nil)
  }

  @Test func whatTheScannerReportsCountsOnce() async throws {
    let host = try await app()
    let first = try #require(scanner.calls)
    first.onFinish([page()])
    first.onFinish([page()])
    first.onCancel()
    first.onFailure()
    try await shows(host, .prompt)
    first.onFinish([page()])
    #expect(try session.pages.count == 1)
    #expect(try session.step == .pages)

    // Nor for the next letter.
    try tap(host, .pageactionsCancel)
    model.startScan()
    first.onCancel()
    first.onFailure()
    first.onFinish([page()])
    #expect(try session.step == .scanning)
    #expect(try session.pages.isEmpty)
    try await shows(host, .scanner)
  }

  /// The first scanner of this letter tells again while the one of "Add page" is open.
  @Test func anOldScannerDoesNotCloseTheNextOne() async throws {
    let host = try await app()
    let first = try #require(scanner.calls)
    first.onFinish([page()])
    try await shows(host, .prompt)
    try tap(host, .multipageAdd)
    try await shows(host, .scanner)
    first.onFinish([page()])
    first.onCancel()
    first.onFailure()
    #expect(try session.pages.count == 1)
    #expect(try session.failedReads == 0)
    #expect(try session.step == .pages)
    try await later()
    try await shows(host, .scanner)
    scanner.calls?.onFinish([page()])
    try await shows(host, .prompt)
    #expect(try session.pages.count == 2)
  }

  // MARK: No way out but the buttons (P96)

  @Test(arguments: [false, true])
  func thePromptCannotBeSwipedOrScrubbedAway(isReading: Bool) async throws {
    let host = try await app()
    scanner.calls?.onFinish([page(), page()])
    try await shows(host, .prompt)
    if isReading {
      try tap(host, .multipageDone)
      try await driver.recognizer.calls.arrived()
      try await HostedView.wait(for: "the wait") { labels(host).contains(text(.ocrReading)) }
    }
    let before = labels(host)
    let prompt = try #require(sheet(host))
    // UIKit does not let a finger take away what says this.
    #expect(prompt.isModalInPresentation)
    for element in host.elements { _ = element.escape() }
    // The system tells VoiceOver that a double tap here closes the sheet.
    try host.element("Sheet Grabber").activate()
    try await later()
    #expect(sheet(host) === prompt && !prompt.isBeingDismissed)
    #expect(labels(host) == before)
    #expect(try session.step == (isReading ? .reading : .pages))
    driver.answerAll()
  }

  // MARK: What is done to one page

  private func openActions(_ host: HostedView, page: Int) async throws {
    let count = try session.pages.count
    try host.element(text(.pageA11yThumb, String(page), String(count))).activate()
    do {
      try await HostedView.wait(for: "the dialog") {
        labels(host).contains(text(.pageactionsRemove)) && !isMoving(host)
      }
    } catch {
      let top = sheet(host)?.presentedViewController
      Issue.record("over the sheet: \(String(describing: top)), moving: \(isMoving(host))")
      throw error
    }
  }

  @Test func thePageActionsBelongToTheTappedPage() async throws {
    let host = try await app()
    scanner.calls?.onFinish([page(.white), page(.black), page(.white)])
    try await shows(host, .prompt)
    let photos = try session.pages.map(\.image)

    try await openActions(host, page: 2)
    #expect(labels(host).contains(text(.pageMarker, "2")))
    #expect(labels(host).contains(text(.pageactionsRetake)))
    try await remove(host)
    try await shows(host, .prompt)
    #expect(try session.pages.map(\.image) == [photos[0], photos[2]])
    #expect(try session.pages.map(\.number) == [1, 2])

    try await openActions(host, page: 1)
    try host.element(text(.pageactionsRetake)).activate()
    try await shows(host, .scanner)
    #expect(model.counters.total(.retakes) == 1)
    let new = page(.gray)
    scanner.calls?.onFinish([new])
    try await shows(host, .prompt)
    #expect(try session.pages.map(\.image) == [new.image, photos[2]])

    try await openActions(host, page: 2)
    try host.element(text(.pageactionsRetake)).activate()
    try await shows(host, .scanner)
    let last = page(.black)
    scanner.calls?.onFinish([last])
    try await shows(host, .prompt)
    #expect(try session.pages.map(\.image) == [new.image, last.image])
  }

  /// P109: this Cancel closes the dialog. The one at the top of the sheet leaves the letter.
  @Test func theTwoCancelsAreNotMixedUp() async throws {
    let host = try await app()
    scanner.calls?.onFinish([page(), page()])
    try await shows(host, .prompt)
    try await openActions(host, page: 1)
    let dialog = try #require(sheet(host)?.presentedViewController as? UIAlertController)
    #expect(
      dialog.actions.map(\.title) == [
        text(.pageactionsRetake), text(.pageactionsRemove), text(.pageactionsCancel),
      ])
    #expect(dialog.actions.map(\.style) == [.default, .destructive, .cancel])
    // From iOS 26 its Cancel is a tap beside it, or a scrub.
    let remove = try host.element(text(.pageactionsRemove))
    #expect(remove.escape())
    try await shows(host, .prompt)
    #expect(try session.pages.count == 2)
    #expect(try session.step == .pages)
    // It opens for the same page again.
    try await openActions(host, page: 1)
    #expect(try host.element(text(.pageactionsRemove)).escape())
    try await shows(host, .prompt)
    try tap(host, .pageactionsCancel)
    try await closed(host)
    #expect(model.session == nil)
  }

  /// Close the dialog, tap another page, tap Done, before the dialog is gone.
  @Test func noDialogOpensOverTheWait() async throws {
    let host = try await app()
    scanner.calls?.onFinish([page(), page()])
    try await shows(host, .prompt)
    try await openActions(host, page: 1)
    let dialog = sheet(host)?.presentedViewController
    #expect(try host.element(text(.pageactionsRemove)).escape())
    try host.element(text(.pageA11yThumb, "2", "2")).activate()
    try tap(host, .multipageDone)
    #expect(sheet(host)?.presentedViewController === dialog)
    try await driver.recognizer.calls.arrived()
    try await HostedView.wait(for: "the end of the dialog") {
      sheet(host)?.presentedViewController !== dialog
    }
    try await later()
    #expect(sheet(host) != nil && sheet(host)?.presentedViewController == nil)
    #expect(labels(host).contains(text(.ocrReading)))
    #expect(try session.step == .reading)
    driver.answerAll()
  }

  @Test func removingTheLastPageOpensTheScanner() async throws {
    let host = try await app()
    scanner.calls?.onFinish([page()])
    try await shows(host, .prompt)
    try await openActions(host, page: 1)
    try await remove(host)
    try await shows(host, .scanner)
    #expect(try session.pages.isEmpty)
    #expect(notices.all.isEmpty)
  }

  // MARK: The sheet of Error Unreadable from AX1

  private func unreadableSheet() async throws -> HostedView {
    let host = try await app(textSize: .accessibilityMedium)
    scanner.calls?.onFailure()
    try await shows(host, .card)
    return host
  }

  @Test func swipedAwayTheSheetDoesWhatCloseDoes() async throws {
    let host = try await unreadableSheet()
    #expect(try #require(host.elements.last).escape())
    try await closed(host)
    #expect(model.session == nil && model.path == [])
    #expect(model.counters.total(.unreadable) == 1)
    try await later()
    #expect(model.counters.total(.unreadable) == 1)
  }

  /// Whatever the system still tells of the old sheet: the next letter is on the same step by then.
  @Test func closeDoesNotTouchTheNextLetter() async throws {
    let host = try await unreadableSheet()
    try tap(host, .unreadClose)
    #expect(model.session == nil)
    model.startScan()
    let next = try session
    next.scannerFailed()
    try await later()
    #expect(model.session === next)
    #expect(next.step == .unreadable)
    #expect(model.counters.total(.unreadable) == 1)
    try await shows(host, .card)
    // This one can still be swiped away.
    #expect(try #require(host.elements.last).escape())
    try await closed(host)
    #expect(model.counters.total(.unreadable) == 2)
  }

  /// The same letter comes back to this step before the old sheet is gone: the camera failed again.
  @Test func tryAgainDoesNotEndTheLetter() async throws {
    let host = try await unreadableSheet()
    let letter = try session
    try tap(host, .unreadRetry)
    #expect(letter.step == .scanning)
    try await HostedView.wait(for: "the scanner") { scanner.calls != nil }
    scanner.calls?.onFailure()
    #expect(letter.step == .unreadable && letter.failedReads == 2)
    try await later()
    #expect(model.session === letter)
    #expect(letter.step == .unreadable)
    #expect(model.counters.total(.unreadable) == 0)
    try await shows(host, .card)
    #expect(labels(host).contains(text(.unreadTip4)))
    #expect(try #require(host.elements.last).escape())
    try await closed(host)
    #expect(model.counters.total(.unreadable) == 1)
  }

  /// The card comes by itself, while a finger may be tapping what it waited for. Here it is a sheet
  /// over the cover; `ScanFlowTests` asks the other form.
  @Test func theCardAsASheetTakesNoTapWhenItComes() async throws {
    let host = try await app(textSize: .accessibilityMedium)
    func isReached() -> Bool {
      let heading = host.elements.first { $0.identifier == L10nKey.unreadHeading.rawValue }
      guard let place = heading?.frame else { return false }
      return host.reachesPage(sheet(host), at: place)
    }
    let start = ContinuousClock.now
    scanner.calls?.onFailure()
    var early = 0
    while ContinuousClock.now - start < .milliseconds(480) {
      if isReached() { early += 1 }
      try await Task.sleep(for: .milliseconds(5))
    }
    #expect(early == 0)
    #expect(sheet(host) != nil)
    try await HostedView.wait(for: "taps") { isReached() }
  }

  // MARK: The sender picker over the card

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func thePickerClosesAlone(textSize: UIContentSizeCategory) async throws {
    let host = try await app(textSize: textSize)
    scanner.calls?.onFailure()
    try await shows(host, .card)
    try tap(host, .unreadCant)
    let heading = text(.pickerHeading)
    try await HostedView.wait(for: "the picker") {
      labels(host).contains(heading) && !isMoving(host)
    }
    try tap(host, .pickerKommune)
    try await HostedView.wait(for: "the page") { labels(host).contains(text(.pickerFallback)) }
    try tap(host, .sheetClose)
    try await shows(host, .card)
    #expect(try session.step == .unreadable)
    #expect(model.counters.total(.contactTaps) == 0)
    try await later()
    #expect(try session.step == .unreadable)
    try tap(host, .unreadClose)
    try await closed(host)
    #expect(model.counters.total(.unreadable) == 1)
  }

  // MARK: What nobody else may see

  /// Every window as the system pictures it, the highest last. While something moves, draw what is
  /// on the screen: to wait for an update keeps the system from ending the movement.
  private func picture(of scene: UIWindowScene, whileMoving: Bool = false) -> CGImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let bounds = scene.coordinateSpace.bounds
    return UIGraphicsImageRenderer(bounds: bounds, format: format).image { _ in
      for window in scene.windows.filter({ !$0.isHidden })
        .sorted(by: { $0.windowLevel < $1.windowLevel })
      {
        window.drawHierarchy(in: window.frame, afterScreenUpdates: !whileMoving)
      }
    }.cgImage!
  }

  private func has(_ picture: CGImage, pixel isWanted: (_ rgb: [Int]) -> Bool) -> Bool {
    let (width, height) = (picture.width, picture.height)
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    CGContext(
      data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      .draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
    return stride(from: 0, to: bytes.count, by: 4).contains { start in
      isWanted((0..<3).map { Int(bytes[start + $0]) })
    }
  }

  private func pictureShows(_ color: UIColor, in scene: UIWindowScene) -> Bool {
    var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
    color.getRed(&red, green: &green, blue: &blue, alpha: nil)
    let wanted = [red, green, blue].map { Int($0 * 255) }
    return has(picture(of: scene)) { rgb in zip(rgb, wanted).allSatisfy { abs($0 - $1) < 12 } }
  }

  /// A photo of this colour is seen also when it is nearly gone: nothing else here is so far from
  /// green.
  private static let paper = UIColor(red: 1, green: 0, blue: 1, alpha: 1)
  private func showsPaper(_ picture: CGImage) -> Bool {
    has(picture) { min($0[0], $0[2]) - $0[1] > 30 }
  }

  /// Photos can show an ID number. Neither they nor the scanner are in the app switcher's picture.
  @Test func theCoverHidesTheScannerAndThePages() async throws {
    let host = try await app()
    let scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    func covered(_ color: UIColor) {
      #expect(pictureShows(color, in: scene))
      NotificationCenter.default.post(name: UIScene.willDeactivateNotification, object: scene)
      #expect(PrivacyCoverController.shared.isCoverVisible)
      #expect(!pictureShows(color, in: scene))
      NotificationCenter.default.post(name: UIScene.didActivateNotification, object: scene)
      #expect(!PrivacyCoverController.shared.isCoverVisible)
    }
    covered(TestScanner.color)
    scanner.calls?.onFinish([page(Self.paper)])
    try await shows(host, .prompt)
    #expect(!pictureShows(TestScanner.color, in: scene))
    covered(Self.paper)
  }

  enum Ending: CaseIterable { case cancel, startOver, ended, endedAnimated }

  /// The sheet slides for up to half a second after the letter has ended.
  @Test(arguments: Ending.allCases)
  func noPhotoIsOnTheSheetWhileItSlidesAway(ending: Ending) async throws {
    let host = try await app()
    let scene = try #require(
      UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let photos = ["1", "2"].map { text(.pageA11yThumb, $0, "2") }
    scanner.calls?.onFinish([page(Self.paper), page(Self.paper)])
    try await shows(host, .prompt)
    #expect(showsPaper(picture(of: scene, whileMoving: true)))
    #expect(Set(photos).isSubset(of: labels(host)))

    switch ending {
    case .cancel: try tap(host, .pageactionsCancel)
    case .startOver: try tap(host, .multipageStartOver)
    case .ended: model.endSession()
    case .endedAnimated: withAnimation(.linear(duration: 0.5)) { model.endSession() }
    }
    // The change has to reach the screen first.
    try await Task.sleep(for: .milliseconds(50))
    // Nothing is examined before it has ended, because that takes longer than the slide.
    var looks: [(picture: CGImage, labels: [String])] = []
    try await HostedView.wait(for: "the end of the sheet") {
      guard sheet(host) != nil else { return true }
      looks.append((picture(of: scene, whileMoving: true), labels(host)))
      return false
    }
    #expect(!looks.isEmpty)
    #expect(looks.filter { showsPaper($0.picture) }.count == 0, "of \(looks.count)")
    #expect(looks.filter { $0.labels.contains(where: photos.contains) }.count == 0)
    #expect(looks.filter { $0.labels.contains(text(.multipageCount, 0)) }.count == 0)
    // Nor is anything read.
    #expect(looks.filter { $0.labels.contains(text(.ocrReading)) }.count == 0)
    #expect(notices.all.isEmpty)
    if ending == .startOver { try await shows(host, .scanner) } else { try await closed(host) }
  }

  /// The letter ends half a second before its cover is gone.
  @Test func nothingIsLeftWhenTheLetterHasEnded() async throws {
    let empty = driver.readyModel()
    #expect(empty.session == nil)
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
    window.rootViewController = UIHostingController(
      rootView: ScanFlowView(model: empty).localized(by: empty.l10n))
    window.isHidden = false
    window.layoutIfNeeded()
    #expect(window.rootViewController?.presentedViewController == nil)
    #expect(window.rootViewController?.view.bounds.size == CGSize(width: 402, height: 874))
  }
}
