import Capture
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// The components around what a letter says: who wrote the explanation, its language, sending,
/// errors, the pages, and the question at the end.
@MainActor
struct FlowComponentTests {
  private func text(_ key: L10nKey, _ language: AppLanguage = .so) -> String {
    LocalizationController(language: language).text(key)
  }

  /// "nb" for "nb-Latn-NO", in the order they are heard.
  private func short(_ languages: [String]) -> [String] {
    languages.map { String($0.prefix(2)) }
  }

  /// The component in the content width of a screen.
  @available(iOS 18, *)
  private func drawn(
    screen: CGFloat, size: DynamicTypeSize, language: AppLanguage = .so, scale: CGFloat = 3,
    @ViewBuilder _ content: () -> some View
  ) -> TextLines {
    TextLines(width: screen - 40, scale: scale) {
      content().dynamicTypeSize(size).localized(by: LocalizationController(language: language))
    }
  }

  @available(iOS 18, *)
  private func lines(
    of text: String, screen: CGFloat, size: DynamicTypeSize, language: AppLanguage = .so,
    @ViewBuilder _ content: () -> some View
  ) throws -> [String] {
    try drawnLines(of: text, width: screen - 40) {
      content().dynamicTypeSize(size).localized(by: LocalizationController(language: language))
    }
  }

  /// How wide it is on one line.
  @available(iOS 18, *)
  private func width(_ size: DynamicTypeSize, @ViewBuilder _ content: () -> some View) -> CGFloat {
    TextLines(width: 2000) { content().dynamicTypeSize(size).fixedSize() }.size.width
  }

  // MARK: AI disclosure

  @Test(arguments: [
    (
      AppLanguage.so,
      "Waxaa sameeyay AI. Way khaldami kartaa. Barbar dhig qoraalka warqadda ee hoose.",
      "Wuxuu furayaa sharraxaad ku saabsan sida natiijada loo sameeyay"
    ),
    (
      .en, "Made by AI. It can be wrong. Compare it with the letter text below.",
      "Opens an explanation of how the result was made"
    ),
  ])
  func disclosureIsOneButton(language: AppLanguage, sentence: String, hint: String) async throws {
    var taps = 0
    let line = try await HostedView(language: language) {
      DisclosureLine { taps += 1 }
    }.onlyElement()
    #expect(line.label == sentence)
    #expect(line.hint == hint)
    #expect(short(line.spokenLanguages) == [language.rawValue])
    #expect(line.traits.contains(.button))
    #expect(line.identifier == "result.disclosure")
    #expect(line.frame.width == HostedView.size.width)
    #expect(line.frame.height >= 56)
    line.activate()
    #expect(taps == 1)
  }

