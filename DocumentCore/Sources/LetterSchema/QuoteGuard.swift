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

    // 1. Letter date: the anchored deadline depends on it. Without its quote it proves nothing.
    var letterDate = e.letterDate
    var letterDateQuote = e.letterDateSourceQuote
    if letterDate != nil || letterDateQuote != nil {
      var ok = false
      if let quote = letterDateQuote,
        let target = letterDate.flatMap(NorwegianDates.components(iso:))
      {
        ok =
          QuoteCheck.verifies(quote, in: text)
          && NorwegianDates.contains(NorwegianDates.dates(in: quote), target)
      }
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
        var ok = false
        if verified, let target, NorwegianDates.contains(NorwegianDates.dates(in: quote), target) {
          // The deadline of an innkalling is the meeting.
          ok = e.letterType == .innkalling || mayBeTimeLimit(target, in: text)
        }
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

  /// Rulings P199, P203 and P208: when the letter names a time limit, with a day, with only a month
  /// or counted, `day` must be one of those with a day. So it is when the label of a limit stands
  /// beside dates and none is tied to it (P204, P210). A letter without any proves nothing either
  /// way. The words are those of `WrittenDates` and `DeadlineAnchor`;
  /// `evals/deadline-limit-vectors.json` holds the cases that are known and not solved.
  private static func mayBeTimeLimit(_ day: DateComponents, in text: RedactedText) -> Bool {
    let dates = WrittenDates.find(in: text.value).filter { $0.standing > .notADate }
    let limits = dates.filter { $0.day != nil && $0.isTimeLimit }
    if limits.isEmpty {
      return !dates.contains { $0.isTimeLimit || $0.isUntied }
        && !DeadlineAnchor.namesCountedLimit(in: text)
    }
    return limits.contains { limit in
      guard limit.day == day.day, limit.month == day.month else { return false }
      guard let year = limit.year else { return true }
      return year.isShort ? year.value == day.year.map { $0 % 100 } : year.value == day.year
    }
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
enum PrintedValues {
  private static let word = #"[\p{L}\p{N}\u0300-\u036F]"#
  /// A hyphen joins ("NAV-kontoret", "NAV- kontoret" over two lines), and so do these signs
  /// with a word directly on their other side ("nav.no"). "Aust- Eksempelnes" is one name over
  /// two lines.
  private static let nameStart =
    "(?<!" + word + ")(?<!-)(?<!" + word + "- )(?<!" + word + "[.@_/&'])"
  private static let nameEnd = "(?!" + word + "|-|[.@_/&']" + word + ")"

  /// A written number is the longest run of digits with nothing but spaces, closing parentheses
  /// and hyphens between them: "(" begins something else, such as opening hours. All of it must
  /// have one of the forms of a Norwegian number, or it is not clear where the number ends.
  private static let digitRun = regex(#"\+?[0-9](?:[ )-]*[0-9])*"#)
  private static let phone = regex(
    #"(?<![^ (.,:;"'])(?<![0-9][.,:;"'])(?<![0-9]\()(?<![0-9] \()"#
      + #"(?:\+47\)?[ -]?|0047[ -]?)?"#
      + "(?:[0-9]{8}|[0-9]{2}(?:[ -][0-9]{2}){3}|[0-9]{3}[ -][0-9]{2}[ -][0-9]{3}"
      + "|[0-9]{3}[ -][0-9]{5}|0[0-9]{4})"
      + #"(?![^ ).,:;!?"'])(?![.,:;!?"'][0-9-])"#)
  /// What stands straight before a number that is no phone number, also as the end of a longer
  /// word ("Bankkonto"), but BankID is no KID. `labelNumber` takes "Kundenummeret ditt er" too.
  private static let labelNumber =
    #"[ .-]{0,2}(?:nummer(?:et)?|nr|id)"#
    + #"(?:\.? (?:ditt|din|deres|dykkar|vårt|vår))?(?: er)?"#
  private static let labelEnd = #" ?[.:]{0,2} ?\(?(?![\s\S])"#
  private static let otherLabel = regex(
    "(?:fa(?:ks|x)|(?<!ban)kid|konto|referanse|ref|sak"
      + "|(?:fa(?:ks|x)|(?<!ban)kid|konto|referanse|ref|kunde|saks?|faktura|medlems|organisasjons|org"
      + "|avtale|låne?|krav)" + labelNumber + ")" + labelEnd)
  /// "Telefon/faks:" names a telephone first and then the fax.
  private static let sharedLabel = regex(
    "(?<!" + word
      + #")(?:telefon|tlf|tel|mobil|sentralbord)(?:[ .-]{0,2}(?:nummer|nr))?[.-]?"#
      + "(?: ?[/&] ?|, ?| og )(?:tele)?fa(?:ks|x)(?:" + labelNumber + ")?" + labelEnd)
  /// More than the longest label with its signs.
  private static let labelReach = 60
  /// What joins a number to the one before it, which then share a label; a full stop without a
  /// space stands inside one number.
  private static let join = regex(#"^(?:\)? ?(?:/|,|og|eller) ?\(?|\.)(?![\s\S])"#)
  private static let pageMarker = regex("- page [0-9]+ -")
  private static let lineBreaks: Set<Unicode.Scalar> = [
    "\n", "\r", "\u{000C}", "\u{2028}", "\u{2029}",
  ]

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
    let whole = whole(name)
    let escaped = regex(NSRegularExpression.escapedPattern(for: name))
    return printed(escaped, in: quote, of: text).contains {
      $0.isInsideQuote && match(whole, $0.page, at: $0.range) != nil
    }
  }

  /// True when `sender` holds one of `names` as whole words.
  static func holds(_ names: [String], in sender: String) -> Bool {
    let s = QuoteNormaliser.normalise(sender)
    return names.contains { has(whole(QuoteNormaliser.normalise($0)), s) }
  }

  /// The pattern for a normalised `name` as whole words.
  private static func whole(_ name: String) -> NSRegularExpression {
    regex(nameStart + NSRegularExpression.escapedPattern(for: name) + nameEnd)
  }

  private static func has(_ pattern: NSRegularExpression, _ s: String) -> Bool {
    pattern.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil
  }

  /// The digits of every whole phone number inside `quote` that the letter also prints, there or
  /// elsewhere, without a label for something else on the same line.
  static func phones(in quote: String, of text: RedactedText) -> Set<String> {
    var quoted: Set<String> = []
    var unlabelled: Set<String> = []
    var last: Printed?
    var isLabelled = false
    var isShared = false
    for found in printed(digitRun, in: quote, of: text) {
      if isJoined(found, to: last) {
        isLabelled = isLabelled || isShared
        isShared = false
      } else {
        let before = beforeOnLine(found)
        isShared = has(sharedLabel, before)
        isLabelled = !isShared && has(otherLabel, before)
      }
      last = found
      guard let digits = match(phone, found.page, at: found.range).flatMap(phoneDigits) else {
        continue
      }
      if found.isInsideQuote { quoted.insert(digits) }
      if !isLabelled { unlabelled.insert(digits) }
    }
    return quoted.intersection(unlabelled)
  }

  private static func isJoined(_ found: Printed, to last: Printed?) -> Bool {
    guard let last, last.pageStart == found.pageStart else { return false }
    let end = NSMaxRange(last.range)
    let gap = NSRange(location: end, length: found.range.location - end)
    return has(join, found.page.substring(with: gap))
  }

  /// The text a label of `found` stands in; empty at the start of a line.
  private static func beforeOnLine(_ found: Printed) -> String {
    if found.startsLine { return "" }
    let start = max(0, found.range.location - labelReach)
    return found.page.substring(
      with: NSRange(location: start, length: found.range.location - start))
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

  private struct Printed {
    let page: NSString
    let pageStart: Int
    /// Counted from the start of the page.
    let range: NSRange
    let isInsideQuote: Bool
    let startsLine: Bool
  }

  /// Every match of `pattern` in the letter. A page marker is no part of the letter, and its
  /// number none of a phone number.
  private static func printed(
    _ pattern: NSRegularExpression, in quote: String, of text: RedactedText
  ) -> [Printed] {
    let nq = QuoteNormaliser.normalise(quote)
    // Normalised line by line, the letter is the same as in one piece (7.1): a line break is a
    // space.
    let lines = text.value.unicodeScalars.split(whereSeparator: lineBreaks.contains)
      .map { QuoteNormaliser.normalise(String($0)) }.filter { !$0.isEmpty }
    let nt = lines.joined(separator: " ") as NSString
    var lineStarts: Set<Int> = []
    var lineStart = 0
    for line in lines {
      lineStarts.insert(lineStart)
      lineStart += line.utf16.count + 1
    }
    return pages(of: nt).flatMap { pageRange in
      let page = nt.substring(with: pageRange) as NSString
      let places = places(of: nq, in: page)
      var next = 0
      return pattern.matches(in: page as String, range: NSRange(location: 0, length: page.length))
        .map { match in
          let range = match.range
          // The last place that begins no later than the match reaches furthest.
          while next < places.count, places[next].location <= range.location { next += 1 }
          return Printed(
            page: page, pageStart: pageRange.location, range: range,
            isInsideQuote: next > 0 && NSMaxRange(range) <= NSMaxRange(places[next - 1]),
            startsLine: lineStarts.contains(pageRange.location + range.location))
        }
    }
  }

  private static func pages(of nt: NSString) -> [NSRange] {
    var out: [NSRange] = []
    var start = 0
    for marker in pageMarker.matches(
      in: nt as String, range: NSRange(location: 0, length: nt.length))
    {
      out.append(NSRange(location: start, length: marker.range.location - start))
      start = NSMaxRange(marker.range)
    }
    return out + [NSRange(location: start, length: nt.length - start)]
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
