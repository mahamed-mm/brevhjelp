import SwiftUI
import Testing
import UIKit
import os

@testable import Brevhjelp

@MainActor
struct SnapshotHelperTests {
  // MARK: Size

  /// How a screen may hold its content.
  enum Container: CaseIterable {
    case plain, scrollView, navigationStack
  }

  @ViewBuilder private func contained(
    in container: Container, @ViewBuilder _ content: () -> some View
  ) -> some View {
    switch container {
    case .plain: content()
    case .scrollView: ScrollView { content() }
    case .navigationStack: NavigationStack { ScrollView { content() }.background(Color(.bg)) }
    }
  }

  /// 2730 is the highest picture `drawHierarchy` can make.
  @Test(arguments: [2730, 2731, 9000])
  func tallContentIsNotBlankAtTheEnd(height: Int) throws {
    let tall = try picture(SnapshotCase()) { _ in
      ScrollView {
        VStack(spacing: 0) {
          Color(.surface).frame(height: CGFloat(height - 62 - 34 - 40))
          Color(.primary).frame(height: 40)
        }
      }
    }
    #expect(tall.height == height)
    #expect(tall.hex(200, height / 2) == hex(.surface))
    try expectABarAtTheEnd(of: tall)
    #expect(tall.hex(200, height - 1) == hex(.bg))
  }

  /// A long text at the largest size, with a bar after it that must be whole.
  private var longText: some View {
    VStack(spacing: 0) {
      Text(verbatim: RunningExample.explanation.summarySo).typeStyle(.paragraph)
      Color(.primary).frame(height: 40)
    }
  }

  private func expectABarAtTheEnd(of picture: Picture) throws {
    let bar = picture.rows(of: hex(.primary))
    #expect(bar.count >= 38)
    // It ends where the area of the home indicator begins.
    #expect(try abs(#require(bar.last) - (picture.height - 34 - 1)) <= 1)
  }

  @Test(arguments: [Container.scrollView, .navigationStack])
  func ax5SomaliIsNotCutAtTheBottom(_ container: Container) throws {
    let picture = try picture(SnapshotCase(isAX5: true)) { _ in
      contained(in: container) { longText }
    }
    #expect(picture.width == 402)
    #expect(picture.height > 1500)
    try expectABarAtTheEnd(of: picture)
  }

