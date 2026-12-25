import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

@MainActor
struct ComponentTests {
  private static func text(_ key: L10nKey, _ language: AppLanguage = .so) -> String {
    LocalizationController(language: language).text(key)
  }

  // MARK: Size

  /// What a component wants on a screen with margins.
  private func size(_ component: some View, at textSize: DynamicTypeSize = .large) -> CGSize {
    UIHostingController(
      rootView: component.dynamicTypeSize(textSize)
        .localized(by: LocalizationController(language: .so))
    ).sizeThatFits(in: CGSize(width: 362, height: CGFloat.greatestFiniteMagnitude))
  }

  @Test func buttonHeights() {
    let buttons = [
      size(PrimaryButton(Self.text(.primerCta), symbol: .docViewfinder) {}),
      size(PrimaryButton(Self.text(.primerCta), symbol: .docViewfinder, isEnabled: false) {}),
      size(SecondaryButton(Self.text(.deniedNotNow), symbol: .chevronBackward) {}),
      size(SecondaryButton(Self.text(.resultDelete), symbol: .trash, role: .destructive) {}),
    ]
    for button in buttons {
      #expect(button.height >= 56)
      #expect(button.width == 362)
    }
    // A long label gets more lines, never smaller text.
    let long = Self.text(.pickerProvenance)
    #expect(size(PrimaryButton(long, symbol: .docViewfinder) {}).height > 100)
    #expect(size(SecondaryButton(long, symbol: .docViewfinder) {}).height > 100)
  }

  @Test func quietLinkTarget() {
    let link = size(QuietLink(Self.text(.unreadClose)) {})
    #expect(link.height >= 44)
    // A short word too is 44 pt wide (P-final, 4.3).
    #expect(size(QuietLink(Self.text(.sheetClose)) {}).width >= 44)
    // As wide as its text and 8 pt on both sides (4.3).
    let words = size(Text(verbatim: Self.text(.unreadCant)).typeStyle(.body))
    let wide = size(QuietLink(Self.text(.unreadCant)) {})
    #expect(abs(wide.width - words.width - 16) < 1)
    #expect(size(QuietLink(Self.text(.pickerProvenance)) {}).height > 60)
  }

  @Test func rowHeights() {
    let rows = [
      size(OptionRow(Self.text(.langOptionSo), languageTag: "so", state: .selected) {}),
      size(OptionRow(Self.text(.pickerNav), languageTag: nil, state: .navigates) {}),
      size(SettingsRow(Self.text(.settingsAbout), value: nil, line: nil, style: .normal) {}),
    ]
    for row in rows {
      #expect(row.height >= 56)
      #expect(row.width == 362)
    }
  }

  @Test func closeControlTarget() async throws {
    let header = try await HostedView {
      SheetHeader(
        Self.text(.aisheetHeading), titleKey: .aisheetHeading, closeTitle: Self.text(.sheetClose),
        closeKey: .sheetClose
      ) {}
    }
    let close = try header.element("Xir")
    // 48 pt: iOS 27 draws a sheet that is not of full height at 0.96.
    #expect(close.frame.width >= 48 && close.frame.height >= 48, "\(close.frame)")
  }

  /// From AX3 the arrow of a row that opens something is its last line, after the explanation.
  @Test func theArrowFollowsTheExplanation() async throws {
    let tall = HostedView.Screen(size: CGSize(width: 402, height: 1600), top: 20, bottom: 0)
    let row = try await HostedView(textSize: .accessibilityExtraExtraExtraLarge, on: tall) {
      SettingsRow(
        Self.text(.settingsSupport), value: nil, line: Self.text(.settingsSupportLine),
        style: .normal
      ) {}
    }
    // Without the frame's own line.
    let area = try row.onlyElement().frame.integral.insetBy(dx: 0, dy: 4)
    let last = try #require(row.inkedRows(in: area).lastIndex(of: true))
    // A few rows up, at the middle of the last line: it is at the trailing edge only.
    let ink = try #require(row.dark(y: area.minY + CGFloat(last) - 4))
    #expect(ink.lowerBound > 201, "\(ink)")
  }

