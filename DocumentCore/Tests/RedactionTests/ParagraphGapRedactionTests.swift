import CoreGraphics
import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// Finds every empty line, so it finds nothing in the text that rules must see.
private struct EmptyLines: RedactionRule {
  func ranges(in text: String) -> [Range<String.Index>] { text.ranges(of: "\n\n") }
}

/// Paragraphs are set apart after redaction, and that changes nothing else.
/// Privacy: outputs here may hold generated valid numbers. Booleans and counts only.
@Suite("Paragraph gaps and redaction")
struct ParagraphGapRedactionTests {
  private let token = RedactedText.token

  /// Lines from the top of the page down, evenly spaced but for a large gap before the lines in
  /// `paragraphs`.
  private func page(_ lines: [String], paragraphs: Set<Int>, number: Int = 1) -> RecognizedPage {
    var y: CGFloat = 0.95
    return RecognizedPage(
      number: number,
      lines: lines.enumerated().map { index, string in
        y -= paragraphs.contains(index) ? 0.05 : 0.025
        return TextLine(
          string: string, boundingBox: CGRect(x: 0.1, y: y, width: 0.8, height: 0.02),
          confidence: 1)
      })
  }

  /// Every line starts a paragraph: it stands higher on the page than the line before it.
  private func apart(_ lines: [String], number: Int = 1) -> RecognizedPage {
    RecognizedPage(
      number: number,
      lines: lines.enumerated().map { index, string in
        TextLine(
          string: string,
          boundingBox: CGRect(x: 0.1, y: 0.05 + 0.03 * Double(index), width: 0.8, height: 0.02),
          confidence: 1)
      })
  }

  private func redact(_ pages: RecognizedPage...) throws -> (
    text: RedactedText, report: RedactionReport
  ) {
    Redact.engine.redact(try RecognizedDocument(pages: pages))
  }

  @Test func redactionSeesTheTextWithoutEmptyLines() throws {
    // The label counts only on the line before. This number fails the checksum.
    let labelled = try redact(
      page(
        ["Vi viser til brevet.", "Fødselsnummer:", "010203 12345", "Du har rett til", "å klage."],
        paragraphs: [2]))
    #expect(
      labelled.text.value
        == "Vi viser til brevet.\nFødselsnummer:\n\n\(token)\nDu har rett til\nå klage.")
    #expect(labelled.report.count == 1)

    var rng = SystemRandomNumberGenerator()
    var split = 0
    var sixSeparators = 0
    for trial in 0..<25 {
      let kind = GeneratedIDNumbers.Kind.allCases[trial % 3]
      let number = ModeV.digitString(GeneratedIDNumbers.make(kind, using: &rng))
      let twoLines = try redact(
        page(
          ["Vi viser til brevet", "om \(number.prefix(6))", "\(number.suffix(5)) og", "vedtaket."],
          paragraphs: [2]))
      if twoLines.text.value == "Vi viser til brevet\nom \(token) og\nvedtaket.",
        twoLines.report.count == 1
      {
        split += 1
      }
      // `d d dd dd⏎dd dd d`: one separator more and it is no candidate.
      let d = Array(number).map(String.init)
      let upper = "\(d[0]) \(d[1]) \(d[2])\(d[3]) \(d[4])\(d[5])"
      let lower = "\(d[6])\(d[7]) \(d[8])\(d[9]) \(d[10])"
      let spaced = try redact(
        page(
          ["Vi viser til brevet", "om \(upper)", "\(lower) og", "vedtaket."], paragraphs: [2]))
      if spaced.text.value == "Vi viser til brevet\nom \(token) og\nvedtaket.",
        spaced.report.count == 1
      {
        sixSeparators += 1
      }
    }
    #expect(split == 25)
    #expect(sixSeparators == 25)

    // Whatever the rule: it never meets an empty line.
    let document = try RecognizedDocument(pages: [apart(["A", "B", "C"])])
    let result = RedactionEngine(rules: [EmptyLines()]).redact(document)
    #expect(result.text.value == "A\n\nB\n\nC")
    #expect(result.report.count == 0)
  }

  /// As the lines stand, and with every word on a line of its own.
  @Test func sameNumbersAreRemovedWithAndWithoutGaps() throws {
    var rng = SystemRandomNumberGenerator()
    var inputs = recallSet.map(\.text) + negativeControlSet.map(\.text)
    for recall in recallSet {
      for _ in 0..<5 {
        let filled = try #require(
          ModeV.substitute(recall.text, kinds: modeVKinds(recall), using: &rng))
        inputs.append(filled.text)
      }
    }
    var cases = 0
    var same = 0
    var removed = 0
    for input in inputs {
      let words = input.split(whereSeparator: { $0 == "\n" || $0 == " " }).map(String.init)
      for body in [input.split(separator: "\n").map(String.init), words] {
        let lines = ["Vi viser til brevet."] + body + ["Med vennlig hilsen"]
        let today = try redact(Redact.page(1, lines))
        let gapped = try redact(apart(lines))
        cases += 1
        removed += today.report.count
        // Everything that stays is the same, so what was removed is the same too.
        if gapped.text.value.contains("\n\n"),
          gapped.text.value.replacing("\n\n", with: "\n") == today.text.value,
          gapped.report.count == today.report.count, Redact.spansAreTokens(gapped)
        {
          same += 1
        }
      }
    }
    #expect(same == cases)
    #expect(removed > 300)
  }

  @Test func spansPointAtTokensAfterEmptyLines() throws {
    let first = apart([
      "Få svar på øya", "Fødselsnummer:", "010203 12345 og 311299 12499", "Fnr 450607", "10100",
      "Åse",
    ])
    let second = page(
      ["fnr 0102031234", "blåbær", "eple", "f.nr. 01020312345"], paragraphs: [3], number: 2)
    let result = try redact(first, second)
    #expect(
      result.text.value == """
        Få svar på øya

        Fødselsnummer:

        \(token) og \(token)

        Fnr \(token)

        Åse
        \(PageMarker.literal(page: 2))
        fnr \(token)
        blåbær
        eple

        f.nr. \(token)
        """)
    #expect(result.report.count == 5)
    #expect(Redact.spansAreTokens(result))
    #expect(result.report.spans == result.text.value.ranges(of: token))
  }

  @Test func noEmptyLineBesideAPageMarker() throws {
    let result = try redact(
      apart(["A", "B", "fnr 010203 12345"]), apart(["fnr 010203 12345", "C", "D"], number: 2),
      apart(["E", "F", "G"], number: 3))
    let two = PageMarker.literal(page: 2)
    let three = PageMarker.literal(page: 3)
    #expect(
      result.text.value
        == "A\n\nB\n\nfnr \(token)\n\(two)\nfnr \(token)\n\nC\n\nD\n\(three)\nE\n\nF\n\nG")
    #expect(PageMarker.pages(in: result.text.value) == [2, 3])
  }
}