  /// On a phone these are squeezed into one screen, and the rest of the text cannot be read.
  @Test(arguments: [false, true])
  func aScreenThatDoesNotScrollFails(isInNavigationStack: Bool) throws {
    let error = #expect(throws: SnapshotError.self) {
      _ = try picture(SnapshotCase(isAX5: true)) { _ in
        if isInNavigationStack { NavigationStack { longText } } else { longText }
      }
    }
    guard case .doesNotScroll(let points) = try #require(error) else {
      Issue.record("\(String(describing: error))")
      return
    }
    #expect(points > 1000)
    #expect(error?.description.contains("\(points) pt") == true)
  }

  /// 778 pt are left between the status bar and the home indicator.
  @Test func theLastPointOfAScreenCounts() throws {
    func screen(_ height: CGFloat) throws -> Picture {
      try picture(SnapshotCase()) { _ in Color(.primary).frame(height: height) }
    }
    #expect(try screen(778).height == 874)
    #expect(throws: SnapshotError.doesNotScroll(by: 1)) { _ = try screen(779) }
    #expect(throws: SnapshotError.doesNotScroll(by: 122)) { _ = try screen(900) }
  }

  /// The window grows for the scroll view, which must not make room for what is outside it.
  @Test func tallContentBesideAScrollViewFails() throws {
    let scroll = ScrollView { Color(.surface).frame(height: 2000) }
    let pinned = Color(.primary).frame(height: 900)
    #expect(throws: SnapshotError.doesNotScroll(by: 122)) {
      _ = try picture(SnapshotCase()) { _ in
        scroll.safeAreaInset(edge: .bottom, spacing: 0) { pinned }
      }
    }
    #expect(throws: SnapshotError.doesNotScroll(by: 122)) {
      _ = try picture(SnapshotCase()) { _ in
        VStack(spacing: 0) {
          pinned
          scroll
        }
      }
    }
  }

  /// The controller of the page underneath has no height, which is not a page that is too high.
  @Test func aPushedPageFits() throws {
    let picture = try picture(SnapshotCase()) { _ in
      NavigationStack(path: .constant([1])) {
        Color(.surface).navigationDestination(for: Int.self) { _ in
          ScrollView { Color(.surface).frame(height: 2000) }
        }
      }
    }
    #expect(picture.height > 2000 + 62 + 34)
  }

  @Test func aPinnedBarIsBelowTheContent() throws {
    let picture = try picture(SnapshotCase()) { _ in
      ScrollView { Color(.surface).frame(height: 2000) }
        .safeAreaInset(edge: .bottom, spacing: 0) { Color(.primary).frame(height: 40) }
    }
    #expect(picture.height == 62 + 2000 + 40 + 34)
    #expect(picture.hex(200, 62 + 1990) == hex(.surface))
  }

  /// A component is not a screen: it may be as high as it likes.
  @Test func onlyAComponentGrowsToItsContent() throws {
    let component = try picture(SnapshotCase(isAX5: true), of: "components.card") { _ in longText }
    #expect(component.height > 1500)
    try expectABarAtTheEnd(of: component)
    #expect(throws: SnapshotError.self) {
      _ = try picture(SnapshotCase(isAX5: true), of: "component.card") { _ in longText }
    }
  }

  /// The stack guesses its height from the first rows, which are higher than the others.
  @Test func aLazyStackLeavesNoEmptySpace() throws {
    let heights = (0..<80).map { $0 < 10 ? 120 : 30 + $0 % 5 * 7 }
    let picture = try picture(SnapshotCase()) { _ in
      ScrollView {
        LazyVStack(spacing: 0) {
          ForEach(heights.indices, id: \.self) { row in
            Color(row == 79 ? .primary : .surface).frame(height: CGFloat(heights[row]))
          }
        }
      }
    }
    #expect(picture.height == 62 + heights.reduce(0, +) + 34)
    try expectABarAtTheEnd(of: picture)
  }

  @Test(arguments: Container.allCases)
  func shortContentFillsOneScreen(_ container: Container) throws {
    let picture = try picture(SnapshotCase()) { _ in
      contained(in: container) { Color(.primary).frame(height: 40) }
    }
    #expect(picture.width == 402)
    #expect(picture.height == 874)
    #expect(picture.rows(of: hex(.primary)).count >= 38)
    #expect(picture.hex(0, 0) == hex(.bg))
    #expect(picture.hex(401, 873) == hex(.bg))
  }

  @Test func aSpacerDoesNotGrowTheWindow() throws {
    let picture = try picture(SnapshotCase()) { _ in
      VStack(spacing: 0) {
        Color(.primary).frame(height: 40)
        Spacer()
        Color(.primary).frame(height: 40)
      }
    }
    #expect(picture.height == 874)
    let bars = picture.rows(of: hex(.primary))
    #expect(try abs(#require(bars.first) - 62) <= 1)
    #expect(try abs(#require(bars.last) - (874 - 34 - 1)) <= 1)
  }

  @Test func contentThatStaysCutStops() {
    #expect(throws: SnapshotError.cut(by: 100)) {
      _ = try picture(SnapshotCase()) { _ in
        ScrollView { Color(.primary).frame(height: 300) }.frame(height: 200)
      }
    }
  }

  @Test func ax5IsTallerThanDefault() throws {
    func height(isAX5: Bool) throws -> Int {
      try picture(SnapshotCase(isAX5: isAX5)) { _ in
        ScrollView {
          Text(verbatim: RunningExample.explanation.summarySo).typeStyle(.paragraph)
        }
      }.height
    }
    #expect(try height(isAX5: true) > height(isAX5: false))
  }

  // MARK: Appearance

  @Test func darkDiffersFromLight() throws {
    let light = try picture(SnapshotCase()) { _ in Color(.primary).frame(height: 40) }
    let dark = try picture(SnapshotCase(isDark: true)) { _ in Color(.primary).frame(height: 40) }
    #expect(dark.mismatch(with: light) != nil)
    #expect(light.hex(200, 0) == hex(.bg))
    #expect(dark.hex(200, 0) == hex(.bg, isDark: true))
    #expect(dark.rows(of: hex(.primary, isDark: true)).count >= 38)
  }

  @Test(arguments: [false, true])
  func increaseContrastReachesTheAssetCatalog(isDark: Bool) throws {
    func border(isHighContrast: Bool) throws -> String {
      let snapshotCase = SnapshotCase(isDark: isDark, isHighContrast: isHighContrast)
      let picture = try picture(snapshotCase) { _ in Color(.border) }
      return picture.hex(200, 400)
    }
    #expect(try border(isHighContrast: false) == hex(.border, isDark: isDark))
    #expect(try border(isHighContrast: true) == hex(.borderStrong, isDark: isDark))
  }

  @Test(arguments: [false, true])
  func leadingIsOnTheForcedSide(isRightToLeft: Bool) throws {
    let picture = try picture(SnapshotCase(isRightToLeft: isRightToLeft)) { _ in
      Color(.primary).frame(width: 40, height: 40)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    let row = try #require(picture.rows(of: hex(.primary), x: isRightToLeft ? 401 : 0).first)
    #expect(picture.hex(isRightToLeft ? 0 : 401, row) == hex(.bg))
  }

  /// SwiftUI passes its own direction to the UIKit views inside it, but not to the window.
  @Test func theWindowFollowsTheForcedDirection() throws {
    var directions: [UITraitEnvironmentLayoutDirection?] = []
    for isRightToLeft in [false, true] {
      _ = try picture(SnapshotCase(isRightToLeft: isRightToLeft)) { _ in
        WindowProbe { directions.append($0.traitCollection.layoutDirection) }
      }
    }
    #expect(directions == [.leftToRight, .rightToLeft])
  }

  @Test(arguments: AppLanguage.allCases)
  func contentGetsTheLanguage(_ language: AppLanguage) throws {
    var given: AppLanguage?
    var locale: Locale?
    _ = try picture(SnapshotCase(language: language)) { localization in
      LocaleProbe {
        given = localization.language
        locale = $0
      }
    }
    #expect(given == language)
    #expect(locale == language.locale)
  }

  // MARK: Timing

  @Test func coreAnimationStandsAtItsFirstFrame() throws {
    for _ in 0..<3 {
      let picture = try picture(SnapshotCase()) { _ in SlidingBar().frame(height: 40) }
      #expect(!picture.rows(of: hex(.primary), x: 0).isEmpty)
      #expect(picture.rows(of: hex(.primary), x: 24).isEmpty)
    }
  }

  @Test func animationsAndCursorsDoNotChangeThePicture() throws {
    let pictures = try (0..<4).map { _ in
      try picture(SnapshotCase()) { _ in
        VStack {
          PulsingBar()
          ProgressView()
          FocusedField().frame(height: 40)
        }
      }
    }
    for other in pictures.dropFirst() { #expect(other == pictures[0]) }
    // The bar is 300 pt wide at the end of its animation, so x = 60 is inside it.
    #expect(!pictures[0].rows(of: hex(.primary), x: 60).isEmpty)
  }

  // MARK: Comparison

  /// The limits of `Picture` rest on this: not one pixel differs.
  @Test(arguments: [
    SnapshotCase(), SnapshotCase(isDark: true), SnapshotCase(isAX5: true),
    SnapshotCase(isDark: true, isAX5: true), SnapshotCase(isRightToLeft: true),
    SnapshotCase(isHighContrast: true),
  ])
  func theSameViewGivesTheSamePicture(_ snapshotCase: SnapshotCase) throws {
    let first = try picture(snapshotCase) { _ in LetterSample() }
    for _ in 0..<2 {
      #expect(try picture(snapshotCase) { _ in LetterSample() } == first)
    }
  }

  @Test func onePixelShiftFails() throws {
    let there = try picture(SnapshotCase()) { _ in LetterSample() }
    let moved = try picture(SnapshotCase()) { _ in LetterSample().offset(x: 1) }
    #expect(moved.mismatch(with: there) != nil)
  }

  /// Equal in light and 7 apart in dark, so only the dark picture can tell them from each other.
  @Test func swappedNearColoursFail() throws {
    let right = try picture(SnapshotCase(isDark: true)) { _ in Color(.bg) }
    let wrong = try picture(SnapshotCase(isDark: true)) { _ in Color(.deadlineText) }
    #expect(wrong.mismatch(with: right) != nil)
  }

  /// 3 and 8 are the digits most alike. All the rest of a high picture is the same. The two
  /// heights are drawn in the two ways of `SnapshotWindow.draw()`.
  @Test(arguments: [2000, 6000], [false, true])
  func oneChangedDigitFails(height: Int, isDark: Bool) throws {
    func dated(_ date: String) throws -> Picture {
      try picture(SnapshotCase(isDark: isDark)) { _ in
        ScrollView {
          Color(.surface).frame(height: CGFloat(height))
          Text(verbatim: date).typeStyle(.body)
        }
      }
    }
    let right = try dated("23.01.2027")
    #expect(right.height > height)
    #expect(try dated("23.01.2027").mismatch(with: right) == nil)
    #expect(try dated("28.01.2027").mismatch(with: right) != nil)
    #expect(try dated("23.01.2021").mismatch(with: right) != nil)
  }

  @Test func anotherHeightFails() throws {
    let short = try picture(SnapshotCase()) { _ in Color(.bg) }
    let tall = try picture(SnapshotCase()) { _ in ScrollView { Color(.bg).frame(height: 1000) } }
    #expect(tall.mismatch(with: short)?.contains("402 × 874") == true)
  }

  @Test func pngKeepsEveryPixel() throws {
    let picture = try picture(SnapshotCase()) { _ in LetterSample() }
    #expect(Picture(png: try picture.png()) == picture)
    #expect(Picture(png: Data("not a picture".utf8)) == nil)
  }

  // MARK: References

  @Test func wrongRuntimeStopsWithAMessage() throws {
    var references = try temporaryReferences()
    references.system = "iPhone 99 · iOS 99.0"
    let error = #expect(throws: SnapshotError.self) {
      try snapshot("test.state", .single(rtl: false, contrast: false), in: references) { _ in
        Color(.bg)
      }
    }
    let message = try #require(error).description
    #expect(message.contains("iPhone 99 · iOS 99.0"))
    #expect(message.contains(SnapshotReferences.repository.system))
  }

  @Test func theRepositoryWasRecordedOnThisSystem() throws {
    try SnapshotReferences.repository.checkSystem()
  }

  /// Makes a recording run fail even when it has nothing to record.
  @Test func thisRunOnlyCompares() {
    #expect(!SnapshotReferences.repository.isRecording)
  }

  @Test func aMissingReferenceFailsAndIsNotRecorded() throws {
    let references = try temporaryReferences()
    let failures = try failures {
      try snapshot("test.state", .single(rtl: false, contrast: false), in: references) { _ in
        Color(.bg)
      }
    }
    #expect(failures.count == 1)
    #expect(failures.first?.contains("test.state/so-light-default.png") == true)
    #expect(failures.first?.contains(SnapshotReferences.recordCommand) == true)
    let files = try FileManager.default.subpathsOfDirectory(atPath: references.folder.path)
    #expect(files == ["ENVIRONMENT"])
  }

  @Test func recordingWritesThePicturesAndAlwaysFails() throws {
    var references = try temporaryReferences()
    references.isRecording = true
    func record(_ token: ColorToken) throws -> [String] {
      try failures {
        try snapshot("test.state", .somali, in: references) { _ in Color(token) }
      }
    }
    #expect(try record(.bg).map { $0.contains("3 new, 0 changed") } == [true])
    #expect(try record(.bg).map { $0.contains("0 new, 0 changed") } == [true])
    #expect(try record(.primary).map { $0.contains("0 new, 3 changed") } == [true])

    references.isRecording = false
    try snapshot("test.state", .somali, in: references) { _ in Color(.primary) }
  }

  /// The content ignores the language, and the saved pictures were made the same way.
  @Test func aMatrixInOneLanguageFails() throws {
    var references = try temporaryReferences()
    for snapshotCase in Tier.matrix.cases {
      let saved = try picture(snapshotCase) { _ in Color(.bg) }
      _ = try references.record(saved, at: "test.state/\(snapshotCase.fileName)")
    }
    let compared = try failures {
      try snapshot("test.state", .matrix, in: references) { _ in Color(.bg) }
    }
    #expect(compared.count == 6)
    let first = try #require(compared.first)
    #expect(first.contains("nb-light-default.png is the same as so-light-default.png"))

    references.folder = try temporaryReferences().folder
    references.isRecording = true
    let recorded = try failures {
      try snapshot("test.state", .matrix, in: references) { _ in Color(.bg) }
    }
    #expect(recorded.contains { $0.contains("en-light-ax5.png is the same as so-light-ax5.png") })
    let files = try FileManager.default.subpathsOfDirectory(atPath: references.folder.path)
    #expect(files == ["ENVIRONMENT"])
  }

  @Test func aMatrixInThreeLanguagesPasses() throws {
    var references = try temporaryReferences()
    func check() throws {
      try snapshot("test.state", .matrix, in: references) { localization in
        Text(verbatim: localization.text(.langContinue)).typeStyle(.body)
      }
    }
    references.isRecording = true
    #expect(try failures(check).map { $0.contains("9 new, 0 changed") } == [true])
    references.isRecording = false
    try check()
  }

  @Test func aDifferenceFails() throws {
    var references = try temporaryReferences()
    references.isRecording = true
    _ = try failures {
      try snapshot("test.state", .somali, in: references) { _ in Color(.bg) }
    }
    references.isRecording = false
    let failures = try failures {
      try snapshot("test.state", .somali, in: references) { _ in
        Color(.primary).frame(height: 40)
      }
    }
    // One for each of the three pictures: the first does not hide the others.
    #expect(failures.count == 3)
    #expect(failures.last?.contains("test.state/so-light-ax5.png") == true)
    #expect(failures.last?.contains("pixels differ") == true)
  }

  // MARK: Drawing again

  /// A page with a square on it, as far off as the glass of a bar button can be, or further.
  private struct Page: View {
    var side: CGFloat = 0
    var opacity = 0.03

    var body: some View {
      Color(.bg).overlay { Color.black.opacity(opacity).frame(width: side, height: side) }
    }
  }

  /// What the helper records, and how often it draws, when drawing number n shows `pages[n - 1]`
  /// and every later one the last page. The saved picture is the plain page.
  private func compare(_ pages: [Page]) throws -> (
    failures: [String], warnings: [String], drawings: Int
  ) {
    let references = try temporaryReferences()
    _ = try references.record(
      picture(SnapshotCase()) { _ in Page() }, at: "test.state/so-light-default.png")
    var drawings = 0
    func next() -> Page {
      drawings += 1
      return pages[min(drawings, pages.count) - 1]
    }
    let recorded = try issues {
      try snapshot("test.state", .single(rtl: false, contrast: false), in: references) { _ in
        next()
      }
    }
    return (
      recorded.filter { $0.severity == .error }.map(\.message),
      recorded.filter { $0.severity == .warning }.map(\.message), drawings
    )
  }

  /// The glass of a bar button is not always drawn the same way.
  @Test func aGlassSizedDifferenceIsDrawnAgainAndLeavesATrace() throws {
    let once = try compare([Page(side: 10), Page()])
    #expect(once.failures == [])
    #expect(once.drawings == 2)
    #expect(once.warnings.count == 1)
    let trace = try #require(once.warnings.first)
    #expect(trace.contains("test.state/so-light-default.png"))
    #expect(trace.contains("100 pixels"))

    let twice = try compare([Page(side: 14), Page(side: 10), Page()])
    #expect(twice.failures == [])
    #expect(twice.drawings == 3)
    #expect(twice.warnings.count == 2)
  }

  @Test func aGlassSizedDifferenceThatStaysFails() throws {
    let result = try compare([Page(side: 10)])
    #expect(result.failures.count == 1)
    #expect(result.failures.first?.contains("100 pixels differ") == true)
    #expect(result.drawings == 3)
    #expect(result.warnings.count == 2)
  }

  /// More pixels than the glass has, or further off. The second drawing would have been right.
  @Test(arguments: [(15, 0.03), (10, 0.1), (400, 1)])
  func aLargerDifferenceIsNotDrawnAgain(side: CGFloat, opacity: Double) throws {
    let result = try compare([Page(side: side, opacity: opacity), Page()])
    #expect(result.failures.count == 1)
    #expect(result.drawings == 1)
    #expect(result.warnings == [])
  }

  @Test func anotherSizeIsNotDrawnAgain() throws {
    let references = try temporaryReferences()
    _ = try references.record(
      picture(SnapshotCase()) { _ in Page() }, at: "test.state/so-light-default.png")
    var drawings = 0
    func next() -> some View {
      drawings += 1
      return ScrollView { Color(.bg).frame(height: drawings == 1 ? 1000 : 10) }
    }
    let recorded = try issues {
      try snapshot("test.state", .single(rtl: false, contrast: false), in: references) { _ in
        next()
      }
    }
    #expect(recorded.map(\.severity) == [.error])
    #expect(drawings == 1)
  }

  /// A picture is only saved when the view is drawn the same twice in a row.
  @Test func recordingAViewThatVariesFails() throws {
    var references = try temporaryReferences()
    references.isRecording = true
    var drawings = 0
    func next() -> Page {
      drawings += 1
      return Page(side: drawings == 2 ? 10 : 0)
    }
    func record() throws -> [String] {
      try failures {
        try snapshot("test.state", .single(rtl: false, contrast: false), in: references) { _ in
          next()
        }
      }
    }
    let varied = try record()
    #expect(varied.contains { $0.contains("test.state/so-light-default.png was not saved") })
    #expect(varied.contains { $0.contains("100 pixels") })
    var files = try FileManager.default.subpathsOfDirectory(atPath: references.folder.path)
    #expect(files == ["ENVIRONMENT"])

    #expect(try record().map { $0.contains("1 new, 0 changed") } == [true])
    files = try FileManager.default.subpathsOfDirectory(atPath: references.folder.path)
    #expect(files.contains("test.state/so-light-default.png"))
  }

  @Test func tiers() {
    #expect(Set(Tier.matrix.cases.map(\.fileName)).count == 9)
    #expect(
      Tier.somali.cases.map(\.fileName) == [
        "so-light-default.png", "so-dark-default.png", "so-light-ax5.png",
      ])
    let mirrored = Tier.single(rtl: true, contrast: false).cases
    #expect(mirrored == [SnapshotCase(isRightToLeft: true)])
    #expect(mirrored.map(\.fileName) == ["so-light-default.png"])
    #expect(Tier.single(rtl: false, contrast: true).cases == [SnapshotCase(isHighContrast: true)])
  }

  // MARK: Helpers

  /// The messages of the failures that `body` is meant to record.
  private func failures(_ body: () throws -> Void) throws -> [String] {
    try issues(body).filter { $0.severity == .error }.map(\.message)
  }

  /// The failures and warnings that `body` is meant to record.
  private func issues(_ body: () throws -> Void) throws -> [(
    severity: Issue.Severity, message: String
  )] {
    let recorded = OSAllocatedUnfairLock<[(severity: Issue.Severity, message: String)]>(
      initialState: [])
    try withKnownIssue {
      try body()
    } matching: { issue in
      let message = issue.comments.map(\.rawValue).joined()
      recorded.withLock { $0.append((issue.severity, message)) }
      return true
    }
    return recorded.withLock { $0 }
  }

  private func temporaryReferences() throws -> SnapshotReferences {
    var references = SnapshotReferences.repository
    references.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    references.isRecording = false
    try FileManager.default.createDirectory(
      at: references.folder, withIntermediateDirectories: true)
    try Data("\(references.system)\n".utf8)
      .write(to: references.folder.appending(path: "ENVIRONMENT"))
    return references
  }

  private func hex(_ token: ColorToken, isDark: Bool = false) -> String {
    let traits = UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)
    let color = UIColor(named: token.rawValue, in: .main, compatibleWith: traits)!
      .resolvedColor(with: traits)
    return UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { context in
      color.setFill()
      context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
    }.cgImage.map(Picture.init)!.hex(0, 0)
  }
}

