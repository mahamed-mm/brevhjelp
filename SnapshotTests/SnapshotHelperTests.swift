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

  @Test func tallContentIsNotBlankAtTheEnd() throws {
    let tall = try picture(SnapshotCase()) { _ in
      VStack(spacing: 0) {
        Color(.surface).frame(height: 8960)
        Color(.primary).frame(minHeight: 40)
      }
      .ignoresSafeArea()
    }
    #expect(tall.height >= 9000)
    #expect(tall.hex(200, tall.height - 1) == hex(.primary))
    #expect(tall.hex(200, tall.height / 2) == hex(.surface))
  }

  /// A long text at the largest size, with a bar after it that must be whole.
  @Test(arguments: Container.allCases)
  func ax5SomaliIsNotCutAtTheBottom(_ container: Container) throws {
    let picture = try picture(SnapshotCase(isAX5: true)) { _ in
      contained(in: container) {
        VStack(spacing: 0) {
          Text(verbatim: RunningExample.explanation.summarySo).typeStyle(.paragraph)
          Color(.primary).frame(height: 40)
        }
      }
    }
    #expect(picture.width == 402)
    #expect(picture.height > 1500)
    let bar = picture.rows(of: hex(.primary))
    #expect(bar.count >= 38)
    // It ends where the area of the home indicator begins.
    #expect(try abs(#require(bar.last) - (picture.height - 34 - 1)) <= 1)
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
      try picture(SnapshotCase()) { _ in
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

  @Test func uikitContainersFollowTheForcedDirection() throws {
    var directions: [UITraitEnvironmentLayoutDirection] = []
    for isRightToLeft in [false, true] {
      _ = try picture(SnapshotCase(isRightToLeft: isRightToLeft)) { _ in
        DirectionProbe { directions.append($0) }
      }
    }
    #expect(directions.first == .leftToRight && directions.last == .rightToLeft)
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

  @Test func theSameViewGivesTheSamePicture() throws {
    let first = try picture(SnapshotCase()) { _ in LetterSample() }
    let second = try picture(SnapshotCase()) { _ in LetterSample() }
    #expect(first.mismatch(with: second) == nil)
  }

  @Test func onePixelShiftFails() throws {
    let there = try picture(SnapshotCase()) { _ in LetterSample() }
    let moved = try picture(SnapshotCase()) { _ in LetterSample().offset(x: 1) }
    #expect(moved.mismatch(with: there) != nil)
  }

  /// 3 and 8 are the digits most alike. All the rest of a high picture is the same. The two
  /// heights are drawn in the two ways of `SnapshotWindow.draw()`.
  @Test(arguments: [2000, 6000], [false, true])
  func oneChangedDigitFails(height: Int, isDark: Bool) throws {
    func dated(_ date: String) throws -> Picture {
      try picture(SnapshotCase(isDark: isDark)) { _ in
        VStack(spacing: 0) {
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
    let tall = try picture(SnapshotCase()) { _ in Color(.bg).frame(height: 1000) }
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
      try snapshot("test.state", .single(), in: references) { _ in Color(.bg) }
    }
    let message = try #require(error).description
    #expect(message.contains("iPhone 99 · iOS 99.0"))
    #expect(message.contains("iPhone 17 · iOS 27.2"))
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
      try snapshot("test.state", .single(), in: references) { _ in Color(.bg) }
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

  @Test func tiers() {
    #expect(Set(Tier.matrix.cases.map(\.fileName)).count == 12)
    #expect(
      Tier.somali.cases.map(\.fileName) == [
        "so-light-default.png", "so-dark-default.png", "so-light-ax5.png",
      ])
    #expect(Tier.single().cases == [SnapshotCase()])
    #expect(Tier.single(rtl: true).cases == [SnapshotCase(isRightToLeft: true)])
    #expect(Tier.single(contrast: true).cases == [SnapshotCase(isHighContrast: true)])
    #expect(Tier.single(rtl: true).cases.map(\.fileName) == ["so-light-default.png"])
  }

  // MARK: Helpers

  /// The messages of the failures that `body` is meant to record.
  private func failures(_ body: () throws -> Void) throws -> [String] {
    let messages = OSAllocatedUnfairLock<[String]>(initialState: [])
    try withKnownIssue {
      try body()
    } matching: { issue in
      messages.withLock { $0.append(issue.comments.map(\.rawValue).joined()) }
      return true
    }
    return messages.withLock { $0 }
  }

  private func temporaryReferences() throws -> SnapshotReferences {
    var references = SnapshotReferences.repository
    references.folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    references.isRecording = false
    try FileManager.default.createDirectory(
      at: references.folder, withIntermediateDirectories: true)
    try Data("iPhone 17 · iOS 27.2\n".utf8)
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
  fileprivate func hex(_ x: Int, _ y: Int) -> String {
    let start = (y * width + x) * 4
    return pixels[start..<start + 3].map { String(format: "%02X", $0) }.joined()
  }

  /// The rows that have `color` at `x`. The screen's three pixels for each point are scaled
  /// down to one, which blends the first and last row of a shape with what is next to it.
  fileprivate func rows(of color: String, x: Int = 201) -> [Int] {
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
    VStack(alignment: .leading) {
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

/// Reports the layout direction UIKit sees.
private struct DirectionProbe: UIViewControllerRepresentable {
  final class Controller: UIViewController {
    var report: (UITraitEnvironmentLayoutDirection) -> Void = { _ in }

    override func viewDidLayoutSubviews() {
      super.viewDidLayoutSubviews()
      report(traitCollection.layoutDirection)
    }
  }

  let report: (UITraitEnvironmentLayoutDirection) -> Void

  func makeUIViewController(context: Context) -> Controller {
    let controller = Controller()
    controller.report = report
    return controller
  }
  func updateUIViewController(_ controller: Controller, context: Context) {}
}
