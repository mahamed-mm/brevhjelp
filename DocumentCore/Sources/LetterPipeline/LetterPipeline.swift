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
  /// is sent; the cut never leaves part of a number behind (see `PageLimits`). Only the finished
  /// request shows its real size: the token is longer than an ID number, and characters can take
  /// several bytes. When it is too large, the document is cut anew by the measured excess.
  ///
  /// An empty line never costs text: the cut is decided without the empty lines between
  /// paragraphs, and they are added only when the letter is within the limits with all of them.
  public static func prepare(_ document: RecognizedDocument) -> PreparedLetter {
    var budget = PageLimits.maxCharacters
    while true {
      let limited = PageLimits.apply(document, budget: budget)
      let block = letter(of: limited, separatingParagraphs: false)
      if block.excess <= 0 {
        let spaced = letter(of: limited, separatingParagraphs: true)
        return spaced.excess <= 0 ? spaced.letter : block.letter
      }
      // The loop ends: the limited text fits `budget` and `excess` is at least 1, so the next
      // budget is smaller. At 0 there is no text left, and that is within both limits.
      budget = limited.document.joinedText.unicodeScalars.count - block.excess
    }
  }

  /// The letter for all of `limited`, and how many scalars at its end are over the limits.
  private static func letter(
    of limited: (document: RecognizedDocument, truncated: Bool), separatingParagraphs: Bool
  ) -> (letter: PreparedLetter, excess: Int) {
    let (text, report) = RedactionEngine(rules: [NorwegianIDRule()])
      .redact(limited.document, separatingParagraphs: separatingParagraphs)
    let request = ExplainRequest.make(
      text: text, meta: DocumentMeta(pageCount: limited.document.pageCount), schemaVersion: "1.0")
    let excess = max(
      text.value.unicodeScalars.count - PageLimits.maxCharacters,
      trailingScalars(of: text.value, holding: request.body.count - PageLimits.maxBodyBytes))
    let letter = PreparedLetter(
      text: text, removedCount: report.count, request: request, wasTruncated: limited.truncated)
    return (letter, excess)
  }

  /// The number of scalars at the end of `text` that take up `bytes` bytes in the JSON body;
  /// 0 when `bytes` is not positive.
  private static func trailingScalars(of text: String, holding bytes: Int) -> Int {
    var remaining = bytes
    var count = 0
    for scalar in text.unicodeScalars.reversed() {
      if remaining <= 0 { break }
      let isEscaped = scalar == "\"" || scalar == "\\" || scalar.value < 0x20
      remaining -= UTF8.width(scalar) + (isEscaped ? 1 : 0)
      count += 1
    }
    return count
  }

  /// `letter` must be the one whose request was answered: quotes, and the dates and lengths in the
  /// AI's own texts, are checked against its text.
  public static func conclude(
    _ response: ExplainResponse<LetterExplanation>, for letter: PreparedLetter
  ) -> LetterResult {
    switch response {
    case .valid(let answer):
      let quoted = QuoteGuard.apply(to: answer, text: letter.text)
      let dated = DateGuard.apply(to: quoted, text: letter.text)
      let measured = LengthGuard.apply(to: dated, text: letter.text)
      return LetterResult(alreadyGuarded: AllowlistGuard.apply(to: measured))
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
