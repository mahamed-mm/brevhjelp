import DocumentText
import LetterPipeline
import Redaction

extension RunningExample {
  /// Pages as they were read, with a line for each line of the text, also for an empty one.
  static func document(_ pages: [String]) throws -> RecognizedDocument {
    try RecognizedDocument(
      pages: pages.enumerated().map { index, text in
        RecognizedPage(
          number: index + 1,
          lines: text.split(separator: "\n", omittingEmptySubsequences: false).map {
            TextLine(string: String($0), boundingBox: .zero, confidence: 1)
          })
      })
  }

  /// The text of these pages as it is sent. The removal mark in `letter` stays as it is.
  static func redacted(_ pages: [String]) throws -> RedactedText {
    LetterPipeline.prepare(try document(pages)).text
  }
}
