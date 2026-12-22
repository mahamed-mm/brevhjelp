import Foundation

/// A call to a number as the letter prints it.
enum PhoneLink {
  /// Digits may be grouped by these. A dot may not: "12.12.2026" is a date.
  private static let grouping: Set<Character> = [" ", "\u{A0}", "\u{202F}", "(", ")", "-"]

  /// The `tel:` address for a number of 5 to 12 digits with at most one `+`, in front. Anything
  /// else gives nil, and then there is no call button: a letter cannot make the phone dial a
  /// service code or an extension.
  static func url(for printed: String) -> URL? {
    let number = String(printed.filter { !grouping.contains($0) })
    guard number.wholeMatch(of: /\+?[0-9]{5,12}/) != nil else { return nil }
    return URL(string: "tel:" + number)
  }
}
