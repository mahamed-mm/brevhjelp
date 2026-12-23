import SwiftUI

/// The start screen (screens.md 2.3): why the camera is needed, and the word to tap in the
/// system's question.
struct CameraPrimerView: View {
  let model: AppModel
  /// The word on the system's button, or nil when it cannot be known (R9).
  var allowWord: String? = SystemWords.cameraAllow()

  var body: some View {
    ScreenScaffold(title: nil, back: nil) {
      CameraPrimerPage(model: model, allowWord: allowWord)
    } buttons: {
      CameraPrimerButtons(model: model)
    }
  }
}

/// The app's name and the links, the hint with the system's word, the picture and the sentence.
///
/// The hint stands above the sentence, in the upper third: the system's question covers the
/// middle of the screen (P90). VoiceOver reads the sentence first all the same: the sort
/// priorities here and in the top bar put the name first, then the sentence, the hint and, after
/// the buttons, the links.
struct CameraPrimerPage: View {
  let model: AppModel
  let allowWord: String?

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    CameraPrimerTopBar(model: model)
    if model.cameraStatus == .notDetermined, let allowWord {
      CameraPrimerHint(word: allowWord)
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(1)
    }
    if !dynamicTypeSize.isAccessibilitySize { Viewfinder() }
    VStack(alignment: .leading, spacing: Space.s3) {
      SentenceHeading(l10n.text(.primerSentence))
        .neverCut()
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
    .animation(.easeInOut(duration: Motion.fade), value: model.cameraWasTurnedOn)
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
      if model.settings.historyEnabled {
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

/// "Your phone will ask you. Tap …", with the system's word drawn as a button. The word is in the
/// phone's language, whatever the app's is.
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
        .foregroundStyle(Color(.primary))
        .neverCut()
        .padding(.horizontal, Space.s3)
        .padding(.vertical, Space.s1)
        .controlSurface(
          RoundedRectangle(cornerRadius: Radius.chip), fill: .surface, edge: .borderStrong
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
    spoken.languageIdentifier = l10n.language.locale.identifier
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
  var body: some View {
    RoundedRectangle(cornerRadius: Radius.card)
      .strokeBorder(
        Color(.borderStrong), style: StrokeStyle(lineWidth: Size.ring, dash: [Space.s3, Space.s2])
      )
      .frame(width: Size.row + Size.row + Space.s12, height: Size.row + Size.row)
      .accessibilityHidden(true)
  }
}

struct CameraPrimerButtons: View {
  let model: AppModel

  @Environment(LocalizationController.self) private var l10n
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    PrimaryButton(l10n.text(.primerCta), symbol: .docViewfinder, action: model.startScan)
      .identified(by: .primerCta)
    // Only before the system has asked: after that there is nothing to decline.
    if model.cameraStatus == .notDetermined {
      SecondaryButton(l10n.text(.primerNotNow), symbol: .chevronBackward) {}
        .identified(by: .primerNotNow)
    }
    if dynamicTypeSize.stacksSymbols {
      CameraPrimerLinks(model: model, isStacked: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
