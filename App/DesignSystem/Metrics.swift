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
  /// Extra line spacing on lines that hold a Redaction Chip (6.13).
  static let chipLine: CGFloat = 2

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
  /// Card edges and separators (4.4).
  static let edge: CGFloat = 1
  /// The outline of a Secondary Button (6.2) and of the not-found Deadline Banner (6.8).
  static let outline: CGFloat = 1.5
  /// The selected ring (6.6) and the focus ring (6.1), and the focus ring's distance from
  /// the control's edge.
  static let ring: CGFloat = 2
  static let ringGap: CGFloat = 2
  static let button: CGFloat = 56
  static let row: CGFloat = 56
  static let segment: CGFloat = 48
  static let quietLink: CGFloat = 44
  /// Sheet Close and Cancel: this wide and tall on the screen.
  static let closeControl: CGFloat = 44
  /// What they are laid out at. A sheet that is not of full height is drawn at 0.96, and the
  /// figure above must be left of them.
  static let closeControlLaidOut: CGFloat = 48
  /// The Back button of a screen.
  static let backControl: CGFloat = 44
  /// The round icon of an Icon Row (4.2), and how far it grows (6.5).
  static let iconCircle: CGFloat = 44
  static let iconCircleMax: CGFloat = 56
  /// 6.18; the inline form is on the Multi-page prompt.
  static let progressBar: CGFloat = 6
  static let inlineProgressBar: CGFloat = 4
  /// How much of the bar its moving segment covers (6.18; the figure is the mockup's).
  static let progressSegment: CGFloat = 0.35
  /// The leading rule of a Source Quote Block (6.9).
  static let quoteRule: CGFloat = 3
  /// The leading rule of the uncertain Deadline Banner (6.8).
  static let uncertainRule: CGFloat = 4
  static let thumbnail = CGSize(width: 72, height: 96)
  /// The widest a paragraph gets (3.2).
  static let paragraphMax: CGFloat = 560
  /// The widest the sentence of an Empty State gets (6.22).
  static let emptyStateMax: CGFloat = 320
}

/// The soft shadow of sheets and the Error Card, in `textPrimary`; light appearance only
/// (design-system 4.4).
enum Elevation {
  /// 4.4's "8 pt blur" is a design tool's figure; SwiftUI's shadow radius is half of it.
  static let radius: CGFloat = 4
  /// Downwards: `y: offset`, `x: 0`.
  static let offset: CGFloat = 2
  static let opacity: Double = 0.12
}

/// The durations of our own (design-system 7).
enum Motion {
  /// The two fades.
  static let fade: TimeInterval = 0.15
  /// The segment of the progress bar, once across it (6.18; the figure is the mockup's).
  static let crossing: TimeInterval = 2.4
  /// The same with Reduce Motion.
  static let slowCrossing: TimeInterval = 4
}
