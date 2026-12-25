import SwiftUI

/// The start screen (screens.md 2.3): why the camera is needed, and the word to tap in the
/// system's question.
struct CameraPrimerView: View {
  let model: AppModel
  /// The word on the system's button, or nil when it cannot be known (R9).
  var allowWord: String? = SystemWords.cameraAllow()

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  /// Where the top bar ends and the pinned buttons begin, on the screen. Zero until known.
  @State private var barBottom: CGFloat = 0
  @State private var buttonsTop: CGFloat = 0

  /// The height the page has between the two, without scrolling.
  private var room: CGFloat? {
    guard barBottom > 0, buttonsTop > 0 else { return nil }
    return buttonsTop - Space.s3 - barBottom - Space.topInset
  }

  var body: some View {
    ScreenScaffold(title: nil, back: nil) {
      CameraPrimerPage(model: model, allowWord: allowWord, room: room)
    } buttons: {
      CameraPrimerButtons(model: model) { buttonsTop = $0 }
    }
    // One element, so that VoiceOver meets all of it between the name and the links of the bar,
    // which the sort priorities put first and last (P134).
    .accessibilityElement(children: .contain)
    .safeAreaInset(edge: .top, spacing: 0) {
      // At accessibility sizes the bar scrolls with the page.
      if !dynamicTypeSize.isAccessibilitySize {
        CameraPrimerTopBar(model: model)
          .frame(maxWidth: Size.paragraphMax, alignment: .leading)
          .padding(.horizontal, Space.screenMargin)
          .padding(.top, Space.topInset)
          .frame(maxWidth: .infinity)
          .background(Color(.bg))
          .onGeometryChange(for: CGFloat.self) {
            $0.frame(in: .global).maxY
          } action: {
            barBottom = $0
          }
      }
    }
  }
}

/// The hint with the system's word, the picture and the sentence; at accessibility sizes the
/// name and the links too, which otherwise stand in a bar above the scrolling page.
///
/// The hint stands above the sentence, in the upper third: the system's question covers the
/// middle of the screen (P90). VoiceOver reads the sentence first all the same: the sort
/// priorities put the name first, then the sentence and the hint, and the links after the buttons.
struct CameraPrimerPage: View {
  let model: AppModel
  let allowWord: String?
  /// What the screen has for the page without scrolling, or nil when that does not matter.
  var room: CGFloat?

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var hintHeight: CGFloat = 0
  @State private var sentenceHeight: CGFloat = 0

  private var hintWord: String? {
    model.cameraStatus == .notDetermined ? allowWord : nil
  }

  /// The picture gives way where the sentence would not fit above the buttons (P136).
  private var showsViewfinder: Bool {
    if dynamicTypeSize.isAccessibilitySize { return false }
    guard let room, sentenceHeight > 0 else { return true }
    let hint = hintWord == nil ? 0 : hintHeight + Space.blockGap
    return hint + Viewfinder.height + Space.blockGap + sentenceHeight <= room
  }

  var body: some View {
    if dynamicTypeSize.isAccessibilitySize { CameraPrimerTopBar(model: model) }
    if CameraPrimerStart.leadsThePage(model, dynamicTypeSize) { CameraPrimerStart(model: model) }
    if let hintWord {
      CameraPrimerHint(word: hintWord)
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(1)
        .onGeometryChange(for: CGFloat.self) {
          $0.size.height
        } action: {
          hintHeight = $0
        }
    }
    if showsViewfinder { Viewfinder() }
    VStack(alignment: .leading, spacing: Space.s3) {
      SentenceHeading(l10n.text(.primerSentence))
        .identified(by: .primerSentence)
      if model.cameraWasTurnedOn {
        SymbolLabel(
          text: l10n.text(.primerCameraOn), symbol: .checkmarkCircle, style: .body
        )
        .foregroundStyle(Color(.successText))
        .neverCut()
        .identified(by: .primerCameraOn)
        .transition(.opacity)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilitySortPriority(2)
    .animation(
      reduceMotion ? nil : .easeInOut(duration: Motion.fade), value: model.cameraWasTurnedOn
    )
    .onGeometryChange(for: CGFloat.self) {
      $0.size.height
    } action: {
      sentenceHeight = $0
    }
  }
}

/// The name at the leading edge and the links at the trailing one, on one line where they fit. At
/// AX1 and AX2 the links stand under the name; from AX3 they are below the buttons.
struct CameraPrimerTopBar: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    if dynamicTypeSize.stacksSymbols {
      name
    } else if dynamicTypeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: Space.s1) {
        name
        CameraPrimerLinks(model: model, isStacked: true)
          .accessibilitySortPriority(-1)
      }
    } else {
      ViewThatFits(in: .horizontal) {
        HStack {
          name
          Spacer(minLength: Space.s3)
          links(isStacked: false)
        }
        under(isStacked: false)
        under(isStacked: true)
      }
    }
  }

  private var name: some View {
    Text(verbatim: l10n.text(.primerAppName))
      .typeStyle(.title1)
      .foregroundStyle(Color(.textPrimary))
      .neverCut()
      .identified(by: .primerAppName)
      .accessibilityAddTraits(.isHeader)
      .accessibilitySortPriority(3)
  }

  private func under(isStacked: Bool) -> some View {
    VStack(alignment: .leading, spacing: Space.s1) {
      name.frame(maxWidth: .infinity, alignment: .leading)
      links(isStacked: isStacked).frame(maxWidth: .infinity, alignment: .trailing)
    }
  }

  private func links(isStacked: Bool) -> some View {
    CameraPrimerLinks(model: model, isStacked: isStacked)
      .accessibilitySortPriority(-1)
  }
}

