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
        SheetHeader(l10n.text(.aisheetHeading), closeTitle: l10n.text(.sheetClose)) {}
        SheetHeader(l10n.text(.hsheetHeading), closeTitle: l10n.text(.sheetClose)) {}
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

  // MARK: Pixels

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