  /// The value goes under the label when they do not fit on one line.
  @Test func longSettingsValueDropsBelow() {
    func row(value: String) -> CGFloat {
      size(SettingsRow(Self.text(.settingsHistory), value: value, line: nil, style: .normal) {})
        .height
    }
    #expect(row(value: Self.text(.settingsHistoryOff)) == 56)
    #expect(row(value: Self.text(.settingsHistoryTurnOffButton)) > 70)
  }

  /// 5.4 starts at AX3.
  @Test func symbolsLeaveTheLineFromAX3() {
    let sizes = DynamicTypeSize.allCases
    #expect(sizes.filter(\.stacksSymbols) == [.accessibility3, .accessibility4, .accessibility5])
  }

  /// The symbol above a heading is the first thing to go (6.4).
  @Test func headingSymbolHidesFromAX3() {
    func height(_ symbol: Symbol?, _ textSize: DynamicTypeSize) -> CGFloat {
      size(SentenceHeading(Self.text(.langHeading), symbol: symbol), at: textSize).height
    }
    for textSize in DynamicTypeSize.allCases {
      let isTaller = height(.characterBubble, textSize) > height(nil, textSize) + 12
      #expect(isTaller == (textSize < .accessibility3), "\(textSize)")
    }
  }

  /// From one line to the next, between lines that do not wrap.
  private func lineDistance(
    at textSize: DynamicTypeSize, _ styled: (Text) -> some View
  ) -> CGFloat {
    func height(lines: Int) -> CGFloat {
      let text = Array(repeating: "H", count: lines).joined(separator: "\n")
      return size(styled(Text(verbatim: text)), at: textSize).height
    }
    return (height(lines: 11) - height(lines: 1)) / 10
  }

  /// P207. Single lines and buttons keep the system's own distance.
  @Test func theLinesOfAParagraphStand25PtApart() {
    #expect(abs(lineDistance(at: .large) { $0.typeStyle(.paragraph) } - 25) < 0.15)
    for textSize in DynamicTypeSize.allCases {
      let body = lineDistance(at: textSize) { $0.typeStyle(.body) }
      #expect(abs(body - lineDistance(at: textSize) { $0.font(.body) }) < 0.05, "\(textSize)")
    }
    // The air grows with the text.
    let extra = DynamicTypeSize.allCases.map { textSize in
      lineDistance(at: textSize) { $0.typeStyle(.paragraph) }
        - lineDistance(at: textSize) { $0.typeStyle(.body) }
    }
    #expect(zip(extra, extra.dropFirst()).allSatisfy { $0 <= $1 + 0.1 }, "\(extra)")
    #expect(extra.last! > 11, "\(extra)")
  }

  /// The same in the picture: from the top of the first line to the top of the ninth.
  @Test func theLinesOfAParagraphAreDrawn25PtApart() async throws {
    let text = Array(repeating: "H", count: 9).joined(separator: "\n")
    let view = try await HostedView {
      Text(verbatim: text).typeStyle(.paragraph).foregroundStyle(Color(.textPrimary))
    }
    let rows = view.inkedRows(in: CGRect(origin: .zero, size: HostedView.size))
    let tops = rows.indices.filter { rows[$0] && ($0 == 0 || !rows[$0 - 1]) }
    try #require(tops.count == 9, "\(tops)")
    #expect(abs(CGFloat(tops[8] - tops[0]) / 8 - 25) < 0.2, "\(tops)")
  }

  // MARK: Buttons

  @Test func disabledButtonDoesNotFire() async throws {
    var taps = 0
    for isEnabled in [true, false] {
      taps = 0
      let hosted = try await HostedView {
        PrimaryButton(Self.text(.primerCta), symbol: .docViewfinder, isEnabled: isEnabled) {
          taps += 1
        }
      }
      let button = try hosted.onlyElement()
      #expect(button.label == "Sawir warqad")
      #expect(button.traits.contains(.button))
      #expect(button.traits.contains(.notEnabled) == !isEnabled)
      button.activate()
      #expect(taps == (isEnabled ? 1 : 0))
    }
  }

