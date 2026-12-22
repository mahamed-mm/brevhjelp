import DocumentText
import ExplainClient
import LetterSchema
import Redaction

/// A letter that is ready to send: cut to the page limit and redacted, with the request built
/// from exactly that text. Only `LetterPipeline.prepare` makes one. Holds letter text, so it is
/// not Codable and describes itself by counts only.
public struct PreparedLetter: Sendable {
  public let text: RedactedText
  /// ID numbers removed from `text`.
  public let removedCount: Int
  public let request: ExplainRequest
  /// Pages, or the end of a very long page, were left out to stay within the limits.
  public let wasTruncated: Bool

  fileprivate init(
    text: RedactedText, removedCount: Int, request: ExplainRequest, wasTruncated: Bool
  ) {
    self.text = text
    self.removedCount = removedCount
    self.request = request
    self.wasTruncated = wasTruncated
  }
}

/// A checked answer and the result screen it leads to. The variant always comes from the
/// explanation, so the two cannot disagree. Its description gives the variant only.
public struct LetterResult: Sendable, Equatable {
  /// Nil only when the answer failed the schema.
  public let explanation: LetterExplanation?
  public let variant: ResultVariant

  /// Only for an explanation that already went through `LetterPipeline.conclude`, such as a
  /// saved letter's: nothing is checked here.
  public init(alreadyGuarded explanation: LetterExplanation?) {
    self.explanation = explanation
    self.variant = LetterPipeline.variant(of: explanation)
  }
}

/// The one safety order for a letter, on both sides of the network call. Callers send
/// `PreparedLetter.request` themselves; no other step is theirs.
public enum LetterPipeline {
  /// The caller checks `Readability` first: a document without text gives a request with empty
  /// text, which the proxy refuses.
  ///
  /// The page limit comes first, so `page_count` and the redaction count describe the text that
  /// is sent; the cut never leaves part of a number behind (see `PageLimits`). The token is
  /// longer than an ID number, so redaction can push the text over the limit again. Then the
  /// document is cut anew, with room reserved for that growth.
  public static func prepare(_ document: RecognizedDocument) -> PreparedLetter {
    let engine = RedactionEngine(rules: [NorwegianIDRule()])
    var budget = PageLimits.maxCharacters
    while true {
      let (limited, wasTruncated) = PageLimits.apply(document, budget: budget)
      let (text, report) = engine.redact(limited)
      let length = text.value.unicodeScalars.count
      if length <= PageLimits.maxCharacters {
        let request = ExplainRequest.make(
          text: text, meta: DocumentMeta(pageCount: limited.pageCount), schemaVersion: "1.0")
        return PreparedLetter(
          text: text, removedCount: report.count, request: request, wasTruncated: wasTruncated)
      }
      // The loop ends: the limited text fits `budget` and `length` is over the maximum, so
      // `growth` is more than `maxCharacters - budget` and the next budget is smaller. At 0
      // there is no text left.
      let growth = length - limited.joinedText.unicodeScalars.count
      budget = PageLimits.maxCharacters - growth
    }
  }

  /// `letter` must be the one whose request was answered: quotes are checked against its text.
  public static func conclude(
    _ response: ExplainResponse<LetterExplanation>, for letter: PreparedLetter
  ) -> LetterResult {
    switch response {
    case .valid(let answer):
      let quoted = QuoteGuard.apply(to: answer, text: letter.text)
      return LetterResult(alreadyGuarded: AllowlistGuard.apply(to: quoted))
    case .schemaInvalid:
      return LetterResult(alreadyGuarded: nil)
    }
  }

  /// `explanation` must already be guarded; nil means the answer failed the schema.
  public static func variant(of explanation: LetterExplanation?) -> ResultVariant {
    guard let explanation else { return ResultRouting.route(.schemaInvalid) }
    let variant = ResultRouting.route(.explained(explanation))
    // Not in `ResultRouting`, which is the pipeline's section 8 table: this follows from the
    // app's copy, where variant B says "We understood who sent this". A sender without a
    // verified quote is not known (row 2); one that is only marked uncertain is.
    let senderIsKnown = explanation.sender != nil && explanation.senderSourceQuote != nil
    if variant == .lowConfidenceB && !senderIsKnown { return .lowConfidenceA }
    return variant
  }
}

extension PreparedLetter: CustomStringConvertible, CustomDebugStringConvertible,
  CustomReflectable
{
  public var description: String {
    "PreparedLetter(characters: \(text.value.count), removed: \(removedCount), "
      + "bytes: \(request.body.count), truncated: \(wasTruncated))"
  }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension LetterResult: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String { "LetterResult(variant: \(variant))" }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
