import DocumentText

/// What the engine removed. Holds positions into letter text: not Codable,
/// memory only, and its description gives the count only (pipeline 2.5, R-7).
public struct RedactionReport: Sendable {
  /// Number of tokens in the redacted text.
  public let count: Int
  /// Ranges of the tokens in `RedactedText.value`, in order, for highlighting.
  public let spans: [Range<String.Index>]
}

extension RedactionReport: CustomStringConvertible, CustomDebugStringConvertible,
  CustomReflectable
{
  public var description: String { "RedactionReport(count: \(count))" }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

/// Runs redaction rules over a recognised document and mints the only
/// `RedactedText` values. An empty rule list is the explicit "no redaction"
/// path (architecture 2.3).
public struct RedactionEngine: Sendable {
  private let rules: [any RedactionRule]

  public init(rules: [any RedactionRule]) {
    self.rules = rules
  }

  public func redact(_ document: RecognizedDocument) -> (
    text: RedactedText, report: RedactionReport
  ) {
    let text = document.joinedText
    let removed = Self.merged(rules.flatMap { $0.ranges(in: text) }, in: text)

    // Replace right to left so the offsets still to be used stay valid.
    var output = text
    for range in removed.reversed() {
      let lower = output.utf8.index(output.utf8.startIndex, offsetBy: range.lowerBound)
      let upper = output.utf8.index(lower, offsetBy: range.count)
      output.replaceSubrange(lower..<upper, with: RedactedText.token)
    }

    // Token spans in the output: each earlier replacement shifts by (token − removed) bytes.
    let tokenLength = RedactedText.token.utf8.count
    var shift = 0
    var spans: [Range<String.Index>] = []
    for range in removed {
      let lower = output.utf8.index(output.utf8.startIndex, offsetBy: range.lowerBound + shift)
      spans.append(lower..<output.utf8.index(lower, offsetBy: tokenLength))
      shift += tokenLength - range.count
    }
    return (RedactedText(engineOutput: output), RedactionReport(count: spans.count, spans: spans))
  }

  /// UTF-8 offset ranges of the rules' ranges, sorted, with overlapping ranges
  /// merged. Empty ranges and ranges outside the text are dropped.
  private static func merged(_ ranges: [Range<String.Index>], in text: String) -> [Range<Int>] {
    let utf8 = text.utf8
    let sorted =
      ranges
      .filter { !$0.isEmpty && $0.lowerBound >= text.startIndex && $0.upperBound <= text.endIndex }
      .map {
        utf8.distance(
          from: utf8.startIndex, to: $0.lowerBound)..<utf8.distance(
            from: utf8.startIndex, to: $0.upperBound)
      }
      .sorted { $0.lowerBound < $1.lowerBound }
    var result: [Range<Int>] = []
    for range in sorted {
      if let last = result.last, range.lowerBound < last.upperBound {
        result[result.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
      } else {
        result.append(range)
      }
    }
    return result
  }
}