struct CameraPrimerLinks: View {
  let model: AppModel
  let isStacked: Bool

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    let layout =
      isStacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s1))
      : AnyLayout(HStackLayout(spacing: Space.s2))
    layout {
      if model.history.isOn {
        QuietLink(l10n.text(.primerLinkHistory), symbol: .clockArrowCirclepath) {
          model.open(.history)
        }
        .identified(by: .primerLinkHistory)
      }
      QuietLink(l10n.text(.primerLinkSettings), symbol: .gearshape) { model.open(.settings) }
        .identified(by: .primerLinkSettings)
    }
    .accessibilityElement(children: .contain)
  }
}

/// "Your phone will ask you. Tap …", with the system's word in a chip, which does not look like a
/// button of ours (P195). The word is in the phone's language, whatever the app's is.
struct CameraPrimerHint: View {
  let word: String

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    let (before, after) = sentence
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
        lead(before)
        chip(after)
      }
      VStack(alignment: .leading, spacing: Space.s2) {
        lead(before)
        chip(after)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// The sentence around the word, in the app's language.
  private var sentence: (before: String, after: String) {
    let mark = "\u{FFFC}"
    let parts = l10n.text(.primerDialogHint, mark).components(separatedBy: mark)
    return (
      parts[0].trimmingCharacters(in: .whitespaces),
      parts.dropFirst().joined().trimmingCharacters(in: .whitespaces)
    )
  }

  private func lead(_ text: String) -> some View {
    Text(verbatim: text)
      .typeStyle(.paragraph)
      .foregroundStyle(Color(.textPrimary))
      .neverCut()
      .identified(by: .primerDialogHint)
  }

  private func chip(_ after: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 0) {
      Text(verbatim: word)
        .typeStyle(.headline)
        .foregroundStyle(Color(.chipText))
        .neverCut()
        .padding(.horizontal, Space.s3)
        .padding(.vertical, Space.s1)
        .controlSurface(
          RoundedRectangle(cornerRadius: Radius.chip), fill: .chipBg, edge: .chipBorder
        )
        .accessibilityLabel(Text(spoken))
        .identified(by: .primerA11yDialogWord)
      Text(verbatim: after)
        .typeStyle(.paragraph)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityHidden(true)
    }
  }

  /// "The word on the button will be: …", the word itself in the phone's language.
  private var spoken: AttributedString {
    var spoken = AttributedString(l10n.text(.primerA11yDialogWord, word))
    spoken.languageIdentifier = l10n.language.rawValue
    if let range = spoken.range(of: word, options: .backwards) {
      spoken[range].languageIdentifier = wordLanguage
    }
    return spoken
  }

  private var wordLanguage: String {
    word == SystemWords.cameraAllow(preferredLanguages: [AppLanguage.nb.rawValue])
      ? AppLanguage.nb.rawValue : AppLanguage.en.rawValue
  }
}

/// A dimmed outline of the camera's view: a picture only, there is no camera yet.
private struct Viewfinder: View {
  static let height = Size.row + Size.row

  var body: some View {
    RoundedRectangle(cornerRadius: Radius.card)
      .strokeBorder(
        Color(.borderStrong), style: StrokeStyle(lineWidth: Size.ring, dash: [Space.s3, Space.s2])
      )
      .frame(width: Self.height + Space.s12, height: Self.height)
      .accessibilityHidden(true)
  }
}

/// "Scan a letter".
struct CameraPrimerStart: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n

  /// At accessibility sizes, with the camera allowed, the button stands under the name, so that
  /// the first screen shows it (P191). The sort priorities keep VoiceOver's order.
  static func leadsThePage(_ model: AppModel, _ size: DynamicTypeSize) -> Bool {
    size.isAccessibilitySize && model.cameraStatus == .granted
  }

  var body: some View {
    PrimaryButton(l10n.text(.primerCta), symbol: .docViewfinder, action: model.startScan)
      .identified(by: .primerCta)
  }
}

struct CameraPrimerButtons: View {
  let model: AppModel
  /// Told where the first button begins on the screen, when the buttons are pinned.
  var onTop: (CGFloat) -> Void = { _ in }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    if !CameraPrimerStart.leadsThePage(model, dynamicTypeSize) {
      CameraPrimerStart(model: model)
        .onGeometryChange(for: CGFloat.self) {
          $0.frame(in: .global).minY
        } action: {
          // In the page it moves with the scroll, and nothing there needs to know.
          if !dynamicTypeSize.isAccessibilitySize { onTop($0) }
        }
    }
    if dynamicTypeSize.stacksSymbols {
      CameraPrimerLinks(model: model, isStacked: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
