import Capture
import CoreGraphics
import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import Redaction
import Testing

@testable import Brevhjelp

/// The seam that lets a UI test run a made-up letter through the app. The ID numbers it makes are
/// valid ones, so no message here may hold the text they are in: texts are compared first, and
/// only the outcome is expected.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct DebugLaunchTests {
  private nonisolated static let lettersWithNumbers = LetterFixtures.ids.filter {
    (try? LetterFixtures.load($0).text.contains(RedactedText.token)) == true
  }

  private func read(_ launch: DebugLaunch, photos: Int) async throws -> RecognizedDocument {
    let test = try TestDependencies()
    let pages = (1...photos).map { CapturedPage(number: $0, image: Self.photo) }
    return try await launch.dependencies(from: test.dependencies()).recognizer.recognize(pages)
  }

  private static let photo: CGImage = CGContext(
    data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    .makeImage()!

  // MARK: The letter

  @Test func thereAreLettersWithNumbers() {
    #expect(Self.lettersWithNumbers.count == 7)
  }

  /// Every letter comes back exactly as it is in the file, with the numbers of the seam removed.
  @Test(arguments: LetterFixtures.ids)
  func debugLetterRoundTrip(id: String) async throws {
    let text = try LetterFixtures.load(id).text
    let numbers = text.ranges(of: RedactedText.token).count
    let launch = DebugLaunch(environment: ["BH_LETTER": text])
    let count = try #require(launch.letter).pages.count
    let document = try await read(launch, photos: count)
    #expect(document.pageCount == PageMarker.pages(in: text).count + 1)
    let recognised = document.joinedText
    let hasToken = recognised.contains(RedactedText.token)
    #expect(!hasToken)
    let isUnchanged = recognised == text
    #expect(isUnchanged == (numbers == 0))

    let letter = LetterPipeline.prepare(document)
    let isTheSame = letter.text.value == text
    #expect(isTheSame)
    #expect(letter.removedCount == numbers)
    #expect(!letter.wasTruncated)
  }

  @Test(arguments: lettersWithNumbers)
  func theNumbersAreNewEachTime(id: String) async throws {
    let launch = DebugLaunch(environment: ["BH_LETTER": try LetterFixtures.load(id).text])
    let isTheSame =
      try await read(launch, photos: 1).joinedText == read(launch, photos: 1).joinedText
    #expect(!isTheSame)
  }

  @Test func eachPhotoGetsThePageWithItsPlace() async throws {
    let launch = DebugLaunch(environment: ["BH_LETTER": "NAV\n\nEn\n— Page 2 —\nTo\n— Page 2 —"])
    #expect(launch.letter?.pages == ["NAV\n\nEn", "To\n— Page 2 —"])
    let three = try await read(launch, photos: 3)
    #expect(three.pages.map(\.text) == ["NAV\n\nEn", "To\n— Page 2 —", ""])
    #expect(three.pages.flatMap(\.lines).allSatisfy { $0.boundingBox == .zero })
    #expect(try await read(launch, photos: 1).pages.map(\.text) == ["NAV\n\nEn"])
  }

  @Test func anUnreadableLetterHasNoText() async throws {
    let launch = DebugLaunch(
      environment: ["BH_LETTER": "NAV\n— Page 2 —\nTo", "BH_LETTER_MODE": "unreadable"])
    #expect(try await read(launch, photos: 2).pages.map(\.lines.count) == [0, 0])
  }

  @Test func theLetterIsNotInADescription() throws {
    let letter = try #require(
      DebugLaunch(environment: ["BH_LETTER": "CANARY-7Q4Z-NOT-LETTER"]).letter)
    var dumped = ""
    dump(letter, to: &dumped)
    #expect(!("\(letter)" + dumped).contains("CANARY"))
  }

  /// From "Scan a letter" to the preview, as a UI test goes.
  @Test func theWholeWayThroughTheModel() async throws {
    let text = try LetterFixtures.load("L05").text
    let test = try TestDependencies(camera: .denied)
    AppSettings(defaults: test.defaults).language = .nb
    let launch = DebugLaunch(environment: ["BH_LETTER": text, "BH_RESET": "1"])
    let model = AppModel(dependencies: launch.dependencies(from: test.dependencies()))
    model.launch()
    #expect(model.stage == .language)
    model.chooseLanguage(.so)
    model.acceptPromise()
    model.startScan()
    let session = try #require(model.session)
    session.scanned((1...2).map { CapturedPage(number: $0, image: Self.photo) })
    await session.read()
    #expect(session.step == .review)
    session.confirmText()
    let isTheSame = session.letter?.text.value == text
    #expect(isTheSame)
  }

  enum ScannerButton: String, CaseIterable { case all, one, cancel, fail }

  /// In the app as it is started, from the button to the letter.
  @Test(arguments: ScannerButton.allCases)
  func eachButtonOfTheScannerEndsTheScan(button: ScannerButton) async throws {
    let launch = DebugLaunch(environment: ["BH_LETTER": "NAV\n— Page 2 —\nTo\n— Page 3 —\nTre"])
    let test = try TestDependencies()
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .so
    settings.promiseSeen = true
    let model = AppModel(dependencies: launch.dependencies(from: test.dependencies()))
    model.launch()
    model.startScan()
    let session = try #require(model.session)
    let host = try await HostedView { BrevhjelpApp.root(model, launch: launch) }
    let identifier = "debug.scanner.\(button.rawValue)"
    try await HostedView.wait(for: "the scanner") {
      host.elements.contains { $0.identifier == identifier }
    }
    #expect(session.step == .scanning)
    try #require(host.elements.first { $0.identifier == identifier }).activate()
    switch button {
    case .all:
      #expect(session.step == .pages)
      #expect(session.pages.map(\.number) == [1, 2, 3])
    case .one:
      #expect(session.step == .pages)
      #expect(session.pages.map(\.number) == [1])
    case .cancel: #expect(model.session == nil)
    case .fail:
      #expect(session.step == .unreadable)
      #expect(session.failedReads == 1)
    }
  }

  // MARK: The camera

  @Test func theCameraIsAsTheTestAsks() async throws {
    func camera(_ environment: [String: String]) throws -> any CameraPermission {
      let test = try TestDependencies(camera: .denied)
      return DebugLaunch(environment: environment).dependencies(from: test.dependencies()).camera
    }
    #expect(try camera(["BH_CAMERA": "granted"]).status == .granted)
    let denied = try camera(["BH_CAMERA": "denied", "BH_LETTER": "NAV"])
    #expect(denied.status == .denied)
    #expect(await denied.request() == false)
    let asked = try camera(["BH_CAMERA": "notDetermined"])
    #expect(asked.status == .notDetermined)
    #expect(await asked.request())
    #expect(asked.status == .granted)
    // A letter needs the camera, unless the test says otherwise.
    #expect(try camera(["BH_LETTER": "NAV"]).status == .granted)
  }

  // MARK: The endpoint

  @Test(arguments: [
    "http://127.0.0.1:8787/v1/explain", "http://localhost:8788/v1/explain",
    "http://[::1]:8787/v1/explain", "http://127.0.0.1", "http://localhost/",
  ])
  func thisMachineIsAccepted(address: String) throws {
    #expect(DebugLaunch.loopback(address)?.absoluteString == address)
    let test = try TestDependencies()
    let explainer = DebugLaunch(environment: ["BH_ENDPOINT": address])
      .dependencies(from: test.dependencies()).explainer
    let endpoint = Mirror(reflecting: explainer).descendant("client", "some", "endpoint") as? URL
    #expect(endpoint?.absoluteString == address)
  }

  nonisolated static let otherAddresses = [
    "", " ", "127.0.0.1:8787", "http://", "http:///v1/explain",
    "http://127.0.0.1.example.com/v1/explain", "http://127.0.0.1.example.com:8787/v1/explain",
    "http://localhost.example.com/v1/explain", "http://localhost@example.com/v1/explain",
    "http://localhost:8787@example.com/v1/explain", "http://127.0.0.1@example.com",
    "http://someone@127.0.0.1:8787/v1/explain", "http://someone:word@localhost:8787/v1/explain",
    "http://@127.0.0.1/", "http://example.com/127.0.0.1", "http://example.com#@127.0.0.1/",
    "http://example.com?@127.0.0.1/", "http://127.0.0.1\\@example.com/",
    "http://127.0.0.1:8787\\@example.com/", "http://127.0.0.1%2eexample.com/",
    "http://127.0.0.1%00.example.com/", "http://127.0.0.1#.example.com",
    "http://127.0.0.1?.example.com", "http://127.0.0.1:port/", "http://127.0.0.1:",
    "http://127.0.0.2/", "http://0.0.0.0:8787/", "http://127.1/", "http://2130706433/",
    "http://192.168.1.10:8787/v1/explain", "http://[::]:8787/", "http://[::ffff:127.0.0.1]/",
    "http://[::1].example.com/", "http://[::1]@example.com/", "https://example.com/v1/explain",
    "https://127.0.0.1:8787/v1/explain", "ftp://127.0.0.1/", "file:///v1/explain",
    " http://127.0.0.1/", "http://127.0.0.1/\n", "http://127.0.0.1/ @example.com",
    "http://127.0.0.1\n.example.com/", "http://127.0.0.1\u{3002}example.com/",
    "http://127.0.0.\u{FF11}/", "http://127.0.0.1:\u{0661}/",
  ]

  /// An address that is not of this machine sends nothing, and not to the usual place either.
  @Test(arguments: otherAddresses)
  func everyOtherAddressSendsNothing(address: String) async throws {
    #expect(DebugLaunch.loopback(address) == nil)
    let test = try TestDependencies()
    let usual = HeldExplainer()
    let explainer = DebugLaunch(environment: ["BH_ENDPOINT": address])
      .dependencies(from: test.dependencies(explainer: usual)).explainer
    let letter = LetterPipeline.prepare(
      try RecognizedDocument(pages: [
        RecognizedPage(
          number: 1, lines: [TextLine(string: "NAV", boundingBox: .zero, confidence: 1)])
      ]))
    await #expect(throws: ExplainFailure.service) { try await explainer.explain(letter) {} }
    #expect(usual.calls.count == 0)
  }

  // MARK: The start

  /// What a phone has that was used before.
  private func usedPhone() throws -> TestDependencies {
    let test = try TestDependencies()
    let settings = AppSettings(defaults: test.defaults)
    settings.language = .nb
    settings.promiseSeen = true
    settings.historyEnabled = true
    UsageCounters(defaults: test.defaults, now: { test.now }).add(.scans)
    try FileManager.default.createDirectory(at: test.history, withIntermediateDirectories: true)
    try Data("record".utf8).write(to: test.history.appending(path: "record"))
    return test
  }

  @Test func resetLeavesNothing() throws {
    let test = try usedPhone()
    #expect(!test.stored.isEmpty)
    let dependencies = DebugLaunch(environment: ["BH_RESET": "1"])
      .dependencies(from: test.dependencies())
    #expect(test.stored.isEmpty)
    #expect(!FileManager.default.fileExists(atPath: test.history.path))
    #expect(AppModel(dependencies: dependencies).stage == .language)
  }

  @Test(arguments: [[:], ["BH_RESET": ""], ["BH_RESET": "0"], ["BH_LETTER": "NAV"]])
  func onlyResetDeletes(environment: [String: String]) throws {
    let test = try usedPhone()
    let before = test.stored.keys.sorted()
    _ = DebugLaunch(environment: environment).dependencies(from: test.dependencies())
    #expect(test.stored.keys.sorted() == before)
    #expect(FileManager.default.fileExists(atPath: test.history.appending(path: "record").path))
  }

  /// A UI test that is about a letter need not go through the first screens.
  @Test func aScanCanBeTheStart() throws {
    let test = try usedPhone()
    let launch = DebugLaunch(environment: ["BH_RESET": "1", "BH_SCAN": "1", "BH_LETTER": "NAV"])
    #expect(launch.opensScanner)
    let model = AppModel(dependencies: launch.dependencies(from: test.dependencies()))
    model.launch()
    #expect(model.stage == .main && model.l10n.language == .so)
    #expect(!model.settings.historyEnabled)
    model.startScan()
    #expect(model.session?.step == .scanning)
    #expect(!DebugLaunch(environment: ["BH_LETTER": "NAV", "BH_SCAN": "0"]).opensScanner)
  }

  /// Also with a word that no key knows.
  @Test(arguments: [[:], ["BH_CAMERA": "maybe", "BH_LETTER_MODE": "unreadable"]])
  func withoutAKeyTheAppIsAsItIs(environment: [String: String]) throws {
    let test = try TestDependencies()
    let (recognizer, explainer) = (HeldRecognizer(), HeldExplainer())
    let launch = DebugLaunch(environment: environment)
    let dependencies = launch.dependencies(
      from: test.dependencies(recognizer: recognizer, explainer: explainer))
    #expect(launch.letter == nil)
    #expect((dependencies.recognizer as? HeldRecognizer)?.calls === recognizer.calls)
    #expect((dependencies.explainer as? HeldExplainer)?.calls === explainer.calls)
    #expect(dependencies.camera as? TestCamera === test.camera)
  }
}
