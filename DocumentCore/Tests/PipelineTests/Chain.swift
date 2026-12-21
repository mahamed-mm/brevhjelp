import Capture
import DocumentText
import ExplainClient
import Foundation
import LetterReview
import LetterSchema
import Recognition
import Redaction

enum FixtureError: Error {
  case missing(String)
  case unexpectedLayout(String)
}

/// The L01 fixture synced into the bundle by `tools/sync_fixtures.py`.
enum L01 {
  private static let idLine = "Fødselsnummer: [ID number removed]\n"
  private static let pageBreakBefore = "For å få utbetalt dagpenger"

  static func response() throws -> Data {
    try Data(contentsOf: url("L01-response", "json"))
  }

  /// Two rendered pages of the L01 letter. The fixture's token line is dropped from page 1,
  /// and page 2 opens with a labelled mode V number, so the only ID number in the
  /// recognised text is the generated one.
  static func pages(idNumber: String) throws -> [CapturedPage] {
    let text = try letterText()
    guard text.contains(idLine), let split = text.range(of: pageBreakBefore) else {
      throw FixtureError.unexpectedLayout("L01")
    }
    let first = String(text[..<split.lowerBound]).replacingOccurrences(of: idLine, with: "")
    let second = "Fødselsnummer: \(idNumber)\n\n" + text[split.lowerBound...]
    return [
      CapturedPage(number: 1, image: RenderedPages.page(text: first)),
      CapturedPage(number: 2, image: RenderedPages.page(text: second)),
    ]
  }

  private static func letterText() throws -> String {
    let file = try String(contentsOf: url("L01-nav-vedtak", "md"), encoding: .utf8)
    guard let start = file.range(of: "## Letter text (as recognised)\n\n"),
      let end = file.range(of: "\n## Expected output", range: start.upperBound..<file.endIndex)
    else { throw FixtureError.unexpectedLayout("L01") }
    return String(file[start.upperBound..<end.lowerBound])
  }

  private static func url(_ name: String, _ ext: String) throws -> URL {
    guard
      let url = Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures")
    else { throw FixtureError.missing(name) }
    return url
  }
}

/// What one run of the letter pipeline produced. Holds letter content: memory only.
struct ChainRun: Sendable {
  let readBack: ReadBack
  let redacted: RedactedText
  let report: RedactionReport
  let request: ExplainRequest
  let result: Result<ResultVariant, ExplainFailure>
}

/// The default path of the pipeline, public API only: OCR → read-back → redaction →
/// request → send → guards → routing. No `RecordStore` anywhere (history off).
enum Chain {
  static func run(
    _ pages: [CapturedPage], endpoint: URL, extraLines: [String] = []
  ) async throws -> ChainRun {
    let document = try await adding(extraLines, to: TextRecognizer().recognize(pages))
    let readBack = LetterReader.readBack(document)
    let (redacted, report) = RedactionEngine(rules: [NorwegianIDRule()]).redact(document)
    let request = ExplainRequest.make(
      text: redacted, meta: DocumentMeta(pageCount: document.pageCount), schemaVersion: "1.0")
    let client = ExplainClient(endpoint: endpoint, userAgent: "Brevhjelp/1")
    let result: Result<ResultVariant, ExplainFailure>
    do {
      let outcome: ExplainOutcome =
        switch try await client.send(request, expecting: LetterExplanation.self) {
        case .valid(let e): .explained(e)
        case .schemaInvalid: .schemaInvalid
        }
      result = .success(ResultRouting.route(guarded(outcome, text: redacted)))
    } catch {
      result = .failure(error)
    }
    return ChainRun(
      readBack: readBack, redacted: redacted, report: report, request: request, result: result)
  }

  private static func guarded(_ outcome: ExplainOutcome, text: RedactedText) -> ExplainOutcome {
    guard case .explained(let e) = outcome else { return outcome }
    return .explained(AllowlistGuard.apply(to: QuoteGuard.apply(to: e, text: text)))
  }

  /// The recognised document with `lines` appended to its last page.
  private static func adding(
    _ lines: [String], to document: RecognizedDocument
  ) throws -> RecognizedDocument {
    guard !lines.isEmpty, let last = document.pages.last else { return document }
    let extra = lines.map { TextLine(string: $0, boundingBox: .zero, confidence: 1) }
    let pages =
      document.pages.dropLast() + [RecognizedPage(number: last.number, lines: last.lines + extra)]
    return try RecognizedDocument(pages: Array(pages))
  }
}
