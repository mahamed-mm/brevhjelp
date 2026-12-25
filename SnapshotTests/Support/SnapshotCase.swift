@testable import Brevhjelp

/// How many pictures a state gets (design/snapshot-coverage.md).
enum Tier {
  /// 9: the three looks below in every language.
  case matrix
  /// 3: Somali light, Somali dark, Somali light at the largest text size. Dark at the largest
  /// size is not drawn: its colours are in the second picture and its layout in the third.
  case somali
  /// 1: Somali light at the default size, with the layout forced right-to-left or with
  /// Increase Contrast.
  case single(rtl: Bool, contrast: Bool)

  var cases: [SnapshotCase] {
    switch self {
    case .matrix:
      AppLanguage.allCases.flatMap(Self.looks)
    case .somali:
      Self.looks(.so)
    case .single(let rtl, let contrast):
      [SnapshotCase(isRightToLeft: rtl, isHighContrast: contrast)]
    }
  }

  private static func looks(_ language: AppLanguage) -> [SnapshotCase] {
    [
      SnapshotCase(language: language), SnapshotCase(language: language, isDark: true),
      SnapshotCase(language: language, isAX5: true),
    ]
  }
}

/// The settings one picture is taken with.
struct SnapshotCase: Hashable {
  var language = AppLanguage.so
  var isDark = false
  var isAX5 = false
  var isRightToLeft = false
  var isHighContrast = false

  /// Direction and contrast are not in the name: their state ids say it.
  var fileName: String {
    "\(language.rawValue)-\(isDark ? "dark" : "light")-\(isAX5 ? "ax5" : "default").png"
  }
}
