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
    var result: [RedactedSegment] = []
    var rest = Substring(text.value)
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

/// Redacted text with each removal drawn as a chip. The chip label is supplied
/// by the app in the UI language; this package holds no user-facing copy.
public struct RedactionChipText: View {
  private let segments: [RedactedSegment]
  private let chipLabel: String

  public init(_ text: RedactedText, chipLabel: String) {
    self.segments = RedactedSegments.segments(of: text)
    self.chipLabel = chipLabel
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
        switch segment {
        case .text(let string):
          Text(verbatim: string)
            .textSelection(.disabled)
        case .chip:
          Text(verbatim: chipLabel)
            .font(.footnote)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color(.tertiarySystemFill)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(chipLabel)
        }
      }
    }
  }
}
