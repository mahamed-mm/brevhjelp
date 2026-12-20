import SwiftUI

/// S7: V-J. A Somali sentence from the catalog followed by a Norwegian quote whose run carries
/// `languageIdentifier = "nb"`. Listen with VoiceOver on a device.
struct VoiceOverLanguageSpike: View {
  private var combined: AttributedString {
    let somaliBundle =
      Bundle.main.path(forResource: "so", ofType: "lproj").flatMap { Bundle(path: $0) } ?? .main
    var somali = AttributedString(
      somaliBundle.localizedString(forKey: "deadline.label", value: "MISSING", table: "Localizable")
    )
    somali.languageIdentifier = "so"
    var quote = AttributedString(
      " \u{201C}Klagefristen er 6 uker fra datoen på dette brevet.\u{201D}")
    quote.languageIdentifier = "nb"
    return somali + quote
  }

  var body: some View {
    Form {
      Section("Somali sentence + Norwegian quote (run tagged nb)") {
        Text(combined)
      }
      Section {
        Text(
          "Turn VoiceOver on, focus the text above and listen: is the quote read with Norwegian pronunciation?"
        )
        .font(.footnote)
      }
    }
    .navigationTitle("S7 VoiceOver language")
  }
}
