@testable import Brevhjelp

/// How many pictures a state gets (design/snapshot-coverage.md).
enum Tier {
  /// 12: every language, light and dark, default and largest text size.
  case matrix
  /// 3: Somali light, Somali dark, Somali light at the largest text size.
  case somali
  /// 1: Somali light at the default size, with the layout forced right-to-left or with
  /// Increase Contrast.
  case single(rtl: Bool = false, contrast: Bool = false)

  var cases: [SnapshotCase] {
    switch self {
    case .matrix:
      AppLanguage.allCases.flatMap { language in
        [false, true].flatMap { isDark in
          [false, true].map { isAX5 in
            SnapshotCase(language: language, isDark: isDark, isAX5: isAX5)
          }
        }
      }
    case .somali:
      [SnapshotCase(), SnapshotCase(isDark: true), SnapshotCase(isAX5: true)]
    case .single(let rtl, let contrast):
      [SnapshotCase(isRightToLeft: rtl, isHighContrast: contrast)]
    }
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
