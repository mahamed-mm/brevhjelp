import Redaction
import SwiftUI

/// One piece of redacted text: plain text, or the place where an ID number
/// was removed.
public enum RedactedSegment: Equatable, Sendable {
  case text(String)
  case chip
}

public enum RedactedSegments {
  /// Splits on `RedactedText.token`. Empty text pieces are not produced.
  public static func segments(of text: RedactedText) -> [RedactedSegment] {
    segments(ofDisplayText: text.value)
  }

  /// The same for redacted text that is already a string: saved letter text, or one paragraph.
  public static func segments(ofDisplayText text: String) -> [RedactedSegment] {
    var result: [RedactedSegment] = []
    var rest = Substring(text)
    while let range = rest.range(of: RedactedText.token) {
      let before = rest[..<range.lowerBound]
      if !before.isEmpty { result.append(.text(String(before))) }
      result.append(.chip)
      rest = rest[range.upperBound...]
    }
    if !rest.isEmpty { result.append(.text(String(rest))) }
    return result
  }
}

/// Redacted text with each removal drawn as a plain chip, for the test apps. The chip label is
/// supplied by the app in the UI language; this package holds no user-facing copy.
public struct RedactionChipText: View {
  private let segments: [RedactedSegment]
  private let chipLabel: String

  public init(_ text: RedactedText, chipLabel: String) {
    self.segments = RedactedSegments.segments(of: text)
    self.chipLabel = chipLabel
  }

  public var body: some View {
    RedactedParagraph(segments, language: nil, chipLabel: chipLabel, chipLanguage: nil) {
      Text(verbatim: chipLabel)
        .font(.footnote)
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(Capsule().fill(Color(.tertiarySystemFill)))
    }
  }
}
