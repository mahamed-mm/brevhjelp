import Foundation
import Redaction

public struct DocumentMeta: Sendable {
  public let pageCount: Int

  public init(pageCount: Int) {
    precondition((1...10).contains(pageCount), "page count must be 1...10")
    self.pageCount = pageCount
  }
}

/// The exact request body, built once so a user-tapped retry sends identical bytes.
/// Holds letter-derived text, so it is not Codable and describes itself by size only.
public struct ExplainRequest: Sendable, Equatable, CustomStringConvertible,
  CustomDebugStringConvertible
{
  public let body: Data

  private init(body: Data) {
    self.body = body
  }

  public static func make(
    text: RedactedText, meta: DocumentMeta, schemaVersion: String
  ) -> ExplainRequest {
    let object: [String: Any] = [
      "schema_version": schemaVersion,
      "text": text.value,
      "page_count": meta.pageCount,
    ]
    // The three keys are always valid JSON values, so serialisation cannot fail.
    let data =
      (try? JSONSerialization.data(
        withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]))
      ?? Data()
    return ExplainRequest(body: data)
  }

  public var description: String { "ExplainRequest(bytes: \(body.count))" }
  public var debugDescription: String { description }
}
