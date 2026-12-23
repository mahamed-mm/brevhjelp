import SwiftUI

/// "This is what will be sent": the text of the request's own body, and the only button that starts
/// a send (screens.md 2.7).
struct RedactionPreviewView: View {
  let model: AppModel

  @State private var press = SendPress()

  var body: some View {
    RedactionPreviewPage(
      letter: letter, canSend: model.session?.step == .redaction && !press.isWaiting,
      onSend: { press.send(model, from: .redaction) }, onBack: { model.back(from: .redaction) })
  }

  private var letter: RedactionPreviewPage.Letter? {
    guard let letter = model.session?.letter, let text = letter.request.sentText else { return nil }
    return RedactionPreviewPage.Letter(
      text: text, removedCount: letter.removedCount, wasTruncated: letter.wasTruncated)
  }
}

/// The screen. Without a `letter` it is blank, and nothing can be sent.
struct RedactionPreviewPage: View {
  struct Letter {
    /// Exactly as it is sent, with the removal marks and the page markers.
    let text: String
    let removedCount: Int
    /// The end of the letter was left out.
    let wasTruncated: Bool
  }

  let letter: Letter?
  let canSend: Bool
  let onSend: () -> Void
  let onBack: () -> Void

  @AccessibilityFocusState private var isSendFocused: Bool
  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  @Environment(\.moveVoiceOver) private var moveVoiceOver

  var body: some View {
    ScrollViewReader { page in
      ScreenScaffold(title: nil, back: onBack) {
        if let letter {
          RedactionPreviewContent(
            letter: letter, canSend: canSend, isSendFocused: $isSendFocused,
            onJump: { jump(in: page) }, onSend: onSend, onBack: onBack)
        }
      } buttons: {
        // Send stands after the text it sends. A bar over the text would hide a part of it.
      }
    }
  }

  private func jump(in page: ScrollViewProxy) {
    withAnimation(reducesMotion ? nil : .default) {
      page.scrollTo(RedactionPreviewContent.sendID, anchor: .center)
    }
    moveVoiceOver($isSendFocused)
  }
}

/// What scrolls: all of it.
struct RedactionPreviewContent: View {
  static let sendID = L10nKey.redactCta

  let letter: RedactionPreviewPage.Letter
  let canSend: Bool
  let isSendFocused: AccessibilityFocusState<Bool>.Binding
  let onJump: () -> Void
  let onSend: () -> Void
  let onBack: () -> Void

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    VStack(alignment: .leading, spacing: Space.blockGap) {
      SentenceHeading(l10n.text(.redactHeading)).identified(by: .redactHeading)
      SymbolLabel(text: count.text, symbol: .lockShield, style: .paragraph)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityElement(children: .combine)
        .identified(by: count.key)
      // This high, so that it is on the first screen also at AX5.
      SecondaryButton(l10n.text(.redactJump), symbol: .arrowDownToLine, action: onJump)
        .identified(by: .redactJump)
      VStack(spacing: 0) {
        IconRow(symbol: .iphone, text: l10n.text(.redactStays)).identified(by: .redactStays)
        IconRow(symbol: .paperplane, text: l10n.text(.redactSent)).identified(by: .redactSent)
      }
      // Also where a number was removed, whatever its key says: the chip alone could suggest that
      // everything personal is gone.
      sentence(.redactReminderNone, .textSecondary)
      if letter.wasTruncated { sentence(.multipageSoftcap, .textPrimary) }
      LetterText(
        text: letter.text, chipLabel: l10n.text(.redactChip),
        pageLabel: { l10n.text(.pageMarker, String($0)) })
      // `redact.sensitive_note` has its place here, and no words before the DPIA asks for them.
      VStack(spacing: Space.buttonGap) {
        PrimaryButton(
          l10n.text(.redactCta), symbol: .paperplane, isEnabled: canSend, action: onSend
        )
        .accessibilityHint(Text(verbatim: l10n.text(.a11yHintSend)))
        .accessibilityFocused(isSendFocused)
        .identified(by: .redactCta)
        .id(Self.sendID)
        SecondaryButton(l10n.text(.redactBack), symbol: .chevronBackward, action: onBack)
          .identified(by: .redactBack)
      }
    }
    .neverCut()
  }

  private var count: (key: L10nKey, text: String) {
    letter.removedCount > 0
      ? (.redactCountSome, l10n.text(.redactCountSome, letter.removedCount))
      : (.redactCountNone, l10n.text(.redactCountNone))
  }

  private func sentence(_ key: L10nKey, _ color: ColorToken) -> some View {
    Text(verbatim: l10n.text(key))
      .typeStyle(.paragraph)
      .foregroundStyle(Color(color))
      .identified(by: key)
  }
}