  /// Every control is one button that says its text, not its symbol, and does its action once.
  @Test func controlsAreButtons() async throws {
    var taps = 0
    let tap = { taps += 1 }
    let words = Self.text(.settingsDeleteAll)
    let controls: [(String, AnyView)] = [
      ("secondary", AnyView(SecondaryButton(words, symbol: .chevronBackward, action: tap))),
      (
        "destructive",
        AnyView(SecondaryButton(words, symbol: .trash, role: .destructive, action: tap))
      ),
      ("link", AnyView(QuietLink(words, symbol: .gearshape, action: tap))),
      ("option", AnyView(OptionRow(words, languageTag: nil, state: .navigates, action: tap))),
      (
        "settings",
        AnyView(
          SettingsRow(
            words, value: nil, line: nil, symbol: .heart, style: .destructive, action: tap))
      ),
    ]
    for (name, control) in controls {
      taps = 0
      let element = try await HostedView { control }.onlyElement()
      #expect(element.label == words, "\(name)")
      #expect(element.traits.contains(.button), "\(name)")
      element.activate()
      #expect(taps == 1, "\(name)")
    }
  }

  // MARK: Rows

  @Test func optionRowTraits() async throws {
    func row(_ state: OptionRow.State, _ language: AppLanguage = .so) async throws
      -> HostedView.Element
    {
      try await HostedView(language: language) {
        OptionRow(Self.text(.langOptionNb), languageTag: "nb", state: state) {}
      }.onlyElement()
    }
    #expect(try await row(.selected).traits.contains(.selected))
    #expect(try await row(.selected).value == "")
    for state in [OptionRow.State.unselected, .current, .navigates] {
      #expect(try await !row(state).traits.contains(.selected))
    }
    #expect(try await row(.current).value == "Luqadda hadda")
    #expect(try await row(.current, .en).value == "Current language")
    #expect(try await row(.unselected).value == "")
    #expect(try await row(.navigates).value == "")
  }

  /// A language's own name is spoken in that language, and the rest in the app's.
  @Test func optionRowLanguage() async throws {
    func languages(_ tag: String?) async throws -> [String] {
      try await HostedView {
        OptionRow(Self.text(.langOptionNb), languageTag: tag, state: .current) {}
      }.onlyElement().spokenLanguages.map { String($0.prefix(2)) }
    }
    #expect(try await languages("nb") == ["nb"])
    #expect(try await languages("en") == ["en"])
    #expect(try await languages(nil) == ["so"])
  }

  @Test func iconRowIsOneElement() async throws {
    let words = Self.text(.deniedStep1)
    let plain = try await HostedView { IconRow(symbol: .lockShield, text: words) }.onlyElement()
    #expect(plain.label == words)
    #expect(!plain.traits.contains(.button))
    let numbered = try await HostedView {
      IconRow(symbol: .gearshape, number: 1, text: words)
    }.onlyElement()
    #expect(numbered.label == "1, \(words)")
    let withoutSymbol = try await HostedView {
      IconRow(symbol: nil, number: 2, text: words)
    }.onlyElement()
    #expect(withoutSymbol.label == "2, \(words)")
  }

  /// Camera Denied says "Step 1 of 3" (6.5): the screen gives the row a label of its own.
  @Test func aLabelFromOutsideReplacesTheIconRowsOwn() async throws {
    let l10n = LocalizationController(language: .so)
    let label = "\(l10n.text(.deniedA11yStep, "1", "3")), \(l10n.text(.deniedStep1))"
    let row = try await HostedView {
      IconRow(symbol: .gearshape, number: 1, text: l10n.text(.deniedStep1))
        .accessibilityLabel(Text(verbatim: label))
    }.onlyElement()
    #expect(row.label == "Tallaabada 1 ee 3, Fur Dejinta")
  }

  @Test func settingsRowIsOneElement() async throws {
    let title = Self.text(.settingsHistory)
    let off = Self.text(.settingsHistoryOff)
    let line = Self.text(.settingsHistoryOffLine)
    let row = try await HostedView {
      SettingsRow(title, value: off, line: line, symbol: .clockArrowCirclepath, style: .normal) {}
    }.onlyElement()
    #expect(row.label == title)
    #expect(row.value == "\(off), \(line)")
    #expect(row.traits.contains(.button))
    // With no action there is nothing to open (6.23).
    let fixed = try await HostedView {
      SettingsRow(title, value: off, line: nil, style: .normal, action: nil)
    }.onlyElement()
    #expect(fixed.label == title)
    #expect(fixed.value == off)
    #expect(!fixed.traits.contains(.button))
  }

  // MARK: Headings and containers

