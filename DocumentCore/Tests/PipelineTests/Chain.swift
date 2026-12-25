import Capture
import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import LetterReview
import LetterSchema
import Recognition
import TestMaterial

/// The letter L01 (`evals/letters`).
enum L01 {
  private static let idLine = "Fødselsnummer: [ID number removed]\n"
  private static let pageBreakBefore = "For å få utbetalt dagpenger"

  static func response() throws -> Data {
    try LetterFile("L01").expected
  }

  /// Two rendered pages of the L01 letter. The fixture's token line is dropped from page 1,
  /// and page 2 opens with a labelled mode V number (and, when given, a `Referanse:` line),
  /// so the only ID number in the recognised text is the generated one and everything
  /// checked downstream has passed through OCR.
  static func pages(idNumber: String, reference: String? = nil) throws -> [CapturedPage] {
    let text = String(try LetterFile("L01").text.drop { $0 == "\n" })
    guard text.contains(idLine), let split = text.range(of: pageBreakBefore) else {
      throw LetterFile.LoadError.malformed("L01")
    }
    let first = String(text[..<split.lowerBound]).replacingOccurrences(of: idLine, with: "")
    let referenceLine = reference.map { "Referanse: \($0)\n" } ?? ""
    let second = referenceLine + "Fødselsnummer: \(idNumber)\n\n" + text[split.lowerBound...]
    return [
      CapturedPage(number: 1, image: RenderedPages.page(text: first)),
      CapturedPage(number: 2, image: RenderedPages.page(text: second)),
    ]
  }
}

/// What one run of the letter pipeline produced. Holds letter content: memory only.
struct ChainRun: Sendable {
  let readBack: ReadBack
  let letter: PreparedLetter
  let result: Result<LetterResult, ExplainFailure>
}

/// The default path, public API only: OCR → read-back → `LetterPipeline.prepare` → send →
/// `LetterPipeline.conclude`. No `RecordStore` anywhere (history off).
enum Chain {
  static func run(_ pages: [CapturedPage], endpoint: URL) async throws -> ChainRun {
    let document = try await TextRecognizer().recognize(pages)
    let readBack = LetterReader.readBack(document)
    let letter = LetterPipeline.prepare(document)
    let client = try ExplainClient(endpoint: endpoint)
    let result: Result<LetterResult, ExplainFailure>
    do {
      let response = try await client.send(letter.request, expecting: LetterExplanation.self)
      result = .success(LetterPipeline.conclude(response, for: letter))
    } catch {
      result = .failure(error)
    }
    return ChainRun(readBack: readBack, letter: letter, result: result)
  }
}
