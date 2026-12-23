import Foundation
import Redaction

/// Where a counted deadline starts, docs/ai-pipeline.md 7.2. Mirrors
/// `proxy/brevhjelp_proxy/anchor.py` rule for rule; both run
/// `evals/deadline-anchor-vectors.json`. A wording that is not listed here gives no date:
/// a missing date sends the reader to the letter, a wrong one can cost them a right.
enum DeadlineAnchor {
  private static let wordStart = #"(?<![\p{L}\p{N}])"#
  private static let wordEnd = #"(?![\p{L}\p{N}])"#

  /// The letter's own date. "brevet" without "dette", and "dato" alone, count only where the
  /// clause ends: "datoen på brevet du fikk", "dato for mottak".
  private static let ownDate =
    #"(?:fra|frå|etter) "#
    + #"(?:(?:dato(?:en)? (?:på|i|for) dette brevet|(?:dette )?brevets dato|brevdatoen|brevdato"#
    + #"|dagens dato|dags dato|i dag)"# + wordEnd
    + #"(?! (?:du|dere|de|dei|som|der|vi|da|for|på|eller)"# + wordEnd + ")"
    + #"|(?:datoen (?:på|i|for) brevet|dato)(?=[.,;)!?]|(?![\s\S])))"#
  private static let atOwnDate = regex(#"\G"# + ownDate)
  private static let periodFromOwnDate = regex(#"\G,? \(?(?:regnet |rekna )?"# + ownDate)

  /// Before the period, in the same sentence: the reader received something. "Vi må ha
  /// mottatt svaret" is about the sender.
  private static let readerReceived = regex(
    wordStart + "(?:(?:du|dere|de) (?:har |hadde )?(?:mottok|mottatt|fikk|fekk|fått)"
      + #"|mottak(?:et)?|underret[\p{L}\p{N}]*|forkyn[\p{L}\p{N}]*)"# + wordEnd)
  /// After the letter's date, in the same sentence: a second start. "Etter ...loven" is a law.
  private static let secondStart = regex(
    wordStart + #"(?:mott[\p{L}\p{N}]*|underret[\p{L}\p{N}]*|forkyn[\p{L}\p{N}]*"#
      + #"|kunngj[\p{L}\p{N}]*|fikk|fekk|fått|(?<!ut )fra|frå|når|før|eller|men|dvs"#
      + #"|etter(?! [\p{L}\p{N}]*lov(?:en|a)))"# + wordEnd)
  /// In a sentence beside it: a limit, then a start.
  private static let limit = regex("frist(?:en)?" + wordEnd)
  private static let start = regex(wordStart + "(?:(?<!ut )fra|frå|etter|når|før)" + wordEnd)

  /// A dated earlier letter: then "brevets dato" and "i dag" may be that letter's.
  private static let day =
    #"[0-9]{1,2}\. ?(?:[0-9]{1,2}\.|januar|februar|mars|april|mai|juni|juli|august|september"#
    + "|oktober|november|desember)"
  private static let letter = "(?:brev|varsel|vedtak|purring|påminnelse|faktura)"
  private static let earlierLetter = regex(
    letter + #"[\p{L}\p{N}]*(?:(?: (?:av|datert|sendt|fra|frå|den|vi|sendte|deg|dere|vårt|vår"#
      + #"|ditt|din))*|(?: [\p{L}\p{N}]+){0,6} (?:av|datert|sendt|den)) "# + day + "|" + day
      + #"(?: ?[0-9]{2,4})? sendte vi (?:[\p{L}\p{N}]+ ){0,3}[\p{L}\p{N}]*"# + letter)

  /// What may stand before a number that is only a part: "1,5", "2-3", "2 - 3", "6 til 8",
  /// "1 000", "tjue en", "hundre og ti". The page marker "- page 2 -" is not a range.
  private static let partOfNumber = regex(
    #"(?:[\p{L}\p{N}][,./-]?|[0-9] |(?<!page )(?<!page [0-9])[0-9] - "#
      + "|(?:[0-9]|" + wordStart
      + "(?:en|ett|to|tre|fire|fem|seks|sju|syv|åtte|ni|ti|fjorten)) (?:til|og|eller|-) "
      + "|(?:tjue|tretti|førti|femti|seksti|sytti|åtti|nitti|hundre|tusen) (?:og )?)"
      + #"(?![\s\S])"#)

  /// A full stop after an abbreviation or a day number ("3. november") ends no sentence.
  private static let sentenceEnd = regex(
    #"(?<![ (]jf)(?<![ (]jfr)(?<![ (]fvl)(?<![ (]iht)(?<![ (]nr)(?<![ (]ca)(?<![ (]pkt)"#
      + #"(?<![ (]kl)(?<![ (]dvs)(?<![ (]mv)(?<![ (]osv)(?<![ (]ev)(?<![ (]evt)(?<![ (]pga)"#
      + #"(?<![ (]mht)(?<![ (]ift)(?<![ (]hhv)(?<![ (]inkl)(?<![ (]tlf)(?<![ (]bl\.a)"#
      + #"(?<![ (]f\.eks)(?<![ (][0-9])(?<![ (][0-9][0-9])(?<!^[0-9])(?<!^[0-9][0-9])[.!?](?= )"#)

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns are literals fixed at build time.
    try! NSRegularExpression(pattern: pattern)
  }

  /// True when the letter says the first period in `quote` runs from its own date. Every
  /// place where the quote occurs must say so directly after the period, and neither that
  /// sentence nor a limit sentence beside it may name another start.
  static func startsAtLetterDate(_ quote: String, in text: RedactedText) -> Bool {
    let nq = QuoteNormaliser.normalise(quote)
    let nt = QuoteNormaliser.normalise(text.value) as NSString
    guard let period = NorwegianDates.periodRange(inNormalised: nq) else { return false }
    let sentences = sentences(in: nt)
    var found = nt.range(of: nq, options: .literal)
    guard found.location != NSNotFound else { return false }
    while found.location != NSNotFound {
      let here = NSRange(location: found.location + period.location, length: period.length)
      guard startsHere(nt, sentences, here) else { return false }
      let next = found.location + 1
      found = nt.range(
        of: nq, options: .literal, range: NSRange(location: next, length: nt.length - next))
    }
    return true
  }

  /// The same question for one period in the letter.
  private static func startsHere(_ nt: NSString, _ sentences: [NSRange], _ period: NSRange) -> Bool
  {
    let end = NSMaxRange(period)
    guard !has(partOfNumber, part(nt, max(0, period.location - 40), period.location)),
      let ownDate = first(periodFromOwnDate, nt, from: end),
      let own = sentences.firstIndex(where: { end <= NSMaxRange($0) })
    else { return false }
    let before = part(nt, sentences[own].location, period.location)
    let after = part(nt, NSMaxRange(ownDate), NSMaxRange(sentences[own]))
    if has(readerReceived, before) || has(secondStart, after) { return false }
    let previous = own > 0 ? nt.substring(with: sentences[own - 1]) : ""
    let following = own + 1 < sentences.count ? nt.substring(with: sentences[own + 1]) : ""
    if !nt.substring(with: ownDate).contains(" dette "),
      has(earlierLetter, before) || has(earlierLetter, previous)
    {
      return false
    }
    let length = NorwegianDates.period(in: nt.substring(with: period))
    return !otherLimitStart(previous, length) && !otherLimitStart(following, length)
  }

  /// True when `sentence` starts this limit elsewhere. A limit with a period of its own that
  /// differs from `period` is another limit.
  private static func otherLimitStart(_ sentence: String, _ period: DateComponents?) -> Bool {
    let s = sentence as NSString
    guard let found = first(limit, s, from: 0) else { return false }
    if let own = NorwegianDates.period(in: sentence), own != period { return false }
    let from = NSMaxRange(found)
    return start.matches(in: sentence, range: NSRange(location: from, length: s.length - from))
      .contains { first(atOwnDate, s, from: $0.range.location) == nil }
  }

  private static func has(_ re: NSRegularExpression, _ s: String) -> Bool {
    first(re, s as NSString, from: 0) != nil
  }

  private static func first(_ re: NSRegularExpression, _ s: NSString, from: Int) -> NSRange? {
    let rest = NSRange(location: from, length: s.length - from)
    // Lookarounds see the text outside the range, as in Python's `pattern.match(s, pos)`.
    return re.firstMatch(in: s as String, options: .withTransparentBounds, range: rest)?.range
  }

  private static func part(_ s: NSString, _ start: Int, _ stop: Int) -> String {
    start < stop ? s.substring(with: NSRange(location: start, length: stop - start)) : ""
  }

  private static func sentences(in nt: NSString) -> [NSRange] {
    var out: [NSRange] = []
    var start = 0
    let whole = NSRange(location: 0, length: nt.length)
    for match in sentenceEnd.matches(in: nt as String, range: whole) {
      let stop = NSMaxRange(match.range)
      out.append(NSRange(location: start, length: stop - start))
      start = stop
    }
    out.append(NSRange(location: start, length: nt.length - start))
    return out
  }
}
