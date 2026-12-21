import Foundation
import Redaction

/// The base quote check, docs/ai-pipeline.md 7.2. Per-field extra checks
/// (dates, contact digits) are not part of this type.
public enum QuoteCheck {
  public static let minimumLength = 8

  public static func verifies(_ quote: String, in text: RedactedText) -> Bool {
    let nq = QuoteNormaliser.normalise(quote)
    guard nq.unicodeScalars.count >= minimumLength else { return false }
    let nt = QuoteNormaliser.normalise(text.value)
    let q = Array(nq.utf8)
    // Byte-level search, like Python's `in`: no canonical-equivalence matching.
    guard contains(Array(nt.utf8), q) else { return false }
    guard !hasPageMarker(q) else { return false }
    return !contains(q, Array(QuoteNormaliser.normalise(RedactedText.token).utf8))
  }

  private static func contains(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
    if needle.isEmpty { return true }
    guard haystack.count >= needle.count else { return false }
    for start in 0...(haystack.count - needle.count)
    where haystack[start] == needle[0]
      && haystack[start..<(start + needle.count)].elementsEqual(needle)
    {
      return true
    }
    return false
  }

  /// Matches `- page [0-9]+ -` (ASCII digits only).
  private static func hasPageMarker(_ q: [UInt8]) -> Bool {
    let prefix = Array("- page ".utf8)
    guard q.count >= prefix.count + 3 else { return false }
    for start in 0...(q.count - prefix.count - 3)
    where q[start..<(start + prefix.count)].elementsEqual(prefix) {
      var i = start + prefix.count
      let digitsStart = i
      while i < q.count, q[i] >= 0x30, q[i] <= 0x39 { i += 1 }
      if i > digitsStart, i + 1 < q.count, q[i] == 0x20, q[i + 1] == 0x2D { return true }
    }
    return false
  }
}
