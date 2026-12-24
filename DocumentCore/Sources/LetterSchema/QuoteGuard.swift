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

    // 2. Sender. A quote that does not hold the name proves nothing about it.
    var senderQuote = e.senderSourceQuote
    if let quote = senderQuote,
      !QuoteCheck.verifies(quote, in: text)
        || e.sender.map({ PrintedValues.names($0, in: quote, of: text) }) == false
    {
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
    if let phone = contact.phone {
      guard let digits = PrintedValues.phoneDigits(QuoteNormaliser.normalise(phone)),
        PrintedValues.phones(in: quote, of: text).contains(digits)
      else { return false }
    }
    if let email = contact.email {
      let normalised = QuoteNormaliser.normalise(quote)
      if !normalised.contains(QuoteNormaliser.normalise(email)) { return false }
    }
    return true
  }
}

/// The sender's name and the phone number must stand whole in the letter, inside their quote.
/// Each place is looked up in the letter, so a quote that stops inside a word or a number does
/// not hide the rest. `proxy/brevhjelp_proxy/verify.py` has the same patterns; both run
/// `evals/sender-phone-vectors.json`.
private enum PrintedValues {
  private static let word = #"[\p{L}\p{N}\u0300-\u036F]"#
  /// A hyphen joins ("NAV-kontoret", "NAV- kontoret" over two lines), and so do these signs
  /// with a word directly on their other side ("nav.no").
  private static let nameStart = "(?<!" + word + ")(?<!-)(?<!" + word + "[.@_/&'])"
  private static let nameEnd = "(?!" + word + "|-|[.@_/&']" + word + ")"

  /// A written number is the longest run of digits with nothing but spaces, parentheses and
  /// hyphens between them. All of it must have one of the forms of a Norwegian number, or it
  /// is not clear where the number ends.
  private static let digitRun = regex(#"\+?[0-9](?:[ ()-]*[0-9])*"#)
  private static let phone = regex(
    #"(?<![^ (.,:;"'])(?<![0-9][.,:;"'])"#
      + #"(?:\+47\)?[ -]?|0047[ -]?)?"#
      + "(?:[0-9]{8}|[0-9]{2}(?:[ -][0-9]{2}){3}|[0-9]{3}[ -][0-9]{2}[ -][0-9]{3}|0[0-9]{4})"
      + #"(?![^ ).,:;!?"'])(?![.,:;!?"'][0-9-])"#)
  private static let pageMarker = regex("- page [0-9]+ -")

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns are literals fixed at build time, or an escaped name between two of them.
    try! NSRegularExpression(pattern: pattern)
  }

  /// True when `sender` stands in `quote` as whole words. A full stop or a comma at either end
  /// is no part of a name, and a name has a letter.
  static func names(_ sender: String, in quote: String, of text: RedactedText) -> Bool {
    let name = QuoteNormaliser.normalise(sender)
      .trimmingCharacters(in: CharacterSet(charactersIn: " .,"))
    guard name.range(of: #"\p{L}"#, options: .regularExpression) != nil else { return false }
    let escaped = NSRegularExpression.escapedPattern(for: name)
    let whole = regex(nameStart + escaped + nameEnd)
    return printed(regex(escaped), in: quote, of: text).contains { page, range in
      match(whole, page, at: range) != nil
    }
  }

  /// The digits of every whole phone number inside `quote`.
  static func phones(in quote: String, of text: RedactedText) -> Set<String> {
    Set(
      printed(digitRun, in: quote, of: text).compactMap { page, range in
        match(phone, page, at: range).flatMap(phoneDigits)
      })
  }

  /// The digits of a normalised phone number without spaces, parentheses, hyphens and a leading
  /// `+47` (7.2); nil when anything else is left. A leading `0047` is kept, in the answer and in
  /// the letter alike: 7.2 names `+47` only.
  static func phoneDigits(_ phone: String) -> String? {
    var s = phone.unicodeScalars.filter { !" ()-".unicodeScalars.contains($0) }
    if s.starts(with: "+47".unicodeScalars) { s.removeFirst(3) }
    guard !s.isEmpty, s.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
    return String(s)
  }

  /// Every match of `pattern` in the letter that lies inside `quote`, with its page. A page
  /// marker is no part of the letter, and its number none of a phone number.
  private static func printed(
    _ pattern: NSRegularExpression, in quote: String, of text: RedactedText
  ) -> [(page: NSString, range: NSRange)] {
    let nq = QuoteNormaliser.normalise(quote)
    return pages(of: QuoteNormaliser.normalise(text.value) as NSString).flatMap { page in
      let places = places(of: nq, in: page)
      if places.isEmpty { return [(page: NSString, range: NSRange)]() }
      var next = 0
      return pattern.matches(in: page as String, range: NSRange(location: 0, length: page.length))
        .compactMap { match in
          // The last place that begins no later than the match reaches furthest.
          while next < places.count, places[next].location <= match.range.location { next += 1 }
          guard next > 0, NSMaxRange(match.range) <= NSMaxRange(places[next - 1]) else {
            return nil
          }
          return (page, match.range)
        }
    }
  }

  private static func pages(of nt: NSString) -> [NSString] {
    var out: [NSString] = []
    var start = 0
    for marker in pageMarker.matches(
      in: nt as String, range: NSRange(location: 0, length: nt.length))
    {
      out.append(
        nt.substring(with: NSRange(location: start, length: marker.range.location - start))
          as NSString)
      start = NSMaxRange(marker.range)
    }
    return out + [nt.substring(from: start) as NSString]
  }

  private static func places(of nq: String, in page: NSString) -> [NSRange] {
    var out: [NSRange] = []
    var found = page.range(of: nq, options: .literal)
    while found.location != NSNotFound {
      out.append(found)
      let next = found.location + 1
      found = page.range(
        of: nq, options: .literal, range: NSRange(location: next, length: page.length - next))
    }
    return out
  }

  /// The match of `pattern` that is all of `range`. The lookarounds see the text beside it.
  private static func match(
    _ pattern: NSRegularExpression, _ page: NSString, at range: NSRange
  ) -> String? {
    let options: NSRegularExpression.MatchingOptions = [.anchored, .withTransparentBounds]
    let rest = NSRange(location: range.location, length: page.length - range.location)
    let found = pattern.firstMatch(in: page as String, options: options, range: rest)?.range
    return found == range ? page.substring(with: range) : nil
  }
}
