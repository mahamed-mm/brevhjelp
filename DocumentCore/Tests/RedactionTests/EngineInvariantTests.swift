import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// A rule that marks fixed character offsets, for testing the engine alone.
private struct FixedRanges: RedactionRule {
  let offsets: [Range<Int>]

  func ranges(in text: String) -> [Range<String.Index>] {
    offsets.map {
      text.index(
        text.startIndex, offsetBy: $0.lowerBound)..<text.index(
          text.startIndex, offsetBy: $0.upperBound)
    }
  }
}

@Suite("RedactionEngine invariants")
struct EngineInvariantTests {
  private let token = RedactedText.token

  /// Every committed input of these suites, as written.
  private var committedInputs: [String] {
    recallSet.map(\.text) + negativeControlSet.map(\.text)
  }

  /// The invariants of one redaction, as booleans only (inputs may hold generated numbers).
  private func invariantsHold(input: String) throws -> Bool {
    let result = try Redact.text(input)
    let output = result.text.value
    let again = try Redact.text(output)
    let rendered = "\(result.report)"
    let digitsInRendered = rendered.filter(\.isNumber)
    return Redact.noValidRun(in: output)
      && Redact.spansAreTokens(result)
      && !input.contains(token)
      && again.text.value == output
      && rendered == "RedactionReport(count: \(result.report.count))"
      && digitsInRendered == "\(result.report.count)"
  }

  @Test func invariants() throws {
    var held = 0
    for input in committedInputs {
      if try invariantsHold(input: input) { held += 1 }
    }
    #expect(held == committedInputs.count)

    var rng = SystemRandomNumberGenerator()
    var modeVHeld = 0
    var modeVRuns = 0
    for c in recallSet {
      for _ in 0..<5 {
        guard let s = ModeV.substitute(c.text, kinds: modeVKinds(c), using: &rng) else { continue }
        modeVRuns += 1
        if try invariantsHold(input: s.text) { modeVHeld += 1 }
      }
    }
    #expect(modeVRuns == recallSet.count * 5)
    #expect(modeVHeld == modeVRuns)

    // Shapes that a search for whole runs of 11 digits misses (rulings R16, R18, R21, P81, P84,
    // P98 to P105), so a regression of the rule to that fails the oracle here.
    var shapesHeld = 0
    var shapeRuns = 0
    for _ in 0..<5 {
      let n = ModeV.digitString(GeneratedIDNumbers.make(.fodselsnummer, using: &rng))
      let spaced = "\(n.prefix(6)) \(n.suffix(5))"
      let shapes = [
        "Dato 01.02.2026 \(spaced)", "1 2 3 4 5 6 \(spaced)", "Skjema OOO1O \(spaced)",
        "Ref \(n)| side", "Ref \(n)l side", "I\(spaced)",
        "Rad 7|\(spaced)", "Rad \(n)|3", "2024S\(n)",
        "Rad \(n.prefix(6)) | \(n.suffix(5))", "3|\(n.prefix(6))|\(n.suffix(5))|4",
        "\(n.prefix(6))\nFødt\n\(n.suffix(5))", "\(n.prefix(6)) |\nPersonnr\n| \(n.suffix(5))",
        "01.02.1990\n\(n.suffix(5))\nFødselsdato\nPersonnumme", "\(n) 05.12.2026",
        "01.02.1990 \(n.suffix(5))\nFødselsdato Personnummer",
        "Født 01.02.1990 Personnr \(n.suffix(5))", "Fnr 01.02.1990 | \(n.suffix(5))",
        "Rad 3 \(n.map(String.init).joined(separator: " | "))",
      ]
      for shape in shapes {
        shapeRuns += 1
        if try invariantsHold(input: shape) { shapesHeld += 1 }
      }
    }
    #expect(shapesHeld == shapeRuns)
  }

  @Test func emptyRuleListIsNoRedaction() throws {
    let text = "Fødselsnummer: 010203 12345"
    let document = try RecognizedDocument(pages: [Redact.page(1, [text])])
    let result = RedactionEngine(rules: []).redact(document)
    #expect(result.text.value == text)
    #expect(result.report.count == 0)
    #expect(result.report.spans.isEmpty)
  }

  @Test func overlappingRangesMerge() throws {
    let document = try RecognizedDocument(pages: [Redact.page(1, ["abcdefghij"])])
    let engine = RedactionEngine(rules: [
      FixedRanges(offsets: [5..<8, 1..<3]), FixedRanges(offsets: [2..<4, 7..<9]),
    ])
    let result = engine.redact(document)
    #expect(result.text.value == "a\(token)e\(token)j")
    #expect(result.report.count == 2)
    #expect(Redact.spansAreTokens(result))
  }

  @Test func duplicateAndEmptyRangesIgnored() throws {
    let document = try RecognizedDocument(pages: [Redact.page(1, ["abcdef"])])
    let engine = RedactionEngine(rules: [
      FixedRanges(offsets: [1..<3, 1..<3, 4..<4]), FixedRanges(offsets: [1..<3]),
    ])
    let result = engine.redact(document)
    #expect(result.text.value == "a\(token)def")
    #expect(result.report.count == 1)
  }

  @Test func spansPointIntoOutputAcrossPages() throws {
    let document = try RecognizedDocument(pages: [
      Redact.page(1, ["Fødselsnummer: 010203 12345 og 311299 12499"]),
      Redact.page(2, ["fnr 450607 10100 slutt"]),
    ])
    let result = Redact.engine.redact(document)
    let marker = PageMarker.literal(page: 2)
    #expect(
      result.text.value == "Fødselsnummer: \(token) og \(token)\n\(marker)\nfnr \(token) slutt")
    #expect(result.report.count == 3)
    #expect(Redact.spansAreTokens(result))
    #expect(PageMarker.pages(in: result.text.value) == [2])
  }

  @Test func reportDescriptionIsCountOnly() throws {
    let result = try Redact.text("Fødselsnummer: 010203 12345 og 311299 12499")
    let expected = "RedactionReport(count: 2)"
    #expect("\(result.report)" == expected)
    #expect(String(describing: result.report) == expected)
    #expect(String(reflecting: result.report) == expected)
    var dumped = ""
    dump(result.report, to: &dumped)
    #expect(!dumped.contains("Index"))
    #expect(!dumped.contains("spans"))
  }
}

/// A character that nobody sees between the digits of a number does not hide it (P128).
@Test(arguments: ["\u{200B}", "\u{AD}", "\u{2060}", "\u{202E}", "\u{E0031}", "\u{FE0F}", "\u{1}"])
func anIDNumberCannotHideBehindAnUnseenCharacter(unseen: String) throws {
  var rng = SystemRandomNumberGenerator()
  for kind in GeneratedIDNumbers.Kind.allCases {
    let number = GeneratedIDNumbers.make(kind, using: &rng).map(String.init)
      .joined(separator: unseen)
    let result = try Redact.text("Ref \(number) i saken")
    // Bools only, so a failure can never print the number.
    let isRemoved = result.text.value == "Ref \(RedactedText.token) i saken"
    #expect(isRemoved)
    #expect(result.report.count == 1)
  }
}

/// The same for the label of a number that is removed because of it, and for a rare line break.
@Test(arguments: ["Fødsels\u{AD}nummer: 010203 12345", "Fødselsnummer:\u{2028}010203\u{85}12345"])
func anUnseenCharacterDoesNotHideALabel(text: String) throws {
  let result = try Redact.text(text)
  #expect(result.report.count == 1)
  #expect(!result.text.value.contains("010203"))
}