  /// Guardrail 7: all of it, on every screen and at every text size.
  @available(iOS 18, *)
  @Test(arguments: AppLanguage.allCases)
  func theDisclosureIsNeverShortened(language: AppLanguage) throws {
    let sentence = Letter(text: text(.resultDisclosure, language), pieces: [])
    for screen in Letter.screens {
      for size in DynamicTypeSize.allCases {
        let shown = try lines(of: sentence.text, screen: screen, size: size, language: language) {
          DisclosureLine {}
        }
        #expect(
          shown.joined().filter { !" ‐".contains($0) } == sentence.text.filter { $0 != " " },
          "\(screen) at \(size): \(shown)")
        guard size >= .accessibility3 else { continue }
        // 5.4: the words have the whole width, 12 pt from both edges.
        let faults = try sentence.faults(in: shown, width: screen - 40 - 24) {
          $0.typeStyle(.paragraph).dynamicTypeSize(size)
        }
        #expect(faults == [], "\(screen) at \(size): \(shown)")
      }
    }
  }

  @available(iOS 18, *)
  @Test func symbolsLeaveTheDisclosuresLineFromAX3() throws {
    for size in DynamicTypeSize.allCases {
      let box = try #require(drawn(screen: 402, size: size) { DisclosureLine {} }.boxes.first)
      #expect((box.minX == 12) == (size >= .accessibility3), "\(size): \(box)")
      #expect((box.minY > 40) == (size >= .accessibility3), "\(size): \(box)")
    }
  }

  // MARK: Language of the explanation

  private struct Switcher: View {
    @State var selection = AppLanguage.so
    var onChange: (AppLanguage) -> Void = { _ in }

    var body: some View {
      LanguageSwitcher(selection: $selection)
        .onChange(of: selection) { onChange($1) }
        .padding(.horizontal, 20)
    }
  }

  private static let endonyms: [AppLanguage: String] = [
    .so: "Soomaali", .nb: "Norsk", .en: "English",
  ]

  /// 6.12 and P5-4: a row from AX1, and wherever the longest name with its mark would need a
  /// second line. The form does not depend on what is selected.
  @available(iOS 18, *)
  @Test func switcherFormAtAX1() throws {
    for screen in Letter.screens {
      for size in DynamicTypeSize.allCases {
        let forms = try AppLanguage.allCases.map { selection in
          // The row shows the selected name only.
          let other = Self.endonyms[selection == .en ? .nb : .en]!
          return try !lines(of: other, screen: screen, size: size) {
            LanguageSwitcher(selection: .constant(selection))
          }.isEmpty
        }
        let hasSegments = forms[0]
        #expect(Set(forms).count == 1, "\(screen) at \(size)")
        if size.isAccessibilitySize {
          #expect(!hasSegments, "\(screen) at \(size)")
          continue
        }
        let needed =
          width(size) {
            SymbolLabel(text: "Soomaali", symbol: .checkmark, style: .headline, gap: Space.s1)
          } + 8
        let third = (screen - 40) / 3
        // Within two points it can go both ways.
        if needed + 2 < third { #expect(hasSegments, "\(screen) at \(size): \(needed)") }
        if needed > third { #expect(!hasSegments, "\(screen) at \(size): \(needed)") }
        guard hasSegments else { continue }
        for name in Self.endonyms.values {
          let shown = try lines(of: name, screen: screen, size: size) {
            LanguageSwitcher(selection: .constant(.so))
          }
          #expect(shown == [name], "\(screen) at \(size)")
        }
      }
    }
  }

  @Test func switcherHasSegmentsAtTheUsualSize() async throws {
    var changes: [AppLanguage] = []
    let switcher = try await HostedView(language: .en) { Switcher { changes.append($0) } }
    let label = "Language of the explanation"
    #expect(switcher.elements.map(\.label) == [label, "Soomaali", "Norsk", "English"])
    // Each name is in its own language, whatever the app's is.
    #expect(
      switcher.elements.map { short($0.spokenLanguages) } == [["en"], ["so"], ["nb"], ["en"]])
    #expect(
      switcher.elements.map(\.identifier)
        == ["result.lang.header", "result.lang.so", "result.lang.nb", "result.lang.en"])
    #expect(switcher.elements.map { $0.traits.contains(.button) } == [false, true, true, true])
    #expect(switcher.elements.map { $0.traits.contains(.selected) } == [false, true, false, false])
    let segments = switcher.elements.dropFirst()
    for segment in segments {
      #expect(segment.groups.first == label)
      #expect(segment.value == "" && segment.hint == "")
      #expect(segment.frame.height >= 48)
      #expect(abs(segment.frame.width - 362 / 3) < 0.5)
    }

    try switcher.element("Norsk").activate()
    try await HostedView.wait(for: "the selection to move") {
      switcher.elements.map { $0.traits.contains(.selected) } == [false, false, true, false]
    }
    #expect(changes == [.nb])
    // The one that is selected changes nothing.
    try switcher.element("Norsk").activate()
    #expect(changes == [.nb])
  }

  @Test func switcherRunsFromTheLeadingEdge() async throws {
    for direction in [LayoutDirection.leftToRight, .rightToLeft] {
      let switcher = try await HostedView {
        Switcher().environment(\.layoutDirection, direction)
      }
      let places = try ["Soomaali", "Norsk", "English"].map {
        try switcher.element($0).frame.minX
      }
      #expect(places == (direction == .leftToRight ? places.sorted() : places.sorted(by: >)))
      #expect(Set(places).count == 3)
    }
  }

  /// The row, and the sheet with the three languages that it opens.
  @Test func switcherIsARowAtAX1() async throws {
    var changes: [AppLanguage] = []
    let label = "Language of the explanation"
    let switcher = try await HostedView(language: .en, textSize: .accessibilityMedium) {
      Switcher { changes.append($0) }
    }
    let row = try switcher.onlyElement()
    #expect(row.label == label)
    #expect(row.value == "Soomaali")
    #expect(short(row.spokenLanguages) == ["en"])
    #expect(short(row.valueLanguages) == ["so"])
    #expect(row.identifier == "result.lang.header")
    #expect(row.traits.contains(.button))
    #expect(row.frame.height >= 56)

    func open() async throws -> [HostedView.Element] {
      try switcher.onlyElement().activate()
      try await HostedView.wait(for: "the sheet") {
        switcher.elements.contains { $0.label == "Close" }
      }
      // The row is still there, under the sheet, and the system's grabber comes last.
      return Array(switcher.elements.dropFirst().prefix(5))
    }
    let sheet = try await open()
    #expect(sheet.map(\.label) == [label, "Close", "Soomaali", "Norsk", "English"])
    #expect(sheet.map { $0.traits.contains(.header) } == [true, false, false, false, false])
    #expect(sheet.map { $0.traits.contains(.selected) } == [false, false, true, false, false])
    #expect(sheet.map { short($0.spokenLanguages) } == [["en"], ["en"], ["so"], ["nb"], ["en"]])
    #expect(
      sheet.map(\.identifier) == [
        "result.lang.header", "sheet.close", "result.lang.so", "result.lang.nb", "result.lang.en",
      ])
    #expect(sheet.dropFirst(2).allSatisfy { $0.groups.first == label })

    try switcher.element("Norsk").activate()
    try await HostedView.wait(for: "the sheet to close") { switcher.elements.count == 1 }
    #expect(changes == [.nb])
    #expect(try switcher.onlyElement().value == "Norsk")
    #expect(try short(switcher.onlyElement().valueLanguages) == ["nb"])

    _ = try await open()
    try switcher.element("Close").activate()
    try await HostedView.wait(for: "the sheet to close again") { switcher.elements.count == 1 }
    #expect(changes == [.nb])
  }

  /// An announcement is not on the screen and gets no language from it.
  @Test func theNewLanguageIsAnnounced() {
    let words = LanguageSwitcher.announcement(
      of: .nb, in: LocalizationController(language: .so))
    #expect(words.string == "Luqadda sharraxaadda, Norsk")
    #expect(words.spokenLanguages == ["so", "nb"])
  }

  // MARK: Equal columns

  /// P66: in the size it asks for, it places everything as it measured it.
  @available(iOS 18, *)
  @Test(arguments: [3, 2] as [CGFloat])
  func equalColumnsHoldTheirContent(scale: CGFloat) {
    for size in DynamicTypeSize.allCases {
      let columns = TextLines(width: 2000, scale: scale) {
        EqualColumns(spacing: 12) {
          ForEach(["Haa", "Qayb ahaan", "Maya"], id: \.self) {
            Text(verbatim: $0).typeStyle(.headline).frame(maxWidth: .infinity)
          }
        }
        .dynamicTypeSize(size).fixedSize()
      }
      let boxes = columns.boxes
      #expect(boxes.count == 3, "\(size): \(boxes)")
      #expect(columns.overprints == [])
      #expect(abs(columns.overhang) < 1, "\(size): \(columns.overhang)")
      guard boxes.count == 3 else { continue }
      let third = (columns.size.width - 24) / 3
      for (index, box) in boxes.enumerated() {
        let middle = third / 2 + CGFloat(index) * (third + 12)
        #expect(abs(box.midX - middle) < 1, "\(size): \(box)")
      }
    }
  }

  // MARK: Sending

  /// Nothing is said to be sent before it is, and "without your ID number" only when one was
  /// taken out.
  @Test(arguments: [
    (false, 0, "Sending the text…"), (false, 2, "Sending the text…"),
    (true, 0, "Sent. No ID number was found in this letter."),
    (true, 1, "Sent without your ID number."), (true, 3, "Sent without your ID number."),
  ])
  func statusLine(isBodySent: Bool, removedCount: Int, line: String) async throws {
    let progress = try await HostedView(language: .en) {
      SendProgress(isBodySent: isBodySent, removedCount: removedCount)
    }
    #expect(progress.elements.map(\.label) == ["Explaining the letter", line])
    let bar = try #require(progress.elements.first)
    #expect(bar.traits.contains(.updatesFrequently))
    // A share of the way would be a promise.
    #expect(bar.value == "")
    #expect(progress.elements.allSatisfy { !$0.traits.contains(.button) })
  }

  /// P111: the plane means "is sent". So it stands beside a sentence that says so, and not before.
  @available(iOS 18, *)
  @Test(arguments: [DynamicTypeSize.large, .accessibility5])
  func thePlaneStandsBesideWhatIsSent(size: DynamicTypeSize) throws {
    /// Everything black under the bar.
    func ink(isBodySent: Bool, removedCount: Int) throws -> CGRect {
      let drawing = try Drawing(width: 362) {
        SendProgress(isBodySent: isBodySent, removedCount: removedCount)
          .dynamicTypeSize(size).localized(by: LocalizationController(language: .so))
      }
      let line = CGRect(x: 0, y: 10, width: 24, height: drawing.size.height - 10)
      return try #require(drawing.box(.black, in: line))
    }
    // The same first letters without a symbol: "Q" is at the edge.
    let sending = try ink(isBodySent: false, removedCount: 1)
    #expect(sending.minX < 3)
    for removedCount in [0, 1] {
      let sent = try ink(isBodySent: true, removedCount: removedCount)
      #expect(sent != sending)
      let words = try Drawing(width: 362) {
        SymbolLabel(
          text: text(removedCount > 0 ? .processingReassureSome : .processingReassureNone),
          symbol: .paperplane, style: .paragraph
        )
        .foregroundStyle(Color(.textPrimary))
        .dynamicTypeSize(size)
      }
      let own = try #require(words.box(.black, in: CGRect(x: 0, y: 0, width: 24, height: 1000)))
      #expect(abs(own.height - sent.height) < 1 && abs(own.minX - sent.minX) < 1)
    }
  }

  /// What stands under it must not move when one sentence takes the place of another.
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func sendProgressKeepsItsHeight(size: DynamicTypeSize, language: AppLanguage) throws {
    for width in [335.0, 362, 400] {
      let heights = try [(false, 0), (false, 1), (true, 0), (true, 1)].map { isBodySent, removed in
        try Drawing(width: width, scale: 1) {
          SendProgress(isBodySent: isBodySent, removedCount: removed)
            .dynamicTypeSize(size).localized(by: LocalizationController(language: language))
        }.size.height
      }
      #expect(Set(heights).count == 1, "\(width): \(heights)")
    }
  }

  /// While the pages are read nothing is explained or sent yet, and nothing says so (6.18).
  @Test func readingHasASmallBarAndOneLine() async throws {
    let line = "Warqadda ayaa la akhrinayaa…"
    let reading = try await HostedView { ReadingProgress() }.onlyElement()
    #expect(reading.label == line)
    #expect(short(reading.spokenLanguages) == ["so"])
    #expect(reading.identifier == "ocr.reading")
    #expect(!reading.traits.contains(.button))
    let drawing = try Drawing(width: 362) {
      ReadingProgress().localized(by: LocalizationController(language: .so))
    }
    let segment = try #require(
      drawing.box(.black, in: CGRect(x: 0, y: 0, width: 362, height: 8)))
    #expect(segment.minY == 0 && abs(segment.height - 4) < 0.5)
    #expect(abs(segment.midX - 181) < 1)
  }

  /// 6.18: evenly, once across in 2.4 s, and in 4 s with Reduce Motion. A bar that stands still
  /// looks stuck.
  @Test(arguments: [(false, 2.4), (true, 4)])
  func theBarAlwaysMoves(isReduced: Bool, crossing: Double) async throws {
    let progress = try await HostedView {
      SendProgress(isBodySent: false, removedCount: 0)
        .environment(\._accessibilityReduceMotion, isReduced)
        .environment(\.colorScheme, .light)
    }
    let y = try #require(progress.elements.first).frame.midY
    let width = HostedView.size.width
    let clock = ContinuousClock()
    let start = clock.now
    // While all of the segment is in sight, on one way across.
    var way: [(time: Double, x: Double)] = []
    try await HostedView.wait(for: "the bar to move for half a second") {
      let before = clock.now
      guard let dark = progress.dark(y: y), dark.lowerBound > 0, dark.upperBound < Int(width) - 1
      else {
        way = []
        return false
      }
      let time = (before - start) / .seconds(2) + (clock.now - start) / .seconds(2)
      let x = Double(dark.lowerBound + dark.upperBound) / 2
      if let last = way.last, x < last.x { way = [] }
      way.append((time, x))
      return way.last!.time - way[0].time > 0.5 && way.last!.x > way[0].x
    }
    let speed = (way.last!.x - way[0].x) / (way.last!.time - way[0].time)
    let expected = Double(width) * 1.35 / crossing
    // A busy Mac was off by a quarter; the other of the two speeds is off by 0.4 or more.
    #expect(abs(speed / expected - 1) < 0.33, "\(speed) pt a second, not \(expected)")
  }

  /// A bar that is filled from its start looks like a share of the way (6.18). In a picture, where
  /// nothing is animated, the segment is in the middle.
  @Test func theBarAtRestIsNotAShareOfTheWay() throws {
    let progress = try Drawing(width: 362) {
      SendProgress(isBodySent: false, removedCount: 0)
        .localized(by: LocalizationController(language: .so))
        .transaction { $0.animation = nil }
    }
    let bar = CGRect(x: 0, y: 0, width: 362, height: 6)
    let segment = try #require(progress.box(.black, in: bar))
    #expect(abs(segment.midX - 181) < 1)
    #expect(segment.width > 60 && segment.width < 181)
    #expect(abs(segment.height - 6) < 0.5)
  }

  /// From the middle, out at the end, in again at the start and back to the middle.
  @Test(arguments: [LayoutDirection.leftToRight, .rightToLeft])
  func theSegmentTravelsInReadingDirection(direction: LayoutDirection) throws {
    func segment(_ travelled: Double) throws -> CGRect? {
      try Drawing(width: 300) {
        ProgressSegment(travelled: travelled).fill(.black).frame(height: 6).clipped()
          .environment(\.layoutDirection, direction)
      }.box(.black)
    }
    let isMirrored = direction == .rightToLeft
    let start = try #require(try segment(0))
    #expect(abs(start.midX - 150) < 1)
    #expect(try segment(1) == start)
    let later = try #require(try segment(0.2))
    #expect((later.midX > 180) == !isMirrored && (later.midX < 120) == isMirrored)
    let leaving = try #require(try segment(0.45))
    #expect(isMirrored ? leaving.minX == 0 : leaving.maxX == 300)
    let entering = try #require(try segment(0.55))
    #expect(isMirrored ? entering.maxX == 300 : entering.minX == 0)
    #expect(try segment(0.5) == nil)
  }

  // MARK: Errors

  private func serverError(
    retry: @escaping () -> Void = {}, back: @escaping () -> Void = {},
    onSwipeAway: @escaping () -> Void = {}
  ) -> ErrorCard<some View, some View> {
    ErrorCard(
      title: text(.processingErrorServerTitle), titleKey: .processingErrorServerTitle,
      symbol: .exclamationmarkTriangle, message: [text(.processingErrorServerBody)]
    ) {
      Text(verbatim: text(.processingErrorRetryNote)).typeStyle(.paragraph)
    } buttons: {
      PrimaryButton(text(.processingErrorRetry), symbol: .paperplane, action: retry)
      SecondaryButton(text(.processingErrorBack), symbol: .chevronBackward, action: back)
    } onSwipeAway: {
      onSwipeAway()
    }
  }

  private static let tips: [(Symbol, L10nKey)] = [
    (.sunMax, .unreadTip1), (.handRaised, .unreadTip2), (.rectangleDashed, .unreadTip3),
    (.person2, .unreadTip4),
  ]

  private func unreadable(
    tips: Int = 4, onAppear: @escaping () -> Void = {}, close: @escaping () -> Void = {},
    onSwipeAway: @escaping () -> Void = {}
  ) -> ErrorCard<some View, some View> {
    ErrorCard(
      title: text(.unreadHeading), titleKey: .unreadHeading, symbol: .docTextMagnifyingglass,
      message: []
    ) {
      VStack(spacing: 0) {
        ForEach(0..<tips, id: \.self) {
          IconRow(symbol: Self.tips[$0].0, text: text(Self.tips[$0].1))
        }
      }
      .onAppear(perform: onAppear)
    } buttons: {
      PrimaryButton(text(.unreadRetry), symbol: .docViewfinder) {}
      SecondaryButton(text(.unreadCant), symbol: .buildingColumns) {}
      QuietLink(text(.unreadClose), action: close)
    } onSwipeAway: {
      onSwipeAway()
    }
  }

  private func unreadableLabels(tips: Int = 4) -> [String] {
    ([.unreadHeading] + Self.tips.prefix(tips).map(\.1) + [.unreadRetry, .unreadCant, .unreadClose])
      .map { text($0) }
  }

  /// The system adds a grabber to a sheet.
  private func withoutGrabber(_ elements: [HostedView.Element]) -> [HostedView.Element] {
    elements.filter { $0.label != "Sheet Grabber" }
  }

  /// In a page: a card with 20 pt around its content below AX1. From AX1 there is only the sheet.
  @available(iOS 18, *)
  @Test func errorCardFormAtAX1() throws {
    for screen in Letter.screens {
      for size in DynamicTypeSize.allCases {
        let card = drawn(screen: screen, size: size) { serverError() }
        guard !size.isAccessibilitySize else {
          #expect(card.boxes.isEmpty, "\(screen) at \(size)")
          continue
        }
        #expect(card.boxes.map(\.minX).min() == 20, "\(screen) at \(size)")
        // The sentence and the note under it stand where the card's text starts.
        #expect(card.boxes.count { $0.minX == 20 } >= 2, "\(screen) at \(size)")
        #expect(card.boxes.allSatisfy { $0.maxX <= screen - 60 }, "\(screen) at \(size)")
        #expect(card.overprints == [], "\(screen) at \(size)")
      }
    }
  }

  /// The heading, what happened, the note, and then the ways out (6.19).
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func errorCardIsReadBeforeItsButtons(textSize: UIContentSizeCategory) async throws {
    var taps: [String] = []
    let card = try await HostedView(textSize: textSize) {
      serverError(
        retry: { taps.append("retry") }, back: { taps.append("back") },
        onSwipeAway: { taps.append("swipe") })
    }
    #expect((card.sheet != nil) == (textSize == .accessibilityMedium))
    let elements = withoutGrabber(card.elements)
    #expect(
      elements.map(\.label) == [
        "Adeegga lama gaari karin.", "Waxba lama kaydin.",
        "\"Isku day mar kale\" wuxuu mar kale dirayaa isla qoraalkii.", "Isku day mar kale",
        "Ku noqo warqadda",
      ])
    #expect(elements.map { $0.traits.contains(.header) } == [true, false, false, false, false])
    #expect(elements.first?.identifier == "processing.error.server_title")
    for element in elements where element.traits.contains(.button) { element.activate() }
    #expect(taps == ["retry", "back"])
  }

  @Test func unreadableCardHasTipsAndThreeWaysOut() async throws {
    let card = try await HostedView { unreadable() }
    #expect(card.elements.map(\.label) == unreadableLabels())
    #expect(card.elements.map { $0.traits.contains(.button) }.suffix(3) == [true, true, true])
  }

  /// In a page that scrolls the card is as high as it needs, also where that is more than a screen.
  @Test func errorCardInAPageIsNotMeasured() async throws {
    let page = try await HostedView(
      textSize: .extraExtraExtraLarge,
      on: .init(size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
    ) {
      ScrollView { unreadable().padding(.horizontal, 20) }
    }
    #expect(page.sheet == nil)
    #expect(page.elements.map(\.label) == unreadableLabels())
  }

  private nonisolated static let smallAndUsualScreens: [HostedView.Screen] = [
    .init(size: CGSize(width: 375, height: 667), top: 20, bottom: 0),
    .init(size: CGSize(width: 375, height: 812), top: 50, bottom: 34),
    .init(size: CGSize(width: 393, height: 852), top: 59, bottom: 34), .iPhone17,
  ]

  /// P76: over a screen the card floats while all of it and the margin around it fit between the
  /// safe areas. Otherwise, and always from AX1, it is a sheet that scrolls to its last button. The
  /// text size changes while it is shown.
  @available(iOS 18, *)
  @Test(arguments: smallAndUsualScreens, [3, 4])
  func errorCardOverAScreenAlwaysFits(screen: HostedView.Screen, tips: Int) async throws {
    let room = screen.room.insetBy(dx: 20, dy: 20)
    var appearances = 0
    var swipes = 0
    let shown = Shown(false)
    let host = try await HostedView(textSize: .extraSmall, on: screen) {
      Unreadable(behind: Behind(), shown: shown) {
        unreadable(tips: tips, onAppear: { appearances += 1 }, onSwipeAway: { swipes += 1 })
      }
    }
    #expect(host.elements.map(\.label) == ["Behind"] && appearances == 0)
    shown.isOn = true
    var wasSheet: Bool?
    for size in DynamicTypeSize.allCases + DynamicTypeSize.allCases.reversed() {
      host.setTextSize(size)
      let height =
        size.isAccessibilitySize
        ? .infinity
        : drawn(screen: screen.size.width, size: size) { unreadable(tips: tips) }.size.height
      let place = "\(screen.size) at \(size): \(height)"
      let isSheet = height > room.height
      // 20 pt of paper around the content.
      let paper = room.insetBy(dx: 19.5, dy: 19.5)
      try await HostedView.wait(for: "\(isSheet ? "the sheet" : "the card"), \(place)") {
        let elements = withoutGrabber(host.elements)
        return (host.sheet != nil) == isSheet
          && elements.map(\.label) == unreadableLabels(tips: tips)
          && (isSheet || elements.allSatisfy { paper.contains($0.frame) })
      }
      // What is only measured does not appear, or it would take VoiceOver's focus.
      if wasSheet != isSheet {
        try await HostedView.wait(for: "it to appear, \(place)") { appearances > 0 }
        #expect(appearances == 1, "\(place)")
      } else {
        #expect(appearances == 0, "\(place)")
      }
      (wasSheet, appearances) = (isSheet, 0)

      if isSheet {
        try host.scrollSheet(toEnd: false)
        #expect(try #require(host.elements.first).frame.minY >= screen.top, "\(place)")
        try host.scrollSheet(toEnd: true)
        let last = try #require(withoutGrabber(host.elements).last).frame
        #expect(screen.room.contains(last), "\(place): \(last)")
      }
    }
    #expect(swipes == 0)
  }

  /// A view of UIKit's, as the scanner is.
  private struct Behind: UIViewRepresentable {
    let button = UIButton(type: .system)
    func makeUIView(context: Context) -> UIButton {
      button.setTitle("Behind", for: .normal)
      return button
    }
    func updateUIView(_ view: UIButton, context: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIButton, context: Context) -> CGSize? {
      proposal.replacingUnspecifiedDimensions()
    }
  }

  @MainActor @Observable fileprivate final class Shown {
    var isOn: Bool
    init(_ isOn: Bool) { self.isOn = isOn }
  }

  /// A screen with the card over it.
  private struct Unreadable<Content: View, Buttons: View>: View {
    let behind: Behind
    let shown: Shown
    let card: () -> ErrorCard<Content, Buttons>

    var body: some View { behind.errorCard(isShown: shown.isOn, card: card) }
  }

  /// The same, until a way out is taken.
  private func overAScreen(
    _ behind: Behind = Behind(), isShown: Bool = true, close: @escaping () -> Void = {},
    onSwipeAway: @escaping () -> Void = {}
  ) -> some View {
    let shown = Shown(isShown)
    func leave() { shown.isOn = false }
    return Unreadable(behind: behind, shown: shown) {
      ErrorCard(
        title: text(.unreadHeading), titleKey: .unreadHeading, symbol: .docTextMagnifyingglass,
        message: []
      ) {
      } buttons: {
        PrimaryButton(text(.unreadRetry), symbol: .docViewfinder) {}
        QuietLink(text(.unreadClose)) {
          close()
          leave()
        }
      } onSwipeAway: {
        onSwipeAway()
        leave()
      }
    }
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func nothingBehindTheErrorCardCanBeUsed(textSize: UIContentSizeCategory) async throws {
    let places = [(1, 1), (201, 100), (10, 437), (201, 437), (400, 870)] as [(CGFloat, CGFloat)]
    func reachesBehind(_ host: HostedView, _ button: UIButton) -> [Bool] {
      places.map { host.touched(x: $0, y: $1)?.isDescendant(of: button) == true }
    }
    // The check itself: without the card the button is there.
    let free = Behind()
    let alone = try await HostedView(textSize: textSize) { overAScreen(free, isShown: false) }
    #expect(alone.elements.map(\.label) == ["Behind"])
    #expect(reachesBehind(alone, free.button).contains(true))

    let covered = Behind()
    let host = try await HostedView(textSize: textSize) { overAScreen(covered) }
    #expect(
      withoutGrabber(host.elements).map(\.label)
        == [L10nKey.unreadHeading, .unreadRetry, .unreadClose].map { text($0) })
    #expect(!reachesBehind(host, covered.button).contains(true))
    // It is all back when the card has gone.
    try host.element(text(.unreadClose)).activate()
    try await HostedView.wait(for: "the card to go") {
      host.sheet == nil && host.elements.map(\.label) == ["Behind"]
    }
    #expect(reachesBehind(host, covered.button).contains(true))
  }

  /// The way back when the reader swipes the sheet away, and only then.
  @Test func swipingTheErrorSheetAwayIsReportedOnce() async throws {
    var ways: [String] = []
    func host() async throws -> HostedView {
      let host = try await HostedView(textSize: .accessibilityMedium) {
        overAScreen(close: { ways.append("close") }, onSwipeAway: { ways.append("swipe") })
      }
      #expect(host.sheet != nil)
      return host
    }
    func untilItIsGone(_ host: HostedView) async throws {
      try await HostedView.wait(for: "the sheet to go") {
        host.sheet == nil && host.elements.map(\.label) == ["Behind"]
      }
      // Time for a second report.
      try await Task.sleep(for: .milliseconds(200))
    }
    let swiped = try await host()
    // The two-finger scrub takes the same way out of a sheet as a swipe down.
    #expect(try swiped.element(text(.unreadHeading)).escape())
    try await untilItIsGone(swiped)
    #expect(ways == ["swipe"])

    ways = []
    let closed = try await host()
    try closed.element(text(.unreadRetry)).activate()
    try closed.element(text(.unreadClose)).activate()
    try await untilItIsGone(closed)
    #expect(ways == ["close"])

    // A smaller text size takes the sheet away too, and brings the card.
    ways = []
    let resized = try await host()
    resized.setTextSize(.large)
    try await HostedView.wait(for: "the card") { resized.sheet == nil }
    try await Task.sleep(for: .milliseconds(200))
    #expect(resized.elements.count == 3)
    #expect(ways == [])
  }

  private struct PickerButton: View {
    @State private var isPickerShown = false

    var body: some View {
      SecondaryButton("Ma qaadi karo", symbol: .buildingColumns) { isPickerShown = true }
        .sheet(isPresented: $isPickerShown) { Text(verbatim: "Yaa soo diray?") }
    }
  }

  /// "I can't take a better photo" opens a sheet of its own, from the card and from its sheet. Both
  /// are still there when that one closes.
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func aButtonOnTheErrorCardCanOpenASheet(textSize: UIContentSizeCategory) async throws {
    var swipes = 0
    let host = try await HostedView(textSize: textSize) {
      Unreadable(behind: Behind(), shown: Shown(true)) {
        ErrorCard(
          title: text(.unreadHeading), titleKey: .unreadHeading, symbol: .docTextMagnifyingglass,
          message: []
        ) {
        } buttons: {
          PickerButton()
        } onSwipeAway: {
          swipes += 1
        }
      }
    }
    try host.element("Ma qaadi karo").activate()
    try await HostedView.wait(for: "the picker") {
      host.elements.contains { $0.label == "Yaa soo diray?" }
    }
    #expect(try host.element("Yaa soo diray?").escape())
    try await HostedView.wait(for: "the picker to close") {
      withoutGrabber(host.elements).map(\.label) == [text(.unreadHeading), "Ma qaadi karo"]
    }
    #expect((host.sheet != nil) == (textSize == .accessibilityMedium))
    #expect(swipes == 0)
  }

  // MARK: Pages

  private func pages(_ count: Int) -> [CapturedPage] { (1...count).map(RunningExample.page) }

  /// 6.21: side by side only below AX1, where every label is as narrow as its thumbnail and all
  /// the cells have room. It never scrolls sideways.
  @available(iOS 18, *)
  @Test(arguments: AppLanguage.allCases)
  func stripFormAtEverySize(language: AppLanguage) {
    let all = pages(6)
    let l10n = LocalizationController(language: language)
    for size in DynamicTypeSize.allCases {
      let labels = (1...6).map { number in
        width(size) { Text(verbatim: l10n.text(.pageMarker, "\(number)")).typeStyle(.headline) }
      }
      for screen in Letter.screens {
        for count in [1, 2, 4, 5, 6] {
          let strip = drawn(screen: screen, size: size, language: language) {
            ThumbnailStrip(pages: Array(all.prefix(count))) { _ in }
          }
          let boxes = strip.boxes
          let place = "\(screen) at \(size), \(count) pages: \(boxes)"
          let widest = labels.prefix(count).max()!
          let cells = CGFloat(count * 72 + (count - 1) * 8)
          let isRow = !size.isAccessibilitySize && widest <= 72 && cells <= screen - 40
          #expect(boxes.count == count, "\(place)")
          for (index, box) in boxes.enumerated() {
            if isRow {
              // Centred under its own thumbnail.
              #expect(abs(box.midX - CGFloat(36 + index * 80)) < 1, "\(place)")
              #expect(abs(box.minY - 104) < 0.5, "\(place)")
            } else {
              #expect(abs(box.minX - 84) < 0.5, "\(place)")
              #expect(box.maxX <= screen - 40, "\(place)")
            }
          }
          #expect(strip.overprints == [], "\(place)")
        }
      }
    }
  }

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func pagesAreButtonsWithTheirNumber(textSize: UIContentSizeCategory) async throws {
    var taps: [Int] = []
    let strip = try await HostedView(language: .en, textSize: textSize) {
      ThumbnailStrip(pages: pages(3)) { taps.append($0) }.padding(.horizontal, 20)
    }
    #expect(
      strip.elements.map(\.label) == [
        "Page 1 of 3, tap for options", "Page 2 of 3, tap for options",
        "Page 3 of 3, tap for options",
      ])
    #expect(strip.elements.allSatisfy { $0.traits.contains(.button) })
    #expect(strip.elements.allSatisfy { !$0.traits.contains(.image) && $0.value == "" })
    #expect(strip.elements.allSatisfy { $0.identifier == "page.a11y.thumb" })
    let isList = textSize == .accessibilityMedium
    for (index, page) in strip.elements.enumerated() {
      #expect(page.frame.height >= 96)
      #expect(page.frame.width == (isList ? 362 : 72))
      #expect(page.frame.minX == (isList ? 20 : CGFloat(20 + index * 80)))
      page.activate()
    }
    #expect(taps == [1, 2, 3])
  }

  @Test func pagesRunFromTheLeadingEdge() async throws {
    let strip = try await HostedView(language: .en) {
      ThumbnailStrip(pages: pages(2)) { _ in }.padding(.horizontal, 20)
        .environment(\.layoutDirection, .rightToLeft)
    }
    #expect(strip.elements.map(\.frame.maxX) == [382, 302])
  }

  @MainActor @Observable fileprivate final class Scan {
    var pages: [CapturedPage] = []
  }

  private struct Strip: View {
    let scan: Scan
    var body: some View { ThumbnailStrip(pages: scan.pages) { _ in }.padding(.horizontal, 20) }
  }

  /// Pages are added and removed while the strip is shown, and it changes form on the way.
  @Test func stripFollowsItsPages() async throws {
    func state(_ host: HostedView) -> [String] { host.elements.map { "\($0.label) \($0.frame)" } }
    let scan = Scan()
    scan.pages = pages(1)
    let strip = try await HostedView { Strip(scan: scan) }
    for count in [3, 6, 2] {
      let fresh = Scan()
      fresh.pages = pages(count)
      let expected = state(try await HostedView { Strip(scan: fresh) })
      scan.pages = pages(count)
      try await HostedView.wait(for: "\(count) pages") { state(strip) == expected }
    }
  }

  // MARK: Did this help?

  @Test func promptReportsTheAnswer() async throws {
    var answers: [UnderstandingPrompt.Answer] = []
    let prompt = try await HostedView(language: .en) {
      UnderstandingPrompt { answers.append($0) }.padding(.horizontal, 20)
    }
    let question = "Did this help you understand the letter?"
    #expect(prompt.elements.map(\.label) == [question, "Yes", "Partly", "No", "Not now"])
    #expect(
      prompt.elements.map { $0.traits.contains(.header) } == [true, false, false, false, false])
    #expect(
      prompt.elements.map(\.identifier) == [
        "feedback.question", "feedback.yes", "feedback.partly", "feedback.no", "feedback.skip",
      ])
    // The question is said again on the way in to the three answers, and "Not now" is not one.
    #expect(
      prompt.elements.map { $0.groups.contains(question) } == [false, true, true, true, false])
    let buttons = prompt.elements.dropFirst()
    #expect(buttons.allSatisfy { $0.traits.contains(.button) })
    #expect(buttons.dropLast().allSatisfy { $0.frame.height >= 56 })
    #expect(try #require(buttons.last).frame.height >= 44)
    #expect(answers.isEmpty)
    for button in buttons { button.activate() }
    #expect(answers == [.yes, .partly, .no, .skip])
    // It says nothing after an answer (Q20 is open).
    #expect(prompt.elements.count == 5)
  }

  /// 6.24: in one row only below AX1, and only where every answer has room on one line.
  @available(iOS 18, *)
  @Test(arguments: AppLanguage.allCases)
  func promptFormAtEverySize(language: AppLanguage) throws {
    let answers = [L10nKey.feedbackYes, .feedbackPartly, .feedbackNo].map { text($0, language) }
    for size in DynamicTypeSize.allCases {
      let widest = answers.map { answer in
        width(size) { Text(verbatim: answer).typeStyle(.headline) }
      }.max()!
      for screen in Letter.screens {
        let place = "\(screen) at \(size)"
        let prompt = drawn(screen: screen, size: size, language: language) {
          UnderstandingPrompt { _ in }
        }
        let isRow = prompt.boxes.contains { box in
          prompt.boxes.contains { $0 != box && $0.minY == box.minY }
        }
        // 16 pt around the card's content, 12 between the buttons and 20 inside them.
        let room = (screen - 40 - 32 - 24) / 3 - 40
        if size.isAccessibilitySize || widest > room { #expect(!isRow, "\(place): \(widest)") }
        if !size.isAccessibilitySize && widest + 2 < room { #expect(isRow, "\(place): \(widest)") }
        #expect(prompt.overprints == [], "\(place)")
        guard isRow else { continue }
        for answer in answers {
          let shown = try lines(of: answer, screen: screen, size: size, language: language) {
            UnderstandingPrompt { _ in }
          }
          #expect(shown == [answer], "\(place)")
        }
      }
    }
  }

  // MARK: All of them

  /// A reader can change the text size while a component is shown. It is then what it would have
  /// been from the start, with nothing left of its other form.
  @Test(arguments: [DynamicTypeSize.xxxLarge, .accessibility1])
  func formsFollowTheTextSize(size: DynamicTypeSize) async throws {
    let components: [(String, AnyView)] = [
      ("switcher", AnyView(LanguageSwitcher(selection: .constant(.so)))),
      ("three pages", AnyView(ThumbnailStrip(pages: pages(3)) { _ in })),
      ("prompt", AnyView(UnderstandingPrompt { _ in })),
    ]
    func state(_ host: HostedView) -> [String] { host.elements.map { "\($0.label) \($0.frame)" } }
    for (name, component) in components {
      func host(_ size: DynamicTypeSize) async throws -> HostedView {
        try await HostedView(language: .nb, textSize: UIContentSizeCategory(size)) {
          component.padding(.horizontal, 20)
        }
      }
      let changing = try await host(.large)
      let usual = state(changing)
      let other = state(try await host(size))
      #expect(usual != other, "\(name)")
      changing.setTextSize(size)
      try await HostedView.wait(for: "\(name) at \(size)") { state(changing) == other }
      changing.setTextSize(.large)
      try await HostedView.wait(for: "\(name) as before") { state(changing) == usual }
    }
  }

  /// "…" can hide that an AI wrote it, or what was sent. Where a component gets too little height
  /// it takes what it needs.
  @available(iOS 18, *)
  @Test(arguments: [DynamicTypeSize.large, .accessibility5], [nil, 80] as [CGFloat?])
  func nothingIsCut(textSize: DynamicTypeSize, height: CGFloat?) throws {
    // From AX1 the card is in a sheet, which `ImageRenderer` does not draw.
    func card(_ card: ErrorCard<some View, some View>) -> AnyView {
      textSize.isAccessibilitySize ? AnyView(card.parts) : AnyView(card)
    }
    let components: [(String, AnyView)] = [
      ("disclosure", AnyView(DisclosureLine {})),
      ("switcher", AnyView(LanguageSwitcher(selection: .constant(.so)))),
      ("sending", AnyView(SendProgress(isBodySent: false, removedCount: 1))),
      ("sent", AnyView(SendProgress(isBodySent: true, removedCount: 0))),
      ("reading", AnyView(ReadingProgress())),
      ("server error", card(serverError())), ("unreadable", card(unreadable())),
      ("three pages", AnyView(ThumbnailStrip(pages: pages(3)) { _ in })),
      ("prompt", AnyView(UnderstandingPrompt { _ in })),
    ]
    for (name, component) in components {
      let cut = try cutTexts(height: height, textSize: textSize) { component }
      #expect(!cut.isEmpty && !cut.contains(true), "\(name): \(cut)")
    }
  }
}
