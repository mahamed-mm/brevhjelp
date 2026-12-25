import Foundation

/// Words that iOS shows on its own buttons, in the phone's language rather than the app's.
enum SystemWords {
  /// The word on the camera permission button, or nil when the phone's first language is
  /// neither English nor Norwegian bokmål: then it cannot be known (R9).
  static func cameraAllow(preferredLanguages: [String] = Locale.preferredLanguages) -> String? {
    let language: AppLanguage
    switch preferredLanguages.first?.split(separator: "-").first {
    case "en"?: language = .en
    case "nb"?, "no"?: language = .nb
    default: return nil
    }
    return language.bundle?.localizedString(
      forKey: "system.ios_allow_word", value: nil, table: nil)
  }
}
