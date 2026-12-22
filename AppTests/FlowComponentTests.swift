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
      sheet.dropFirst(2).map(\.identifier)
        == ["result.lang.so", "result.lang.nb", "result.lang.en"])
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

  @Test(arguments: [false, true])
  func theBarMovesUnlessMotionIsReduced(isReduced: Bool) async throws {
    let progress = try await HostedView {
      SendProgress(isBodySent: false, removedCount: 0)
        .environment(\._accessibilityReduceMotion, isReduced)
    }
    let first = progress.picture
    if isReduced {
      for _ in 0..<10 {
        try await Task.sleep(for: .milliseconds(50))
        #expect(progress.picture == first)
      }
    } else {
      try await HostedView.wait(for: "the bar to move") { progress.picture != first }
    }
  }

  /// A bar that is filled from its start looks like a share of the way (6.18). Standing still, the
  /// segment is in the middle.
  @Test func theBarAtRestIsNotAShareOfTheWay() throws {
    let progress = try Drawing(width: 362) {
      SendProgress(isBodySent: false, removedCount: 0)
        .environment(\._accessibilityReduceMotion, true)
        .localized(by: LocalizationController(language: .so))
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

  private func serverError(retry: @escaping () -> Void = {}, back: @escaping () -> Void = {})
    -> some View
  {
    ErrorCard(
      title: text(.processingErrorServerTitle), titleKey: .processingErrorServerTitle,
      symbol: .exclamationmarkTriangle, message: [text(.processingErrorServerBody)]
    ) {
      Text(verbatim: text(.processingErrorRetryNote)).typeStyle(.paragraph)
    } buttons: {
      PrimaryButton(text(.processingErrorRetry), symbol: .paperplane, action: retry)
      SecondaryButton(text(.processingErrorBack), symbol: .chevronBackward, action: back)
    }
  }

  private var unreadable: some View {
    ErrorCard(
      title: text(.unreadHeading), titleKey: .unreadHeading, symbol: .docTextMagnifyingglass,
      message: []
    ) {
      IconRow(symbol: .sunMax, text: text(.unreadTip1))
      IconRow(symbol: .person2, text: text(.unreadTip4))
    } buttons: {
      PrimaryButton(text(.unreadRetry), symbol: .docViewfinder) {}
      SecondaryButton(text(.unreadCant), symbol: .buildingColumns) {}
      QuietLink(text(.unreadClose)) {}
    }
  }

  /// A card with 20 pt around its content below AX1. From AX1 the screen's sheet has the frame.
  @available(iOS 18, *)
  @Test func errorCardFormAtAX1() throws {
    for screen in Letter.screens {
      for size in DynamicTypeSize.allCases {
        let card = drawn(screen: screen, size: size) { serverError() }
        let padding: CGFloat = size.isAccessibilitySize ? 0 : 20
        #expect(card.boxes.map(\.minX).min() == padding, "\(screen) at \(size)")
        // The sentence and the note under it stand where the card's text starts.
        #expect(card.boxes.count { $0.minX == padding } >= 2, "\(screen) at \(size)")
        #expect(card.boxes.allSatisfy { $0.maxX <= screen - 40 - padding }, "\(screen) at \(size)")
        #expect(card.overprints == [], "\(screen) at \(size)")
      }
    }
  }

  /// The heading, what happened, the note, and then the ways out (6.19).
  @Test(arguments: [UIContentSizeCategory.large, .accessibilityMedium])
  func errorCardIsReadBeforeItsButtons(textSize: UIContentSizeCategory) async throws {
    var taps: [String] = []
    let card = try await HostedView(textSize: textSize) {
      serverError(retry: { taps.append("retry") }, back: { taps.append("back") })
    }
    #expect(
      card.elements.map(\.label) == [
        "Adeegga lama gaari karin.", "Waxba lama kaydin.",
        "\"Isku day mar kale\" wuxuu mar kale dirayaa isla qoraalkii.", "Isku day mar kale",
        "Ku noqo warqadda",
      ])
    #expect(
      card.elements.map { $0.traits.contains(.header) } == [true, false, false, false, false])
    #expect(card.elements.first?.identifier == "processing.error.server_title")
    for element in card.elements where element.traits.contains(.button) { element.activate() }
    #expect(taps == ["retry", "back"])
  }

  @Test func unreadableCardHasTipsAndThreeWaysOut() async throws {
    let card = try await HostedView { unreadable }
    #expect(
      card.elements.map(\.label)
        == [
          L10nKey.unreadHeading, .unreadTip1, .unreadTip4, .unreadRetry, .unreadCant, .unreadClose,
        ]
        .map { text($0) })
    #expect(card.elements.map { $0.traits.contains(.button) }.suffix(3) == [true, true, true])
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

  /// "…" can hide that an AI wrote it, or what was sent. Where a component gets too little height
  /// it takes what it needs.
  @available(iOS 18, *)
  @Test(arguments: [DynamicTypeSize.large, .accessibility5], [nil, 80] as [CGFloat?])
  func nothingIsCut(textSize: DynamicTypeSize, height: CGFloat?) throws {
    let components: [(String, AnyView)] = [
      ("disclosure", AnyView(DisclosureLine {})),
      ("switcher", AnyView(LanguageSwitcher(selection: .constant(.so)))),
      ("sending", AnyView(SendProgress(isBodySent: false, removedCount: 1))),
      ("sent", AnyView(SendProgress(isBodySent: true, removedCount: 0))),
      ("server error", AnyView(serverError())),
      ("unreadable", AnyView(unreadable)),
      ("three pages", AnyView(ThumbnailStrip(pages: pages(3)) { _ in })),
      ("prompt", AnyView(UnderstandingPrompt { _ in })),
    ]
    for (name, component) in components {
      let cut = try cutTexts(height: height, textSize: textSize) { component }
      #expect(!cut.isEmpty && !cut.contains(true), "\(name): \(cut)")
    }
  }
}
