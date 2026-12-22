import ExplainClient
import Foundation
import LetterPipeline
import LetterSchema
import Recognition

/// Sends the redacted text to the proxy and checks the answer against that same text.
struct LiveExplainer: LetterExplaining {
  private let client: ExplainClient?

  /// Without an endpoint, or with one that `ExplainClient` refuses, every send is a service
  /// failure and nothing is sent.
  init(endpoint: URL?) {
    client = endpoint.flatMap { try? ExplainClient(endpoint: $0) }
  }

  func explain(
    _ letter: PreparedLetter, onBodySent: @escaping @Sendable () -> Void
  ) async throws(ExplainFailure) -> LetterResult {
    guard let client else { throw .service }
    let answer = try await client.send(
      letter.request, expecting: LetterExplanation.self, onBodySent: onBodySent)
    return LetterPipeline.conclude(answer, for: letter)
  }
}

extension TextRecognizer: LetterRecognizing {}