  @Test func headings() async throws {
    let heading = try await HostedView { SentenceHeading(Self.text(.reviewHeading)) }.onlyElement()
    #expect(heading.traits.contains(.header))
    let sheet = try await HostedView {
      SheetHeader(
        Self.text(.aisheetHeading), titleKey: .aisheetHeading, closeTitle: Self.text(.sheetClose),
        closeKey: .sheetClose
      ) {}
    }
    #expect(sheet.elements.map(\.label) == [Self.text(.aisheetHeading), "Xir"])
    #expect(sheet.elements.map { $0.traits.contains(.header) } == [true, false])
    #expect(sheet.elements.map(\.identifier) == ["aisheet.heading", "sheet.close"])
    let empty = try await HostedView {
      EmptyState(symbol: .tray, text: Self.text(.historyEmpty))
    }.onlyElement()
    #expect(empty.label == Self.text(.historyEmpty))
    #expect(!empty.traits.contains(.header))
  }

  /// The symbol above a heading only decorates it: VoiceOver does not meet it.
  @Test func headingSymbolIsNotRead() async throws {
    let heading = try await HostedView {
      SentenceHeading(Self.text(.langHeading), symbol: .characterBubble)
    }.onlyElement()
    #expect(heading.label == Self.text(.langHeading))
    #expect(heading.traits.contains(.header))
    #expect(!heading.traits.contains(.image))
  }

  /// Language Select says its heading in three languages, each in its own voice (6.4).
  @Test func headingIsSpokenInTheLanguageOfItsLocale() async throws {
    let headings = try await HostedView {
      VStack {
        ForEach([AppLanguage.so, .nb, .en], id: \.self) { language in
          SentenceHeading(Self.text(.langHeading, language)).environment(\.locale, language.locale)
        }
      }
    }.elements
    #expect(headings.map { $0.spokenLanguages.map { $0.prefix(2) } } == [["so"], ["nb"], ["en"]])
    #expect(headings.allSatisfy { $0.traits.contains(.header) })
  }

  /// The title is also heard first when the Close control stands above it.
  @Test func sheetTitleIsReadBeforeClose() async throws {
    var closed = 0
    let sheet = try await HostedView(textSize: .accessibilityExtraExtraExtraLarge) {
      SheetHeader(
        Self.text(.aisheetHeading), titleKey: .aisheetHeading, closeTitle: Self.text(.sheetClose),
        closeKey: .sheetClose
      ) { closed += 1 }
    }
    let labels = sheet.elements.map(\.label)
    #expect(labels == [Self.text(.aisheetHeading), "Xir"])
    let title = try sheet.element(Self.text(.aisheetHeading))
    #expect(try sheet.element("Xir").frame.maxY <= title.frame.minY)
    try sheet.element("Xir").activate()
    #expect(closed == 1)
  }

