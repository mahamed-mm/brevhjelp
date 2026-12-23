import Foundation
import Redaction

/// Per-field quote verification, docs/ai-pipeline.md 7.2. Returns the
/// explanation with every field whose quote fails removed, and `high`
/// confidence lowered to `medium` where the table says so.
public enum QuoteGuard {
  public static func apply(to e: LetterExplanation, text: RedactedText) -> LetterExplanation {
    var reasons = e.confidenceReasons
    var uncertain = e.uncertainFields
    var confidence = e.confidence

    func markUncertain(_ field: UncertainField) {
      if !uncertain.contains(field) { uncertain.append(field) }
    }
    func fail(cap: Bool) {
      reasons.add(.quoteNotFound)
      if cap && confidence == .high { confidence = .medium }
    }

    // 1. Letter date: the anchored deadline depends on it.
    var letterDate = e.letterDate
    var letterDateQuote = e.letterDateSourceQuote
    if let quote = letterDateQuote {
      let target = letterDate.flatMap(NorwegianDates.components(iso:))
      let ok =
        QuoteCheck.verifies(quote, in: text)
        && target.map { NorwegianDates.contains(NorwegianDates.dates(in: quote), $0) } == true
      if !ok {
        letterDate = nil
        letterDateQuote = nil
        markUncertain(.letterDate)
      }
    }

    // 2. Sender.
    var senderQuote = e.senderSourceQuote
    if let quote = senderQuote, !QuoteCheck.verifies(quote, in: text) {
      senderQuote = nil
      markUncertain(.sender)
      fail(cap: true)
    }

    // 3. Letter type.
    var typeQuote = e.letterTypeSourceQuote
    if let quote = typeQuote, !QuoteCheck.verifies(quote, in: text) {
      typeQuote = nil
      markUncertain(.letterType)
      fail(cap: true)
    }

    // 4. Deadline.
    var deadline = e.deadline
    var deadlineQuote = e.deadlineSourceQuote
    var basis = e.deadlineBasis
    if let quote = deadlineQuote {
      let verified = QuoteCheck.verifies(quote, in: text)
      let target = deadline.flatMap(NorwegianDates.components(iso:))
      switch basis {
      case .absolute:
        let ok =
          verified
          && target.map { NorwegianDates.contains(NorwegianDates.dates(in: quote), $0) } == true
        if !ok {
          deadline = nil
          deadlineQuote = nil
          basis = nil
          fail(cap: true)
        }
      case .relativeAnchored:
        var ok = false
        if verified, let target, let anchorQuote = letterDateQuote,
          let anchor = letterDate.flatMap(NorwegianDates.components(iso:)),
          NorwegianDates.contains(NorwegianDates.dates(in: anchorQuote), anchor),
          let period = NorwegianDates.period(in: quote),
          DeadlineAnchor.startsAtLetterDate(quote, in: text, letterDate: anchor)
        {
          ok = NorwegianDates.sameDay(NorwegianDates.adding(period, to: anchor), target)
        }
        if !ok {
          deadline = nil
          deadlineQuote = nil
          basis = nil
          fail(cap: true)
        }
      case .relativeUnanchored:
        if !(verified && deadline == nil) {
          deadline = nil
          deadlineQuote = nil
          basis = nil
          fail(cap: false)
        }
      case nil:
        if !verified {
          deadline = nil
          deadlineQuote = nil
          fail(cap: true)
        }
      }
    }

    // 5. Contact.
    var contact = e.contact
    if contact.phone != nil || contact.email != nil || contact.sourceQuote != nil {
      if !contactVerifies(contact, in: text) {
        contact = Contact(phone: nil, email: nil, sourceQuote: nil)
        reasons.add(.noContact)
        fail(cap: true)
      }
    }

    // 6. What to do.
    let kept = e.whatToDo.filter { QuoteCheck.verifies($0.sourceQuote, in: text) }
    if kept.count != e.whatToDo.count { fail(cap: false) }

    return e.replacing(
      senderSourceQuote: .set(senderQuote),
      letterTypeSourceQuote: .set(typeQuote),
      letterDate: .set(letterDate),
      letterDateSourceQuote: .set(letterDateQuote),
      deadline: .set(deadline),
      deadlineSourceQuote: .set(deadlineQuote),
      deadlineBasis: .set(basis),
      whatToDo: .set(kept),
      contact: .set(contact),
      confidence: .set(confidence),
      confidenceReasons: .set(reasons),
      uncertainFields: .set(uncertain))
  }

  private static func contactVerifies(_ contact: Contact, in text: RedactedText) -> Bool {
    guard let quote = contact.sourceQuote, QuoteCheck.verifies(quote, in: text) else {
      return false
    }
    let normalised = QuoteNormaliser.normalise(quote)
    if let phone = contact.phone {
      let digits = phoneDigits(phone)
      let quoteDigits = String(normalised.filter { $0.isASCII && $0.isNumber })
      if digits.isEmpty || !quoteDigits.contains(digits) { return false }
    }
    if let email = contact.email {
      if !normalised.contains(QuoteNormaliser.normalise(email)) { return false }
    }
    return true
  }

  /// Digits of a phone number without spaces, parentheses, hyphens or a leading `+47`.
  /// A leading `0047` is kept, as on the proxy: 7.2 names `+47` only.
  private static func phoneDigits(_ phone: String) -> String {
    var s = phone.filter { !$0.isWhitespace && $0 != "(" && $0 != ")" && $0 != "-" }
    if s.hasPrefix("+47") { s.removeFirst(3) }
    return String(s.filter { $0.isASCII && $0.isNumber })
  }
}
