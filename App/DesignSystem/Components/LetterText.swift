import DocumentText
import PrivacyUI
import SwiftUI

/// The letter's text as we read it: every paragraph, a chip in the place of every ID number, and
/// a marker between the pages (design-system 6.13 to 6.15). Nothing is added, left out or
/// shortened, and nothing can be selected or copied (P57).
struct LetterText: View {
  private let blocks: [Block]
  private let chipLabel: String
  private let pageLabel: (Int) -> String

  /// `text` is redacted: one page, or several joined by `PageMarker`. `chipLabel` and `pageLabel`
  /// ("Page 2") are in the app's language.
  init(text: String, chipLabel: String, pageLabel: @escaping (Int) -> String) {
    self.blocks = Block.blocks(of: text)
    self.chipLabel = chipLabel
    self.pageLabel = pageLabel
  }

  @Environment(LocalizationController.self) private var localization
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.layoutDirection) private var layoutDirection

  var body: some View {
    let panel = RoundedRectangle(cornerRadius: Radius.card)
    VStack(alignment: .leading, spacing: Space.s3) {
      SymbolLabel(text: localization.text(.originalHeading), symbol: .docText, style: .title3)
        .foregroundStyle(Color(.quoteText))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .identified(by: .originalHeading)
      VStack(alignment: .leading, spacing: dynamicTypeSize.paragraphGap) {
        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
          switch block {
          case .paragraph(let text): paragraph(text)
          case .page(let number): marker(number)
          }
        }
      }
      // The letter is Norwegian, also in an app that runs from right to left.
      .environment(\.layoutDirection, .leftToRight)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .neverCut()
    .padding(Space.cardPadding)
    .background(Color(.quoteBg), in: panel)
    .overlay { panel.strokeBorder(Color(.borderStrong), lineWidth: Size.edge) }
  }

  private func paragraph(_ text: String) -> some View {
    RedactedParagraph(
      RedactedSegments.segments(ofDisplayText: text), language: "nb", chipLabel: chipLabel,
      chipLanguage: nil, chipLineSpacing: Space.chipLine
    ) {
      SymbolLabel(text: chipLabel, symbol: .lockFill, style: .headline, gap: Space.s1)
        .foregroundStyle(Color(.chipText))
        .chipPaper(fill: .chipBg, edge: .chipBorder)
    }
    .typeStyle(.paragraph)
    .foregroundStyle(Color(.quoteText))
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func marker(_ page: Int) -> some View {
    HStack(spacing: Space.s3) {
      if !dynamicTypeSize.stacksSymbols { hairline }
      Text(verbatim: pageLabel(page))
        .typeStyle(.headline)
        .foregroundStyle(Color(.quoteLabel))
        .multilineTextAlignment(.center)
        .environment(\.layoutDirection, layoutDirection)
        .layoutPriority(1)
      if !dynamicTypeSize.stacksSymbols { hairline }
    }
    .frame(maxWidth: .infinity)
  }

  private var hairline: some View {
    Color(.borderStrong).frame(height: Size.edge).accessibilityHidden(true)
  }

  enum Block: Equatable {
    /// The lines between two empty ones, as they stand in the letter.
    case paragraph(String)
    /// This page starts here.
    case page(Int)

    static func blocks(of text: String) -> [Block] {
      var blocks: [Block] = []
      var lines: [Substring] = []
      var page = 1
      func endParagraph() {
        if !lines.isEmpty { blocks.append(.paragraph(lines.joined(separator: "\n"))) }
        lines = []
      }
      for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
        if line == PageMarker.literal(page: page + 1) {
          endParagraph()
          page += 1
          blocks.append(.page(page))
        } else if line.allSatisfy(\.isWhitespace) {
          endParagraph()
        } else {
          lines.append(line)
        }
      }
      endParagraph()
      return blocks
    }
  }
}