extension Picture {
  func hex(_ x: Int, _ y: Int) -> String {
    let start = (y * width + x) * 4
    return pixels[start..<start + 3].map { String(format: "%02X", $0) }.joined()
  }

  /// The rows that have `color` at `x`. The screen's three pixels for each point are scaled
  /// down to one, which blends the first and last row of a shape with what is next to it.
  func rows(of color: String, x: Int = 201) -> [Int] {
    let wanted = Int(color, radix: 16)!
    return (0..<height).filter { y in
      (0..<3).allSatisfy { channel in
        let value = Int(pixels[(y * width + x) * 4 + channel])
        return abs(value - (wanted >> (16 - 8 * channel)) & 0xFF) <= 32
      }
    }
  }
}

/// A few lines of the running example, as a screen would show them.
private struct LetterSample: View {
  var body: some View {
    ScrollView {
      Text(verbatim: RunningExample.letter).typeStyle(.body)
      Text(verbatim: RunningExample.explanation.summarySo).typeStyle(.paragraph)
    }
  }
}

private struct PulsingBar: View {
  @State private var isWide = false

  var body: some View {
    Color(.primary)
      .frame(width: isWide ? 300 : 10, height: 6)
      .onAppear {
        withAnimation(.linear(duration: 1).repeatForever()) { isWide = true }
      }
  }
}

