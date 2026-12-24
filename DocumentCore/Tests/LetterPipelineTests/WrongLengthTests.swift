import LetterPipeline
import LetterSchema
import Testing

/// Ruling P200 through the whole pipeline: L01 has a counted limit without a date, L02 one with a
/// date.
@Suite struct WrongLengthTests {
  @Test(arguments: [("L01", 6, 3), ("L02", 3, 6)])
  func aWrongLengthInOneLanguage(id: String, right: Int, wrong: Int) throws {
    let letter = try Letter(id)
    let prepared = LetterPipeline.prepare(letter.document)
    let variant = LetterPipeline.variant(of: try letter.answer())
    #expect(variant != .lowConfidenceA)
    let texts: [(field: String, text: (Int) -> String)] = [
      ("summary_en", { "The letter says within \($0) weeks." }),
      ("summary_nb_easy", { "Brevet sier innen \($0) uker." }),
      ("summary_so", { "Warqaddu waxay sheegaysaa \($0) toddobaad gudahood." }),
    ]
    for (field, text) in texts {
      let kept = LetterPipeline.conclude(
        .valid(try letter.answer(changing: [field: text(right)])), for: prepared)
      #expect(kept.variant == variant, "\(field)")
      let refused = LetterPipeline.conclude(
        .valid(try letter.answer(changing: [field: text(wrong)])), for: prepared)
      #expect(refused.variant == .lowConfidenceA, "\(field)")
      #expect(refused.explanation?.confidence == .low, "\(field)")
      #expect(refused.explanation?.confidenceReasons.contains(.quoteNotFound) == true, "\(field)")
    }
  }
}
