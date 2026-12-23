import DocumentText
import SwiftUI
import Testing

@testable import Brevhjelp

/// One picture for each component, with its states under each other. design/code-map.md names
/// the Figma component each is compared with.
@MainActor
struct ComponentSnapshots {
  /// The states under each other at the screen's margins.
  private func column(
    spacing: CGFloat = Space.buttonGap, @ViewBuilder _ states: () -> some View
  ) -> some View {
    VStack(alignment: .leading, spacing: spacing, content: states)
      .padding(.horizontal, Space.screenMargin)
      .padding(.vertical, Space.topInset)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  @Test func primaryButton() throws {
    try snapshot("components.primary_button", .somali) { l10n in
      column {
        PrimaryButton(l10n.text(.primerCta), symbol: .docViewfinder) {}
        PrimaryButton(l10n.text(.multipageDone), symbol: .checkmarkCircle, isEnabled: false) {}
        PrimaryButton(l10n.text(.hsheetHeading), symbol: .checkmarkCircle) {}
      }
    }
  }

  @Test func secondaryButton() throws {
    try snapshot("components.secondary_button", .somali) { l10n in
      column {
        SecondaryButton(l10n.text(.primerNotNow), symbol: .chevronBackward) {}
        SecondaryButton(l10n.text(.multipageAdd), symbol: .docBadgePlus) {}.disabled(true)
        SecondaryButton(l10n.text(.settingsDeleteAll), symbol: .trash, role: .destructive) {}
        SecondaryButton(
          l10n.text(.settingsHistoryTurnOffButton), symbol: .trash, role: .destructive
        ) {}
      }
    }
  }

  @Test func quietLink() throws {
    try snapshot("components.quiet_link", .somali) { l10n in
      column {
        QuietLink(l10n.text(.settingsTitle), symbol: .gearshape) {}
        QuietLink(l10n.text(.unreadCant)) {}
        QuietLink(l10n.text(.settingsHistoryOffLine)) {}
      }
    }
  }

  @Test func sentenceHeading() throws {
    try snapshot("components.sentence_heading", .somali) { l10n in
      column {
        SentenceHeading(l10n.text(.primerSentence))
        SentenceHeading(l10n.text(.reviewHeading))
        SentenceHeading(l10n.text(.langHeading), symbol: .characterBubble)
      }
    }
  }

  @Test func sheetHeader() throws {
    try snapshot("components.sheet_header", .somali) { l10n in
      column(spacing: Space.blockGap) {
        SheetHeader(
          l10n.text(.aisheetHeading), titleKey: .aisheetHeading, closeTitle: l10n.text(.sheetClose),
          closeKey: .sheetClose
        ) {}
        SheetHeader(
          l10n.text(.hsheetHeading), titleKey: .hsheetHeading, closeTitle: l10n.text(.sheetClose),
          closeKey: .sheetClose
        ) {}
      }
    }
  }

  @Test func iconRow() throws {
    try snapshot("components.icon_row", .somali) { l10n in
      column(spacing: 0) {
        IconRow(symbol: .iphone, text: l10n.text(.privacyRow1))
        IconRow(symbol: .lockShield, text: l10n.text(.privacyRow2))
        IconRow(symbol: .gearshape, number: 1, text: l10n.text(.deniedStep1))
        IconRow(symbol: nil, number: 2, text: l10n.text(.aisheetRow2))
      }
    }
  }

  @Test func optionRow() throws {
    try snapshot("components.option_row", .somali) { l10n in
      column {
        OptionRow(l10n.text(.langOptionSo), languageTag: "so", state: .selected) {}
        OptionRow(l10n.text(.langOptionNb), languageTag: "nb", state: .unselected) {}
        OptionRow(l10n.text(.langOptionEn), languageTag: "en", state: .current) {}
        OptionRow(l10n.text(.pickerNav), languageTag: "nb", state: .navigates) {}
        OptionRow(l10n.text(.pickerBank), languageTag: nil, state: .navigates) {}
      }
    }
  }

  @Test func card() throws {
    try snapshot("components.card", .somali) { l10n in
      column(spacing: Space.cardGap) {
        Card(header: l10n.text(.resultSummaryLabel), symbol: .sparkles) {
          Text(verbatim: RunningExample.explanation.summarySo)
            .typeStyle(.paragraph)
            .foregroundStyle(Color(.textPrimary))
        }
        Card(header: nil, symbol: nil) {
          Text(verbatim: l10n.text(.reviewStatus))
            .typeStyle(.body)
            .foregroundStyle(Color(.textPrimary))
        }
      }
    }
  }

  @Test func settingsRow() throws {
    try snapshot("components.settings_row", .somali) { l10n in
      let title = l10n.text(.settingsHistory)
      column(spacing: Space.blockGap) {
        SettingsGroup {
          SettingsRow(
            l10n.text(.settingsLanguage), value: l10n.text(.langOptionSo), line: nil,
            symbol: .characterBubble, style: .normal
          ) {}
          SettingsRow(
            title, value: l10n.text(.settingsHistoryOff),
            line: l10n.text(.settingsHistoryOffLine), symbol: .clockArrowCirclepath,
            style: .normal
          ) {}
          SettingsRow(
            l10n.text(.settingsAbout), value: nil, line: nil, symbol: .infoCircle, style: .normal
          ) {}
        }
        SettingsGroup {
          SettingsRow(
            title, value: l10n.text(.settingsHistoryOn),
            line: l10n.text(.settingsHistoryOnLine), symbol: .clockArrowCirclepath,
            style: .normal, action: nil)
          SettingsRow(
            l10n.text(.settingsDeleteAll), value: nil, line: nil, style: .destructive
          ) {}
        }
      }
    }
  }

  @Test func emptyState() throws {
    try snapshot("components.empty_state", .somali) { l10n in
      column { EmptyState(symbol: .tray, text: l10n.text(.historyEmpty)) }
    }
  }

  @Test func screenScaffold() throws {
    try snapshot("components.screen_scaffold", .somali) { l10n in
      NavigationStack {
        ScreenScaffold(title: l10n.text(.settingsTitle), back: {}) {
          SentenceHeading(l10n.text(.multipageQuestion))
          Text(verbatim: l10n.text(.multipageInstruction))
            .typeStyle(.paragraph)
            .foregroundStyle(Color(.textPrimary))
        } buttons: {
          PrimaryButton(l10n.text(.multipageDone), symbol: .checkmarkCircle) {}
          SecondaryButton(l10n.text(.multipageAdd), symbol: .docBadgePlus) {}
        }
      }
    }
  }

  // MARK: What the letter says

  private static let explanation = RunningExample.explanation
  private static let deadlineQuote = explanation.deadlineSourceQuote!
  private static let dateLine = explanation.letterDateSourceQuote!

  @Test func sourceQuote() throws {
    try snapshot("components.source_quote", .somali) { l10n in
      let label = l10n.text(.quoteFromLetter)
      column {
        Card(header: nil, symbol: nil) {
          SourceQuote(Self.deadlineQuote, label: label, form: .standalone)
          SourceQuote(Self.dateLine, label: label, form: .compact)
          SourceQuote(Self.explanation.senderSourceQuote!, label: label, form: .compact)
        }
      }
    }
  }

  @Test func deadlineBanner() throws {
    try snapshot("components.deadline_banner", .somali) { l10n in
      let date = l10n.date(iso: Self.explanation.deadline!)!
      column(spacing: Space.cardGap) {
        DeadlineBanner(
          .found(date: date, quote: Self.deadlineQuote, anchorQuote: Self.dateLine))
        DeadlineBanner(.found(date: date, quote: Self.deadlineQuote, anchorQuote: nil))
        DeadlineBanner(.notFound)
        DeadlineBanner(.uncertain(sender: Self.explanation.sender!))
      }
    }
  }

  @Test func confidenceBadge() throws {
    try snapshot("components.confidence_badge", .somali) { _ in
      column {
        Card(header: nil, symbol: nil) {
          ConfidenceBadge(.checkThis)
          ConfidenceBadge(.notSure)
        }
      }
    }
  }

  /// A chip after a label, two chips in one sentence, and a second page.
  @Test func letterText() throws {
    let first = RunningExample.letter.components(separatedBy: "\n\n").prefix(4)
    let second = RunningExample.letterWithTwoIDs.components(separatedBy: "\n\n")[4...5]
    let text = """
      \(first.joined(separator: "\n\n"))
      \(PageMarker.literal(page: 2))
      \(second.joined(separator: "\n\n"))
      """
    try snapshot("components.letter_text", .somali) { l10n in
      column {
        LetterText(
          text: text, chipLabel: l10n.text(.redactChip),
          pageLabel: { l10n.text(.pageMarker, String($0)) })
      }
    }
  }

  @Test func letterTextPill() throws {
    try snapshot("components.letter_text_pill", .somali) { _ in
      column { LetterTextPill {} }
    }
  }

  @Test func readBackRow() throws {
    try snapshot("components.read_back_row", .somali) { l10n in
      let date = l10n.date(iso: Self.explanation.letterDate!)
      column {
        Card(header: nil, symbol: nil) {
          ReadBackRow(
            label: l10n.text(.reviewLabelSender), value: Self.explanation.sender,
            isUncertain: false, isLetterText: false)
          ReadBackRow(
            label: l10n.text(.reviewLabelDate), value: date, isUncertain: true,
            isLetterText: false)
          ReadBackRow(
            label: l10n.text(.reviewLabelDate), value: nil, isUncertain: false,
            isLetterText: false)
          ReadBackRow(
            label: l10n.text(.reviewLabelDateSentence), value: Self.deadlineQuote,
            isUncertain: false, isLetterText: true)
        }
      }
    }
  }

  @Test func contactBlock() throws {
    let contact = Self.explanation.contact
    func found(isUncertain: Bool) -> ContactBlock.State {
      .found(
        sender: Self.explanation.sender, phone: contact.phone!,
        tel: PhoneLink.url(for: contact.phone!)!, quote: contact.sourceQuote!,
        isUncertain: isUncertain)
    }
    try snapshot("components.contact_block", .somali) { _ in
      column(spacing: Space.cardGap) {
        ContactBlock(found(isUncertain: false), isPrimary: false)
        ContactBlock(found(isUncertain: true), isPrimary: true)
        ContactBlock(.notFound(sender: Self.explanation.sender), isPrimary: false)
      }
    }
  }

  @Test func linkRow() throws {
    try snapshot("components.link_row", .somali) { _ in
      column(spacing: Space.blockGap) {
        LinkRow(domain: .navNo, isPrimary: false)
        LinkRow(domain: .skatteetatenNo, isPrimary: false)
        LinkRow(domain: .navNo, isPrimary: true)
      }
    }
  }

  @Test func disclosureLine() throws {
    try snapshot("components.disclosure_line", .somali) { _ in
      column { DisclosureLine {} }
    }
  }

  @Test func languageSwitcher() throws {
    try snapshot("components.language_switcher", .somali) { _ in
      column(spacing: Space.blockGap) {
        LanguageSwitcher(selection: .constant(.so))
        LanguageSwitcher(selection: .constant(.nb))
        LanguageSwitcher(selection: .constant(.en))
      }
    }
  }

  @Test func languageSheet() throws {
    try snapshot("components.language_sheet", .somali) { _ in
      LanguageSheet(selection: .so, onSelect: { _ in }, onClose: {})
        .background(Color(.surfaceElevated))
    }
  }

  @Test func sendProgress() throws {
    try snapshot("components.send_progress", .somali) { _ in
      column(spacing: Space.blockGap) {
        SendProgress(isBodySent: false, removedCount: 1)
        SendProgress(isBodySent: true, removedCount: 1)
        SendProgress(isBodySent: true, removedCount: 0)
      }
    }
  }

  @Test func readingProgress() throws {
    try snapshot("components.reading_progress", .somali) { _ in
      column { ReadingProgress() }
    }
  }

  /// What an Error Card's sheet shows. A picture cannot present a sheet.
  private struct ErrorSheet<Content: View, Buttons: View>: View {
    let card: ErrorCard<Content, Buttons>
    var body: some View { SheetPage { card.parts }.background(Color(.surfaceElevated)) }
  }

  /// The card, or from AX1, where it is a sheet, that sheet.
  private struct CardOrSheet<Card: View, Sheet: View>: View {
    @ViewBuilder let card: Card
    @ViewBuilder let sheet: Sheet
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var body: some View { if dynamicTypeSize.isAccessibilitySize { sheet } else { card } }
  }

  private func serverError(_ l10n: LocalizationController) -> ErrorCard<some View, some View> {
    ErrorCard(
      title: l10n.text(.processingErrorServerTitle), titleKey: .processingErrorServerTitle,
      symbol: .exclamationmarkTriangle, message: [l10n.text(.processingErrorServerBody)]
    ) {
      Text(verbatim: l10n.text(.processingErrorRetryNote))
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textSecondary))
    } buttons: {
      PrimaryButton(l10n.text(.processingErrorRetry), symbol: .paperplane) {}
      SecondaryButton(l10n.text(.processingErrorBack), symbol: .chevronBackward) {}
    } onSwipeAway: {
    }
  }

  private func unreadable(
    _ l10n: LocalizationController, isFirstFailure: Bool
  ) -> ErrorCard<some View, some View> {
    ErrorCard(
      title: l10n.text(.unreadHeading), titleKey: .unreadHeading,
      symbol: .docTextMagnifyingglass, message: []
    ) {
      VStack(spacing: 0) {
        IconRow(symbol: .sunMax, text: l10n.text(.unreadTip1))
        IconRow(symbol: .handRaised, text: l10n.text(.unreadTip2))
        IconRow(symbol: .rectangleDashed, text: l10n.text(.unreadTip3))
        if !isFirstFailure { IconRow(symbol: .person2, text: l10n.text(.unreadTip4)) }
      }
    } buttons: {
      PrimaryButton(l10n.text(.unreadRetry), symbol: .docViewfinder) {}
      SecondaryButton(l10n.text(.unreadCant), symbol: .buildingColumns) {}
      QuietLink(l10n.text(.unreadClose)) {}
    } onSwipeAway: {
    }
  }

  /// In a page.
  @Test func errorCard() throws {
    try snapshot("components.error_card", .somali) { l10n in
      CardOrSheet {
        column { serverError(l10n) }
      } sheet: {
        ErrorSheet(card: serverError(l10n))
      }
    }
  }

  @Test func errorCardOverAScreen() throws {
    try snapshot("components.error_card_over_screen", .somali) { l10n in
      CardOrSheet {
        column { ThumbnailStrip(pages: [RunningExample.page(1)]) { _ in } }
          .errorCard(isShown: true) { unreadable(l10n, isFirstFailure: false) }
      } sheet: {
        ErrorSheet(card: unreadable(l10n, isFirstFailure: false))
      }
    }
  }

  /// Also below AX1, where the card does not fit on the phone.
  @Test func errorSheet() throws {
    try snapshot("components.error_sheet", .somali) { l10n in
      ErrorSheet(card: unreadable(l10n, isFirstFailure: true))
    }
  }

  @Test func thumbnailStrip() throws {
    try snapshot("components.thumbnail_strip", .somali) { _ in
      column(spacing: Space.s10) {
        ForEach([1, 3, 5], id: \.self) { count in
          ThumbnailStrip(pages: (1...count).map(RunningExample.page)) { _ in }
        }
      }
    }
  }

  @Test func understandingPrompt() throws {
    try snapshot("components.understanding_prompt", .somali) { _ in
      column(spacing: Space.blockGap) {
        UnderstandingPrompt { _ in }
        // The Somali answers have no room in one row. These have.
        UnderstandingPrompt { _ in }.localized(by: LocalizationController(language: .nb))
      }
    }
  }

  // MARK: Pixels

  /// 6.19 and 4.4: paper with a shadow, that is a shadow only in light mode.
  @Test(arguments: [false, true])
  func errorCardIsPaper(isDark: Bool) throws {
    let snapshotCase = SnapshotCase(isDark: isDark)
    let card = try picture(snapshotCase) { l10n in
      column {
        ErrorCard(
          title: l10n.text(.unreadHeading), titleKey: .unreadHeading,
          symbol: .docTextMagnifyingglass, message: []
        ) {
        } buttons: {
          Color(.quoteRule).frame(height: Size.button)
        } onSwipeAway: {
        }
      }
    }
    let lowest = try #require(card.rows(of: hex(.quoteRule, snapshotCase)).last)
    let edge = lowest + Int(Space.s5)
    #expect(try card.hex(201, edge - 5) == hex(.surfaceElevated, snapshotCase))
    #expect(try (card.hex(201, edge + 3) != hex(.bg, snapshotCase)) == !isDark)
  }

  /// 6.19: the scrim covers all of the screen, also under the system's bars, and the card stands in
  /// the middle of what is between them.
  @Test(arguments: [false, true])
  func theScrimCoversTheWholeScreen(isDark: Bool) throws {
    let snapshotCase = SnapshotCase(isDark: isDark)
    let shown = try picture(snapshotCase) { l10n in
      Color(.bg).ignoresSafeArea()
        .errorCard(isShown: true) { unreadable(l10n, isFirstFailure: true) }
    }
    let scrim = try picture(snapshotCase) { _ in
      Color(.bg).overlay { Color(.scrim) }.ignoresSafeArea()
    }.hex(200, 400)
    for (x, y) in [(2, 2), (399, 2), (201, 30), (8, 437), (2, 871), (399, 871)] {
      #expect(shown.hex(x, y) == scrim, "\(x), \(y)")
    }
    // Exactly its colour: in dark mode `rows(of:)` takes the scrim for paper as well.
    let color = try hex(.surfaceElevated, snapshotCase)
    let paper = (0..<shown.height).filter { shown.hex(30, $0) == color }
    let first = try #require(paper.first)
    let last = try #require(paper.last)
    #expect(abs((first + last) / 2 - (62 + 874 - 34) / 2) <= 1)
  }

  /// 6.18: with Increase Contrast the track is `border-strong`.
  @Test(arguments: [false, true])
  func increaseContrastDarkensTheProgressTrack(isHighContrast: Bool) throws {
    let snapshotCase = SnapshotCase(isHighContrast: isHighContrast)
    let progress = try picture(snapshotCase) { _ in
      column { SendProgress(isBodySent: false, removedCount: 0) }
    }
    let bar = 62 + Int(Space.topInset) + Int(Size.progressBar / 2)
    let track = try hex(isHighContrast ? .borderStrong : .border, snapshotCase)
    #expect(progress.hex(Int(Space.screenMargin) + 20, bar) == track)
    #expect(try progress.hex(201, bar) == hex(.textPrimary, snapshotCase))
  }

  /// 6.9 and 6.8: the rule stands on the side where the app's lines start.
  @Test(arguments: [false, true])
  func rulesStandOnTheLeadingEdge(isRightToLeft: Bool) throws {
    let snapshotCase = SnapshotCase(isRightToLeft: isRightToLeft)
    let shown = try picture(snapshotCase) { l10n in
      column(spacing: 0) {
        SourceQuote(
          Self.dateLine, label: l10n.text(.quoteFromLetter), form: .standalone)
        DeadlineBanner(.uncertain(sender: Self.explanation.sender!))
      }
    }
    let edges = [Int(Space.screenMargin) + 1, 402 - Int(Space.screenMargin) - 2]
    let quoteMiddle = 62 + Int(Space.topInset) + 34
    for (y, rule, fill) in [
      (quoteMiddle, ColorToken.quoteRule, ColorToken.quoteBg),
      (quoteMiddle + 100, .uncertainAccent, .uncertainBg),
    ] {
      let expected = isRightToLeft ? [fill, rule] : [rule, fill]
      for (x, token) in zip(edges, expected) {
        #expect(try shown.rows(of: hex(token, snapshotCase), x: x).contains(y), "\(token)")
      }
    }
  }

  /// 6.10: with Increase Contrast a badge gets an edge.
  @Test(arguments: [false, true])
  func increaseContrastGivesBadgesAnEdge(isDark: Bool) throws {
    for (kind, fill, edge) in [
      (ConfidenceBadge.Kind.checkThis, ColorToken.uncertainBg, ColorToken.uncertainAccent),
      (.notSure, .chipBg, .chipBorder),
    ] {
      for isHighContrast in [false, true] {
        let snapshotCase = SnapshotCase(isDark: isDark, isHighContrast: isHighContrast)
        let badge = try picture(snapshotCase) { _ in column { ConfidenceBadge(kind) } }
        // The edge can lie between two rows of pixels, so its colour is not whole in either.
        let top = badge.hex(Int(Space.screenMargin) + 40, 62 + Int(Space.topInset))
        let toEdge = try distance(top, hex(edge, snapshotCase))
        let toFill = try distance(top, hex(fill, snapshotCase))
        #expect((toEdge < toFill) == isHighContrast, "\(kind), \(isHighContrast): \(top)")
      }
    }
  }

  /// How far two colours are from each other, over all three channels.
  private func distance(_ one: String, _ other: String) -> Int {
    let (one, other) = (Int(one, radix: 16)!, Int(other, radix: 16)!)
    return [16, 8, 0].map { abs((one >> $0) & 0xFF - (other >> $0) & 0xFF) }.reduce(0, +)
  }

  /// How `token` is drawn with these settings.
  private func hex(_ token: ColorToken, _ snapshotCase: SnapshotCase) throws -> String {
    try picture(snapshotCase) { _ in Color(token).ignoresSafeArea() }.hex(200, 400)
  }

  /// 2.6.7: with Increase Contrast a tint gets an edge, and a Quiet Link its outline (6.3), also
  /// when Button Shapes is on.
  @Test(arguments: [false, true])
  func increaseContrastDrawsEdges(isDark: Bool) throws {
    let normal = SnapshotCase(isDark: isDark)
    var contrast = normal
    contrast.isHighContrast = true
    func edgeOfTint(_ snapshotCase: SnapshotCase) throws -> Bool {
      try picture(snapshotCase) { _ in
        Color.clear.controlSurface(Rectangle(), fill: .primaryTint).ignoresSafeArea()
      }.rows(of: hex(.primary, snapshotCase)).contains(0)
    }
    #expect(try !edgeOfTint(normal))
    #expect(try edgeOfTint(contrast))

    /// The top edge of a link, away from its round corners. Without an outline it is `bg`.
    func edgeOfLink(_ snapshotCase: SnapshotCase, buttonShapes: Bool = false) throws -> String {
      try picture(snapshotCase) { l10n in
        column { QuietLink(l10n.text(.unreadCant)) {} }
          // What `accessibilityShowBorders` reads. That one cannot be set.
          .environment(\._accessibilityShowButtonShapes, buttonShapes)
      }.hex(100, 62 + Int(Space.topInset))
    }
    #expect(try edgeOfLink(normal) == hex(.bg, normal))
    #expect(try edgeOfLink(contrast) != hex(.bg, contrast))
    #expect(try edgeOfLink(normal, buttonShapes: true) != hex(.bg, normal))
  }

  /// 5.2: a destructive button carries the trash, whatever symbol it is given.
  @Test func destructiveButtonAlwaysShowsTrash() throws {
    func button(_ symbol: Symbol, _ role: SecondaryButton.Role) throws -> Picture {
      try picture(SnapshotCase()) { l10n in
        column { SecondaryButton(l10n.text(.resultDelete), symbol: symbol, role: role) {} }
      }
    }
    #expect(
      try button(.xmark, .destructive).mismatch(with: button(.trash, .destructive)) == nil)
    #expect(try button(.xmark, .normal).mismatch(with: button(.trash, .normal)) != nil)
  }

  /// An `if` that shows nothing is the same as no buttons: no empty strip.
  @Test(arguments: [false, true])
  func noButtonsLeaveNoStrip(isAX5: Bool) throws {
    func screen(@ViewBuilder _ buttons: @escaping () -> some View) throws -> Picture {
      try picture(SnapshotCase(isAX5: isAX5)) { _ in
        ScreenScaffold(title: nil, back: nil) {
          Color(.primary).frame(height: 1000)
        } buttons: {
          buttons()
        }
      }
    }
    let isShown = false
    let conditional = try screen { if isShown { PrimaryButton("", symbol: .checkmark) {} } }
    #expect(try conditional.mismatch(with: screen { EmptyView() }) == nil)
  }

  /// SwiftUI must not fade a disabled button: the text on it stays readable (6.1).
  @Test(arguments: [false, true])
  func disabledButtonsHaveTheirOwnColours(isDark: Bool) throws {
    let snapshotCase = SnapshotCase(isDark: isDark)
    let buttons = try picture(snapshotCase) { l10n in
      column {
        PrimaryButton(l10n.text(.multipageDone), symbol: .checkmarkCircle, isEnabled: false) {}
        SecondaryButton(l10n.text(.multipageAdd), symbol: .docBadgePlus) {}.disabled(true)
      }
    }
    let first = 62 + Int(Space.topInset + Size.button / 2)
    for y in [first, first + Int(Size.button + Space.buttonGap)] {
      #expect(try buttons.hex(40, y) == hex(.disabledBg, snapshotCase))
    }
  }

  /// 5.3, for the symbols whose two directions can be told apart.
  @Test(arguments: [
    Symbol.chevronForward, .chevronBackward, .arrowUpForwardSquare, .paperplane, .textQuote,
    .docText, .docTextMagnifyingglass, .docViewfinder, .docOnDoc, .docBadgePlus,
  ])
  func symbolsWithADirectionMirror(symbol: Symbol) throws {
    #expect(try mirrors(symbol))
  }

  @Test(arguments: [
    Symbol.checkmark, .checkmarkCircle, .xmark, .questionmarkCircle, .arrowCounterclockwise,
    .phoneFill, .trash, .clockArrowCirclepath, .sparkles,
  ])
  func symbolsOfAnObjectDoNotMirror(symbol: Symbol) throws {
    #expect(try !mirrors(symbol))
  }

  private func mirrors(_ symbol: Symbol) throws -> Bool {
    func draw(isRightToLeft: Bool) throws -> Picture {
      try picture(SnapshotCase(isRightToLeft: isRightToLeft)) { _ in
        SymbolImage(symbol: symbol, style: .title1).foregroundStyle(Color(.textPrimary))
      }
    }
    return try draw(isRightToLeft: true).mismatch(with: draw(isRightToLeft: false)) != nil
  }
}
