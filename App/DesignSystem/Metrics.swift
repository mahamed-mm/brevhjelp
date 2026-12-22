import SwiftUI

/// The 4 pt spacing scale and the layout measures that use it (design-system 4.1).
/// Spacing does not scale with Dynamic Type.
enum Space {
  static let s1: CGFloat = 4
  static let s2: CGFloat = 8
  static let s3: CGFloat = 12
  static let s4: CGFloat = 16
  static let s5: CGFloat = 20
  static let s6: CGFloat = 24
  static let s8: CGFloat = 32
  static let s10: CGFloat = 40
  static let s12: CGFloat = 48

  static let screenMargin = s5
  static let topInset = s4
  static let blockGap = s6
  static let cardGap = s4
  static let cardPadding = s4
  static let iconText = s3
  static let buttonGap = s3
}

/// One radius per family (design-system 4.2).
enum Radius {
  static let card: CGFloat = 16
  static let control: CGFloat = 12
  static let chip: CGFloat = 8
}

/// Fixed sizes and minimum heights (design-system 4.3 unless noted).
enum Size {
  static let button: CGFloat = 56
  static let row: CGFloat = 56
  static let segment: CGFloat = 48
  static let quietLink: CGFloat = 44
  /// Sheet Close and Cancel: this wide and tall.
  static let closeControl: CGFloat = 44
  /// The round icon of an Icon Row (4.2), and how far it grows (6.5).
  static let iconCircle: CGFloat = 44
  static let iconCircleMax: CGFloat = 56
  /// 6.18; the inline form is on the Multi-page prompt.
  static let progressBar: CGFloat = 6
  static let inlineProgressBar: CGFloat = 4
  /// The leading rule of a Source Quote Block (6.9).
  static let quoteRule: CGFloat = 3
  /// The leading rule of the uncertain Deadline Banner (6.8).
  static let uncertainRule: CGFloat = 4
  static let thumbnail = CGSize(width: 72, height: 96)
  /// The widest a paragraph gets (3.2).
  static let paragraphMax: CGFloat = 560
}
