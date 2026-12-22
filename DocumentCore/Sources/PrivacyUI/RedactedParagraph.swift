import SwiftUI

/// One paragraph of a letter, with a chip in the text wherever an ID number was removed.
///
/// The app supplies the chip, its words and the languages: this package has no copy, colour or
/// font of its own. The text takes the font, the colour and the line spacing around it, and runs
/// from left to right in every layout, because the letters do.
///
/// VoiceOver meets one element, with the chip's words in the place of the number. A stop of its
/// own for each chip would cut the sentence in pieces.
public struct RedactedParagraph<Chip: View>: View {
  private let segments: [RedactedSegment]
  private let language: String?
  private let chipLabel: String
  private let chipLanguage: String?
  private let chipLineSpacing: CGFloat
  private let chip: Chip

  /// `language` is the letter's and `chipLanguage` that of `chipLabel`, as "nb"; without one the
  /// words are spoken in the language of the locale. `chipLineSpacing` is added above and below
  /// a line that holds a chip. `chip` shows `chipLabel` and wraps when it gets less width than
  /// it wants.
  public init(
    _ segments: [RedactedSegment], language: String?, chipLabel: String, chipLanguage: String?,
    chipLineSpacing: CGFloat = 0, @ViewBuilder chip: () -> Chip
  ) {
    self.segments = segments
    self.language = language
    self.chipLabel = chipLabel
    self.chipLanguage = chipLanguage
    self.chipLineSpacing = chipLineSpacing
    self.chip = chip()
  }

  @Environment(\.lineSpacing) private var lineSpacing
  @Environment(\.layoutDirection) private var layoutDirection

  public var body: some View {
    Group {
      if segments.contains(.chip) {
        // An attributed range can have neither an edge nor round corners, so each word and each
        // chip is a view.
        ParagraphFlow(lineSpacing: lineSpacing, chipLineSpacing: chipLineSpacing) {
          // Gives the layout the width of a space and the height of an empty line.
          Text(verbatim: "\u{A0}")
          ForEach(Array(FlowItem.items(of: segments).enumerated()), id: \.offset) { _, item in
            view(of: item)
              .layoutValue(key: FlowGapKey.self, value: item.gap)
          }
        }
        .textSelection(.disabled)
      } else {
        SensitiveText(segments.map(\.letterText).joined())
      }
    }
    .environment(\.layoutDirection, .leftToRight)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(spokenText))
  }

  @ViewBuilder private func view(of item: FlowItem) -> some View {
    switch item.content {
    case .word(let word):
      Text(verbatim: word)
    case .chip(let opening, let closing):
      HStack(alignment: .lastTextBaseline, spacing: 0) {
        // The marks first get what they need, and the chip what is left.
        if !opening.isEmpty { Text(verbatim: opening).fixedSize().layoutPriority(1) }
        chip.environment(\.layoutDirection, layoutDirection)
        if !closing.isEmpty { Text(verbatim: closing).fixedSize().layoutPriority(1) }
      }
      .layoutValue(key: FlowIsChipKey.self, value: true)
    }
  }

  private var spokenText: AttributedString {
    var spoken = AttributedString()
    var last: Character?
    func append(_ string: String, in language: String?) {
      // The chip's words must not grow together with those beside it.
      let touches =
        last.map { $0.isLetter || $0.isNumber } == true
        && string.first.map { $0.isLetter || $0.isNumber } == true
      var part = AttributedString(touches ? " " + string : string)
      part.languageIdentifier = language
      spoken += part
      last = string.last ?? last
    }
    for segment in segments {
      switch segment {
      case .text(let string): append(string, in: language)
      case .chip: append(chipLabel, in: chipLanguage)
      }
    }
    return spoken
  }
}

extension RedactedSegment {
  fileprivate var letterText: String {
    switch self {
    case .text(let string): string
    case .chip: ""
    }
  }
}
