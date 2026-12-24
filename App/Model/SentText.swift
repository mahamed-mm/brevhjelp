import ExplainClient
import Foundation

extension ExplainRequest {
  /// The letter's text as it stands in the body, read back from those very bytes. nil when the body
  /// has none, and then there is nothing that may be sent.
  var sentText: String? { (try? JSONDecoder().decode(Body.self, from: body))?.text }

  private struct Body: Decodable {
    let text: String
  }
}