  /// A card is not one element: what is in it can be reached and used.
  @Test func cardContentIsReachable() async throws {
    var taps = 0
    let card = try await HostedView {
      Card(header: Self.text(.resultSummaryLabel), symbol: .sparkles) {
        Text(verbatim: RunningExample.explanation.summarySo).typeStyle(.paragraph)
        QuietLink(Self.text(.sheetClose)) { taps += 1 }
      }
    }
    #expect(
      card.elements.map(\.label) == [
        Self.text(.resultSummaryLabel), RunningExample.explanation.summarySo, "Xir",
      ])
    #expect(card.elements.map { $0.traits.contains(.header) } == [true, false, false])
    try card.element("Xir").activate()
    #expect(taps == 1)
    let plain = try await HostedView {
      Card(header: nil, symbol: nil) { Text(verbatim: Self.text(.reviewStatus)) }
    }
    #expect(plain.elements.map(\.label) == [Self.text(.reviewStatus)])
  }

  // MARK: Screen

  private struct SecondPage<Page: View>: View {
    @ViewBuilder let page: Page
    @State private var path = [1]

    var body: some View {
      NavigationStack(path: $path) {
        Color(.bg).navigationDestination(for: Int.self) { _ in page }
      }
    }
  }

  /// The scaffold as the second page of a stack.
  private func pushed(
    back: (() -> Void)?, title: String? = nil, language: AppLanguage = .so,
    textSize: UIContentSizeCategory = .large, lines: Int = 1
  ) async throws -> HostedView {
    let screen = try await HostedView(language: language, textSize: textSize) {
      SecondPage {
        ScreenScaffold(title: title, back: back) {
          ForEach(0..<lines, id: \.self) { _ in
            Text(verbatim: Self.text(.privacyRow1)).typeStyle(.body)
          }
        } buttons: {
          PrimaryButton(Self.text(.langContinue), symbol: .checkmarkCircle) {}
        }
      }
    }
    try await waitUntilShown(screen)
    return screen
  }

  /// UIKit tells a page that it is shown some time after it can be seen.
  private func waitUntilShown(_ screen: HostedView) async throws {
    let swipe = try #require(screen.navigation?.interactivePopGestureRecognizer)
    try await HostedView.wait(for: "the page to be shown") {
      swipe.delegate is BackGestures.Controller
    }
  }

  @Test(arguments: [(AppLanguage.so, "Dib u noqo"), (.nb, "Tilbake"), (.en, "Back")])
  func backButtonLabel(language: AppLanguage, label: String) async throws {
    var backs = 0
    let screen = try await pushed(back: { backs += 1 }, language: language)
    let button = try screen.element(label)
    #expect(button.traits.contains(.button))
    button.activate()
    #expect(backs == 1)
    // Ours is the only one: the system's would speak the phone's language.
    #expect(screen.elements.count { $0.traits.contains(.button) } == 2)
  }

  @Test func theTouchAreaOfBack() async throws {
    let screen = try await pushed(back: {})
    let back = try screen.element("Dib u noqo")
    // The system's bar makes the element 36 pt high, so what a finger can touch is measured.
    #expect(back.frame.width >= 44, "\(back.frame)")
    let middle = CGPoint(x: back.frame.midX, y: back.frame.midY)
    let button = try #require(screen.touched(x: middle.x, y: middle.y))
    func reach(_ step: CGVector) -> Int {
      (1...40).prefix {
        screen.touched(
          x: middle.x + step.dx * CGFloat($0), y: middle.y + step.dy * CGFloat($0)) === button
      }.count
    }
    let width = reach(CGVector(dx: -1, dy: 0)) + reach(CGVector(dx: 1, dy: 0)) + 1
    let height = reach(CGVector(dx: 0, dy: -1)) + reach(CGVector(dx: 0, dy: 1)) + 1
    #expect(width >= 44 && height >= 44, "\(width) x \(height), \(button)")
    // It is the button's own view and not the whole bar.
    #expect(screen.touched(x: middle.x + 150, y: middle.y) !== button)
  }

  /// Whether the scroll bar of the page can be seen.
  private func showsScrollBar(_ screen: HostedView) -> Bool {
    screen.page?.subviews.contains {
      String(describing: type(of: $0)).contains("ScrollIndicator") && $0.alpha > 0
    } ?? false
  }

  /// P184: a page that goes on shows its scroll bar for a moment when it comes.
  @Test func theScrollBarShowsItself() async throws {
    let screen = try await pushed(back: {}, lines: 40)
    try await HostedView.wait(for: "the scroll bar") { showsScrollBar(screen) }
  }

  /// The pictures turn it off.
  @Test func theScrollBarCanStayHidden() async throws {
    let screen = try await HostedView {
      ScreenScaffold(title: nil, back: nil) {
        Text(verbatim: Self.text(.privacyRow1)).typeStyle(.body)
        Color(.primary).frame(height: 3000)
      } buttons: {
      }
      .environment(\.flashesScrollIndicators, false)
    }
    for _ in 0..<50 {
      #expect(!showsScrollBar(screen))
      try await Task.sleep(for: .milliseconds(10))
    }
  }

  @Test func noBackButtonWithoutBack() async throws {
    let screen = try await pushed(back: nil)
    #expect(screen.elements.map(\.label) == [Self.text(.privacyRow1), Self.text(.langContinue)])
  }

  @Test func toolbarTitle() async throws {
    let screen = try await pushed(back: {}, title: Self.text(.settingsTitle))
    let title = try screen.element("Dejinta")
    #expect(title.traits.contains(.header))
    // Leading: right after the back button.
    let back = try screen.element("Dib u noqo")
    #expect(title.frame.minX > back.frame.maxX)
    #expect(title.frame.minX < 100)
  }

  /// The two-finger scrub goes back from everything on the screen, once.
  @Test func escapeGoesBack() async throws {
    var backs = 0
    let title = Self.text(.settingsTitle)
    let screen = try await pushed(back: { backs += 1 }, title: title)
    let everything = [Self.text(.privacyRow1), Self.text(.langContinue), "Dib u noqo", title]
    #expect(Set(screen.elements.map(\.label)) == Set(everything))
    for element in screen.elements {
      backs = 0
      #expect(element.escape(), "\(element.label)")
      #expect(backs == 1, "\(element.label)")
    }
    // SwiftUI drops an action on a page that is only a scroll view, so this needs its own check.
    let withoutButtons = try await HostedView {
      SecondPage {
        ScreenScaffold(title: title, back: { backs += 1 }) {
          Text(verbatim: Self.text(.privacyRow1)).typeStyle(.body)
        } buttons: {
        }
      }
    }
    try await waitUntilShown(withoutButtons)
    backs = 0
    #expect(try withoutButtons.element(Self.text(.privacyRow1)).escape())
    #expect(backs == 1)
    let noWayBack = try await pushed(back: nil, title: title)
    #expect(noWayBack.elements.count == 3)
    #expect(noWayBack.elements.allSatisfy { !$0.escape() })
  }

  /// A sheet whose first page is a scaffold.
  private struct Sheet: View {
    let back: (() -> Void)?
    let onDismiss: () -> Void
    @State private var isShown = true

    var body: some View {
      Color(.bg).sheet(isPresented: $isShown, onDismiss: onDismiss) {
        NavigationStack {
          ScreenScaffold(title: ComponentTests.text(.settingsTitle), back: back) {
            Text(verbatim: ComponentTests.text(.privacyRow1)).typeStyle(.body)
          } buttons: {
          }
        }
        .localized(by: LocalizationController(language: .so))
      }
    }
  }

  /// The first page of a sheet has nothing under it. With `back` the scrub calls it; without, the
  /// sheet takes the scrub and closes.
  @Test func escapeInASheet() async throws {
    var backs = 0
    var closed = 0
    let withBack = try await HostedView { Sheet(back: { backs += 1 }) { closed += 1 } }
    try await waitUntilShown(withBack)
    #expect(withBack.elements.count == 3)
    for element in withBack.elements {
      backs = 0
      #expect(element.escape(), "\(element.label)")
      #expect(backs == 1, "\(element.label)")
    }
    #expect(closed == 0)

    let withoutBack = try await HostedView { Sheet(back: nil) { closed += 1 } }
    try await waitUntilShown(withoutBack)
    #expect(try withoutBack.element(Self.text(.privacyRow1)).escape())
    try await HostedView.wait(for: "the sheet to close") { closed == 1 }
  }

  /// A page like Processing: Stop stands in the content, and the scrub means Stop (6.18).
  private func processing(
    back: (() -> Void)? = nil, escape: @escaping () -> Void, hasButtons: Bool = false,
    textSize: UIContentSizeCategory = .large
  ) async throws -> HostedView {
    let screen = try await HostedView(textSize: textSize) {
      SecondPage {
        ScreenScaffold(title: Self.text(.settingsTitle), back: back, escape: escape) {
          Text(verbatim: Self.text(.processingSending)).typeStyle(.body)
          SecondaryButton(Self.text(.processingStop), symbol: .stopCircle) {}
        } buttons: {
          if hasButtons { PrimaryButton(Self.text(.langContinue), symbol: .checkmarkCircle) {} }
        }
      }
    }
    try await waitUntilShown(screen)
    return screen
  }

  @Test(
    arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge], [false, true])
  func aScreenWithoutBackHasItsOwnEscape(
    textSize: UIContentSizeCategory, hasButtons: Bool
  ) async throws {
    var stops = 0
    let screen = try await processing(
      escape: { stops += 1 }, hasButtons: hasButtons, textSize: textSize)
    let labels = [
      Self.text(.settingsTitle), Self.text(.processingSending), Self.text(.processingStop),
    ]
    // No back button comes with it.
    #expect(
      Set(screen.elements.map(\.label))
        == Set(labels + (hasButtons ? [Self.text(.langContinue)] : [])))
    for element in screen.elements {
      stops = 0
      #expect(element.escape(), "\(element.label)")
      #expect(stops == 1, "\(element.label)")
    }
  }

  @Test func escapeWinsOverBack() async throws {
    var backs = 0
    var stops = 0
    let screen = try await processing(back: { backs += 1 }, escape: { stops += 1 })
    for element in screen.elements { #expect(element.escape(), "\(element.label)") }
    #expect(stops == screen.elements.count)
    #expect(backs == 0)
    try screen.element("Dib u noqo").activate()
    #expect(backs == 1)
  }

  /// Pinned at normal sizes; at the end of the scroll at accessibility sizes (4.3).
  @Test(arguments: [
    (UIContentSizeCategory.large, true), (.extraExtraExtraLarge, true),
    (.accessibilityMedium, false), (.accessibilityExtraExtraExtraLarge, false),
  ])
  func buttonsArePinnedAtNormalSizes(textSize: UIContentSizeCategory, isPinned: Bool) async throws {
    let screen = try await pushed(back: {}, textSize: textSize, lines: 40)
    let button = try screen.element(Self.text(.langContinue))
    #expect((button.frame.maxY <= HostedView.size.height) == isPinned)
    // Read after the content, wherever it stands.
    let labels = screen.elements.map(\.label)
    #expect(labels.count { $0 == Self.text(.privacyRow1) } == 40)
    #expect(
      try #require(labels.lastIndex(of: Self.text(.privacyRow1)))
        < #require(labels.firstIndex(of: Self.text(.langContinue))))
  }

  /// Long content goes on behind the home indicator; only buttons have paper under them there.
  @Test func nothingCoversTheContentWithoutButtons() async throws {
    func isCovered(_ screen: HostedView) -> Bool {
      screen.pixel(x: 200, y: 860) != screen.pixel(x: 200, y: 600)
    }
    func screen(@ViewBuilder _ buttons: () -> some View) async throws -> HostedView {
      try await HostedView {
        ScreenScaffold(title: nil, back: nil) {
          Text(verbatim: Self.text(.privacyRow1)).typeStyle(.body)
          Color(.primary).frame(height: 3000)
        } buttons: {
          buttons()
        }
      }
    }
    let isShown = false
    #expect(try await !isCovered(screen {}))
    #expect(
      try await !isCovered(screen { if isShown { QuietLink(Self.text(.sheetClose)) {} } }))
    #expect(try await isCovered(screen { QuietLink(Self.text(.sheetClose)) {} }))
  }

  /// Where the swipe back may start. The swipe itself is tested in the running app.
  @Test func swipeBack() async throws {
    func maySwipe(_ screen: HostedView) throws -> [Bool] {
      let navigation = try #require(screen.navigation)
      var gestures = [navigation.interactivePopGestureRecognizer]
      if #available(iOS 26.0, *) {
        gestures.append(navigation.interactiveContentPopGestureRecognizer)
      }
      return try gestures.map { gesture in
        let gesture = try #require(gesture)
        return gesture.isEnabled
          && gesture.delegate?.gestureRecognizerShouldBegin?(gesture) ?? true
      }
    }
    #expect(try await maySwipe(pushed(back: {})) == [true, true])
    #expect(try await maySwipe(pushed(back: nil)) == [false, false])
    #expect(try await maySwipe(processing(escape: {})) == [false, false])
    #expect(try await maySwipe(processing(back: {}, escape: {})) == [true, true])
    let root = try await HostedView {
      NavigationStack {
        ScreenScaffold(title: nil, back: {}) {
          Text(verbatim: Self.text(.privacyRow1))
        } buttons: {
        }
      }
    }
    try await waitUntilShown(root)
    // Nothing to go back to. The second swipe is the system's own here.
    #expect(try maySwipe(root).first == false)
  }

  /// The page underneath must not be left with the answers of a page that is gone.
  @Test func theSystemGetsItsGesturesBack() async throws {
    let screen = try await processing(escape: {})
    let navigation = try #require(screen.navigation)
    let swipe = try #require(navigation.interactivePopGestureRecognizer)
    // Kept, so that an answer it left behind would still be given.
    let gestures = try #require(swipe.delegate as? BackGestures.Controller)
    #expect(navigation.view.accessibilityPerformEscape())
    navigation.popViewController(animated: false)
    try await HostedView.wait(for: "the page to go") {
      navigation.viewControllers.count == 1 && !(swipe.delegate is BackGestures.Controller)
    }
    #expect(swipe.delegate != nil)
    #expect(!navigation.view.accessibilityPerformEscape())
    withExtendedLifetime(gestures) {}
  }
}