/// A bar that Core Animation moves from the left edge to the right one, over and over.
private struct SlidingBar: UIViewRepresentable {
  final class Bar: UIView {
    private let bar = CALayer()

    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard window != nil else { return }
      bar.frame = CGRect(x: 0, y: 0, width: 20, height: 40)
      bar.backgroundColor = UIColor(named: ColorToken.primary.rawValue)?.cgColor
      layer.addSublayer(bar)
      let slide = CABasicAnimation(keyPath: "position.x")
      slide.fromValue = 10
      slide.toValue = 390
      slide.duration = 0.2
      slide.repeatCount = .infinity
      bar.add(slide, forKey: nil)
    }
  }

  func makeUIView(context: Context) -> Bar { Bar() }
  func updateUIView(_ view: Bar, context: Context) {}
}

/// A text field with a blinking cursor.
private struct FocusedField: UIViewRepresentable {
  final class Field: UITextField {
    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window != nil { becomeFirstResponder() }
    }
  }

  func makeUIView(context: Context) -> Field { Field() }
  func updateUIView(_ view: Field, context: Context) {}
}

private struct LocaleProbe: View {
  @Environment(\.locale) private var locale
  let report: (Locale) -> Void

  var body: some View {
    report(locale)
    return Color.clear
  }
}

/// Reports the window it is put in.
private struct WindowProbe: UIViewRepresentable {
  final class Probe: UIView {
    var report: (UIWindow) -> Void = { _ in }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      if let window { report(window) }
    }
  }

  let report: (UIWindow) -> Void

  func makeUIView(context: Context) -> Probe {
    let probe = Probe()
    probe.report = report
    return probe
  }
  func updateUIView(_ view: Probe, context: Context) {}
}
