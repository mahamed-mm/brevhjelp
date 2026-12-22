import SwiftUI

/// The language of the app's own text. It is chosen in the app and does not follow the phone.
enum AppLanguage: String, CaseIterable, Codable, Sendable {
  case so, nb, en

  /// English is British: the approved copy writes "23 January 2027" (R12).
  var locale: Locale { Locale(identifier: self == .en ? "en_GB" : rawValue) }

  var layoutDirection: LayoutDirection {
    Locale.Language(identifier: rawValue).characterDirection == .rightToLeft
      ? .rightToLeft : .leftToRight
  }

  /// The language's name in itself.
  var endonym: L10nKey {
    switch self {
    case .so: .langOptionSo
    case .nb: .langOptionNb
    case .en: .langOptionEn
    }
  }

  /// This language's compiled strings.
  var bundle: Bundle? {
    Bundle.main.path(forResource: rawValue, ofType: "lproj").flatMap(Bundle.init(path:))
  }
}
