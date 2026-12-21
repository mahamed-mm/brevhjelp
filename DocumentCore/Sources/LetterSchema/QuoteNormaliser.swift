import Foundation

/// Quote normalisation, docs/ai-pipeline.md 7.1. Must produce the same bytes as
/// `evals/tools/normalise.py`; both run the shared vector files.
///
/// Order: NFC, remove invisible characters, collapse whitespace and trim,
/// unify quotes, unify dashes, case-fold.
public enum QuoteNormaliser {
  /// Soft hyphen, zero-width space, ZWNJ, ZWJ, BOM.
  private static let invisible: Set<Unicode.Scalar> = [
    "\u{00AD}", "\u{200B}", "\u{200C}", "\u{200D}", "\u{FEFF}",
  ]

  /// Space, tab, NBSP, narrow NBSP, LF, CR, FF, U+2028, U+2029.
  private static let whitespace: Set<Unicode.Scalar> = [
    " ", "\t", "\u{00A0}", "\u{202F}", "\n", "\r", "\u{000C}", "\u{2028}", "\u{2029}",
  ]

  private static let singleQuotes: Set<Unicode.Scalar> = [
    "\u{2018}", "\u{2019}", "\u{201A}", "\u{201B}", "\u{2032}", "\u{00B4}", "`",
  ]
  private static let doubleQuotes: Set<Unicode.Scalar> = [
    "\u{201C}", "\u{201D}", "\u{201E}", "\u{201F}", "\u{00AB}", "\u{00BB}", "\u{2033}",
  ]
  private static let dashes: Set<Unicode.Scalar> = [
    "\u{2013}", "\u{2014}", "\u{2012}", "\u{2212}", "\u{2015}",
  ]

  public static func normalise(_ s: String) -> String {
    // 1. NFC.
    let nfc = s.precomposedStringWithCanonicalMapping
    // 2 and 3. Remove invisible scalars, collapse whitespace runs, trim spaces.
    // Scalar-level work so "\r\n" is two whitespace scalars, as in the reference.
    var scalars = String.UnicodeScalarView()
    var inRun = false
    for scalar in nfc.unicodeScalars {
      if invisible.contains(scalar) { continue }
      if whitespace.contains(scalar) {
        if !inRun { scalars.append(" ") }
        inRun = true
      } else {
        inRun = false
        // 4 and 5. Quotes and dashes.
        if singleQuotes.contains(scalar) {
          scalars.append("'")
        } else if doubleQuotes.contains(scalar) {
          scalars.append("\"")
        } else if dashes.contains(scalar) {
          scalars.append("-")
        } else {
          scalars.append(scalar)
        }
      }
    }
    var out = Array(scalars)
    // After collapsing, at most one leading and one trailing space can exist.
    if out.first == " " { out.removeFirst() }
    if out.last == " " { out.removeLast() }
    var view = String.UnicodeScalarView()
    view.append(contentsOf: out)
    // 6. Case folding with Foundation's `.caseInsensitive` (decision R24).
    // Checked: the four fold vectors (sharp s, capital sharp s, final sigma,
    // Norwegian letters) and spot checks of U+0130 and U+FB01 against Python
    // casefold(). Known divergence from Python on 181 scalars: Cherokee
    // U+13A0-13F5, U+13F8-13FD, U+AB70-ABBF and Cyrillic extended-C
    // U+1C80-1C88 (see docs/decisions.md). No hand-written table is used.
    return String(view).folding(options: .caseInsensitive, locale: nil)
  }
}
