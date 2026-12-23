import LetterSchema
import SwiftUI

/// "Who sent the letter?" and then the sender's official website, from our own list and never from
/// the letter (screens.md 2.11). It is a sheet of its own, for Error Unreadable and Result Low
/// Confidence. Who was picked is known here only: it is not kept, sent or counted.
struct SenderPickerView: View {
  /// Called for each tap on the website.
  let onContact: () -> Void
  /// Closes this sheet and nothing else.
  let onClose: () -> Void

  @State private var picked: SenderPage.Sender?

  init(onContact: @escaping () -> Void, onClose: @escaping () -> Void) {
    self.onContact = onContact
    self.onClose = onClose
  }

  var body: some View {
    ScrollViewReader { page in
      FittedSheet {
        SenderPage(picked: $picked, onContact: onContact, onClose: onClose).id(Self.page)
      }
      // The list may have been scrolled. VoiceOver starts at the title as well.
      .onChange(of: picked) {
        page.scrollTo(Self.page, anchor: .top)
        AccessibilityNotification.ScreenChanged().post()
      }
    }
  }

  /// Marks the page, to scroll to its start.
  private static let page = 0
}

/// What the sheet shows: the list, or what we know of the sender that was picked.
struct SenderPage: View {
  /// The rows of the list, in its order.
  enum Sender: CaseIterable {
    case nav, skatteetaten, udi, helfo, kommune, bank, unknown

    var name: L10nKey {
      switch self {
      case .nav: .pickerNav
      case .skatteetaten: .pickerSkatt
      case .udi: .pickerUdi
      case .helfo: .pickerHelfo
      case .kommune: .pickerKommune
      case .bank: .pickerBank
      case .unknown: .pickerUnknown
      }
    }

    /// As in our list, `Allowlist`.
    var key: SenderKey {
      switch self {
      case .nav: .nav
      case .skatteetaten: .skatteetaten
      case .udi: .udi
      case .helfo: .helfo
      case .kommune: .kommune
      case .bank: .bank
      case .unknown: .annet
      }
    }
  }

  @Binding var picked: Sender?
  let onContact: () -> Void
  let onClose: () -> Void

  @Environment(LocalizationController.self) private var l10n

  var body: some View {
    let title = picked?.name ?? .pickerHeading
    VStack(alignment: .leading, spacing: Space.blockGap) {
      SheetHeader(
        l10n.text(title), titleKey: title, closeTitle: l10n.text(.sheetClose),
        closeKey: .sheetClose, onClose: onClose)
      if let picked { contact(picked) } else { list }
    }
  }

  @ViewBuilder private var list: some View {
    paragraph(.pickerHint, .textSecondary)
    VStack(spacing: Space.s2) {
      ForEach(Sender.allCases, id: \.self) { sender in
        // The offices have Norwegian names in every language.
        let isOffice = Allowlist.domain(for: sender.key) != nil
        OptionRow(
          l10n.text(sender.name), languageTag: isOffice ? "nb" : nil, state: .navigates
        ) {
          picked = sender
        }
        .identified(by: sender.name)
      }
    }
  }

  /// `Allowlist.mainPhone(for:)` has no number yet (Q18). With the first one this page gets a call
  /// button and `picker.provenance`; until then it has neither (R5).
  @ViewBuilder private func contact(_ sender: Sender) -> some View {
    if let domain = Allowlist.domain(for: sender.key) {
      LinkRow(domain: domain, isPrimary: true, onOpen: onContact)
    } else {
      paragraph(.pickerFallback, .textPrimary)
    }
    SecondaryButton(l10n.text(.pickerBack), symbol: .chevronBackward) { picked = nil }
      .identified(by: .pickerBack)
  }

  private func paragraph(_ key: L10nKey, _ color: ColorToken) -> some View {
    Text(verbatim: l10n.text(key))
      .typeStyle(.paragraph)
      .foregroundStyle(Color(color))
      .frame(maxWidth: .infinity, alignment: .leading)
      .neverCut()
      .identified(by: key)
  }
}
