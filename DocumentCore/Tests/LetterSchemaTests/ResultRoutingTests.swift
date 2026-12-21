import Testing

@testable import LetterSchema

@Suite struct ResultRoutingTests {
  @Test func row1SchemaInvalidIsA() {
    #expect(ResultRouting.route(.schemaInvalid) == .lowConfidenceA)
  }

  @Test func row2LowOrHumanHelpIsA() {
    #expect(ResultRouting.route(.explained(linkLetter(confidence: .low))) == .lowConfidenceA)
    #expect(
      ResultRouting.route(.explained(linkLetter(confidence: .high, needsHumanHelp: true)))
        == .lowConfidenceA)
    // Row 2 beats row 3.
    #expect(
      ResultRouting.route(.explained(linkLetter(deadline: nil, confidence: .low)))
        == .lowConfidenceA)
  }

  @Test func row3DateTypesWithoutDeadlineAreB() {
    for t in [LetterType.vedtak, .varsel, .krav, .innkalling] {
      for c in [Confidence.medium, .high] {
        #expect(
          ResultRouting.route(.explained(linkLetter(type: t, deadline: nil, confidence: c)))
            == .lowConfidenceB)
      }
    }
  }

  @Test func row4MediumIsResult() {
    #expect(ResultRouting.route(.explained(linkLetter(confidence: .medium))) == .result)
  }

  @Test func row5HighIsResult() {
    #expect(ResultRouting.route(.explained(linkLetter(confidence: .high))) == .result)
  }

  @Test func informasjonWithoutDeadlineIsResult() {
    #expect(
      ResultRouting.route(.explained(linkLetter(type: .informasjon, deadline: nil)))
        == .result)
  }

  @Test func annetMediumWithoutDeadlineIsResult() {
    #expect(
      ResultRouting.route(
        .explained(linkLetter(type: .annet, deadline: nil, confidence: .medium))) == .result)
  }
}
