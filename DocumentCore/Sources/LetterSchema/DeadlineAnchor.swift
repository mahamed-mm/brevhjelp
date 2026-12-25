import Foundation
import Redaction

/// Where a counted deadline starts, docs/ai-pipeline.md 7.2. Mirrors
/// `proxy/brevhjelp_proxy/anchor.py` pattern for pattern
/// (`tools/tests/test_anchor_parity.py` compares them); both run
/// `evals/deadline-anchor-vectors.json`. Only the listed sentence shapes give a date: a
/// missing date sends the reader to the letter, a wrong one can cost them a right.
enum DeadlineAnchor {
  private static let wordStart = #"(?<![\p{L}\p{N}])"#
  private static let wordEnd = #"(?![\p{L}\p{N}])"#
  private static let textEnd = #"(?![\s\S])"#

  /// The accepted shape: LEAD, the period, "fra", the letter's own date, TAIL.
  private static let lead = regex(
    wordStart
      + "(?:innen|innan|senest|seinast|er|på|har) "
      + textEnd)
  private static let ownDate =
    "(?:fra|frå|etter) (?:dato(?:en)? (?:på|i|for) (?:dette )?brevet|(?:dette )?brevets dato"
    + "|brevdatoen|brevdato|dagens dato|dags dato|i dag|dato)"
    + wordEnd
  private static let atOwnDate = regex(
    #"\G"#
      + ownDate)
  private static let periodFromOwnDate = regex(
    #"\G"#
      + #",? \(?(?:regnet |rekna )?"#
      + ownDate)
  private static let number = #"(?:[0-9][0-9 .]{0,30}|\[id number removed\])"#
  private static let tail = regex(
    #"\G"#
      + #"\)?(?: til konto(?:nummer|nr\.?)? "#
      + number
      + "(?: ?med kid(?:-nummer)? "
      + number
      + ")?)?(?:[.!](?= |"
      + textEnd
      + ")|, (?:ellers|elles) )")

  /// "Etter ...loven" is a law and "ut fra" is no start.
  private static let startWord =
    #"(?:(?<!ut )fra|frå|etter(?! [\p{L}\p{N}]{0,30}lov(?:en|a))|når|før|den dagen|fr[ae]m til deg)"#
  private static let receipt =
    "(?:(?:du|dere|de) (?:har |hadde )?(?:mottok|mottatt|mottar|fikk|fekk|fått)|mottak(?:et)?"
    + #"|underret[\p{L}\p{N}]{0,30}|forkyn[\p{L}\p{N}]{0,30}|kunngj[\p{L}\p{N}]{0,30}|kom(?:met|me)? fr[ae]m)"#

  /// What the accepted sentence may not hold before its period (a denial, receipt, or the past
  /// tense of a retold letter), and after "ellers".
  private static let before = regex(
    wordStart
      + "(?:ikke|ikkje|ingen|feil|ga|gav|gitt|gjeve|fikk|fekk|fått|hadde|ble|blei|vart|kunne|krevde"
      + "|satte|saksbehandlingstid(?:en|a)?|"
      + receipt
      + ")"
      + wordEnd)
  private static let after = regex(
    wordStart
      + "(?:"
      + startWord
      + "|"
      + receipt
      + #"|eller|men|mott[\p{L}\p{N}]{0,30})"#
      + wordEnd)

  /// "Brevets dato" and "i dag" may belong to an earlier letter that is retold or named with a
  /// date. "Dette brevet" is always this one.
  private static let retold = regex(
    wordStart
      + "(?:viser til|viste til|vises til|syner til|henvisning til|minner om|nevnt i|heter det"
      + "|står det|varslet|opprinnelige?|kopi av|vedtaksdato|fakturadato|forrige|førre|tidligere|tidlegare|sendte|sendt|skrev"
      + #"|skreiv|ba|bad|bedt|sto|stod|var|skulle|måtte|purr[\p{L}\p{N}]{0,30}|påminn[\p{L}\p{N}]{0,30})"#
      + wordEnd)
  /// The same, only before the period: this letter may itself be "varselet" of the sentence
  /// before.
  private static let cited = regex(
    wordStart
      + #"(?:ifølge|i følge|i henhold til|[\p{L}\p{N}]{0,30}varselet)"#
      + wordEnd)
  /// Full dates are compared with the letter's own; here a date after "av" or without its year.
  private static let datedLetter = regex(
    #"(?:brev|varsel|vedtak|krav|faktura)[\p{L}\p{N}]{0,30}(?: [\p{L}\p{N}]{1,30}){0,6}"#
      + #" (?:(?:av|datert|den) [0-9]|[0-9]{1,2}\. ?(?:(?:0?[1-9]|1[0-2])(?!\.?[0-9])"#
      + #"|(?:jan|feb|mars|apr|mai|jun|jul|aug|sep|okt|nov|des)[\p{L}\p{N}]{0,6}"#
      + wordEnd
      + "(?! ?[0-9]{4})))")

  /// A sentence nearby that starts the same limit elsewhere.
  private static let limit = regex(
    wordStart
      + #"(?:[\p{L}\p{N}]{0,30}frist[\p{L}\p{N}]{0,5}|klagetid[\p{L}\p{N}]{0,5}|begynner|starter|startar|byrjar|løper"#
      + "|regnes|reknast|(?:den|denne|tiden|tida) (?:beregnes|bereknast|telles|teljast|gjelder|gjeld|går))"
      + wordEnd)
  /// The word before "frist" tells which limit it is; "klagetid" is "klagefrist".
  private static let limitName = regex(
    wordStart
      + #"(?:([\p{L}\p{N}]{0,30})frist[\p{L}\p{N}]{0,5}|klagetid[\p{L}\p{N}]{0,5})"#
      + wordEnd)
  private static let starts = regex(
    wordStart
      + "(?:"
      + startWord
      + "|"
      + receipt
      + #"|(?:er|blir) utsatt|ny [\p{L}\p{N}]{0,30}frist er)"#
      + wordEnd)

  /// A full stop after an abbreviation or a day number ("3. november") ends no sentence.
  private static let sentenceEnd = regex(
    "(?<![ (]jf)(?<![ (]jfr)(?<![ (]fvl)(?<![ (]forvl)(?<![ (]kap)(?<![ (]nr)(?<![ (]ca)"
      + "(?<![ (]pkt)(?<![ (]kl)(?<![ (]evt)(?<![ (]evtl)(?<![ (]jan)(?<![ (]feb)(?<![ (]mar)"
      + "(?<![ (]apr)(?<![ (]jun)(?<![ (]jul)(?<![ (]aug)(?<![ (]sep)(?<![ (]sept)(?<![ (]okt)"
      + "(?<![ (]nov)(?<![ (]des)(?<![ (][0-9])(?<![ (][0-9][0-9])"
      + "(?<!^[0-9])(?<!^[0-9][0-9])[.!?](?= )")
  /// Longer than any sentence of a letter; it also bounds the work on hostile text. Counted
  /// in Unicode scalars, as in Python.
  private static let maxSentence = 1500

  private static func regex(_ pattern: String) -> NSRegularExpression {
    // The patterns are literals fixed at build time.
    try! NSRegularExpression(pattern: pattern)
  }

  /// True when the letter says the first period in `quote` runs from its own date. Every
  /// place where the quote occurs must have an accepted shape, and nothing beside it may
  /// name another start, another length or a letter older than `letterDate`.
  static func startsAtLetterDate(
    _ quote: String, in text: RedactedText, letterDate: DateComponents
  ) -> Bool {
    let nq = QuoteNormaliser.normalise(quote)
    let nt = QuoteNormaliser.normalise(text.value) as NSString
    var found = nt.range(of: nq, options: .literal)
    guard let period = NorwegianDates.periodRange(inNormalised: nq), found.location != NSNotFound
    else { return false }
    let sentences = sentences(in: nt)
    while found.location != NSNotFound {
      let here = NSRange(location: found.location + period.location, length: period.length)
      guard startsHere(nt, sentences, here, letterDate) else { return false }
      let next = found.location + 1
      found = nt.range(
        of: nq, options: .literal, range: NSRange(location: next, length: nt.length - next))
    }
    return true
  }

  /// The same question for one period in the letter.
  private static func startsHere(
    _ nt: NSString, _ sentences: [NSRange], _ period: NSRange, _ letterDate: DateComponents
  ) -> Bool {
    let end = NSMaxRange(period)
    guard let own = sentences.firstIndex(where: { end <= NSMaxRange($0) }) else { return false }
    let near = max(0, own - 2)..<min(sentences.count, own + 3)
    if near.contains(where: { part(nt, sentences[$0]).unicodeScalars.count > maxSentence }) {
      return false
    }
    let start = sentences[own].location
    let before = part(nt, NSRange(location: start, length: period.location - start))
    guard has(lead, before), !has(Self.before, before),
      let ownDate = first(periodFromOwnDate, nt, from: end),
      let tail = first(tail, nt, from: NSMaxRange(ownDate))
    else { return false }
    let rest = NSMaxRange(tail)
    if has(after, part(nt, NSRange(location: rest, length: NSMaxRange(sentences[own]) - rest))) {
      return false
    }
    if !part(nt, ownDate).contains(" dette ") {
      if has(cited, before) { return false }
      let previous = own > 0 ? part(nt, sentences[own - 1]) : ""
      for s in [previous, before] {
        if has(retold, s) || has(datedLetter, s) { return false }
        if NorwegianDates.dates(in: s).contains(where: { NorwegianDates.isBefore($0, letterDate) })
        {
          return false
        }
      }
    }
    let length = NorwegianDates.period(in: part(nt, period))
    let ownSentence = part(nt, sentences[own])
    return !near.contains {
      $0 != own && startsElsewhere(part(nt, sentences[$0]), length, ownSentence)
    }
  }

  /// True when `sentence` starts the limit of the sentence `own` elsewhere or gives it another
  /// length. Another limit with a period of its own does neither.
  private static func startsElsewhere(
    _ sentence: String, _ period: DateComponents?, _ own: String
  ) -> Bool {
    guard has(limit, sentence) else { return false }
    let s = sentence as NSString
    if let found = NorwegianDates.periodRange(inNormalised: sentence),
      NorwegianDates.period(in: sentence) != period
    {
      let names = limitName.matches(in: sentence, range: NSRange(location: 0, length: s.length))
      if names.contains(where: { isNamed($0.range(at: 1), s, own) }) { return true }
      let head = s.substring(to: found.location)
      if has(lead, head), !has(starts, head),
        !has(limit, s.substring(from: NSMaxRange(found)))
      {
        return false
      }
    }
    return starts.matches(in: sentence, range: NSRange(location: 0, length: s.length))
      .contains { first(atOwnDate, s, from: $0.range.location) == nil }
  }

  /// True when `own` is about this limit: "klagefrist" and "klage". A bare "frist", in
  /// either sentence, may be any limit.
  private static func isNamed(_ kind: NSRange, _ sentence: NSString, _ own: String) -> Bool {
    let o = own as NSString
    let limits = limitName.matches(in: own, range: NSRange(location: 0, length: o.length))
    if limits.contains(where: {
      $0.range(at: 1).location != NSNotFound && $0.range(at: 1).length == 0
    }) {
      return true
    }
    let name =
      kind.location == NSNotFound
      ? "klage" : String(String.UnicodeScalarView(part(sentence, kind).unicodeScalars.prefix(5)))
    return name.isEmpty || o.range(of: name, options: .literal).location != NSNotFound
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

  private static func has(_ re: NSRegularExpression, _ s: String) -> Bool {
    first(re, s as NSString, from: 0) != nil
  }

  private static func first(_ re: NSRegularExpression, _ s: NSString, from: Int) -> NSRange? {
    let rest = NSRange(location: from, length: s.length - from)
    // Lookarounds see the text outside the range, as in Python's `pattern.match(s, pos)`.
    return re.firstMatch(in: s as String, options: .withTransparentBounds, range: rest)?.range
  }

  /// Empty when the range is: the tail may reach past the end of the sentence.
  private static func part(_ s: NSString, _ range: NSRange) -> String {
    range.length > 0 ? s.substring(with: range) : ""
  }
}

/// Whether a letter names a counted time limit at all, wherever it starts (rulings P203, P208,
/// P209 and P211). This gives no date, so the proxy's `anchor.py` has no part of it yet.
extension DeadlineAnchor {
  /// Straight before the period: "innen 3 uker", "Klagefrist: 6 uker".
  private static let limitBefore = regex(
    "(?:" + wordStart + "(?:innen|innan|senest|seinast)"
      + "|(?:frist(?:en|er|a)?|klagetid(?:en|a)?) ?[:-]?) ?" + textEnd)
  /// Straight before the period, and a limit only with more: "Saksbehandlingstiden er 4 uker".
  private static let linkBefore = regex(wordStart + "(?:er|på|har) " + textEnd)
  /// "Du har 3 uker på deg", "Du har 14 dager til å betale"
  private static let have = regex(wordStart + "har " + textEnd)
  private static let toAct = regex(
    "^ (?:på (?:deg|dere|dykk)|(?:(?:til|med|på|for) )?å|til rådighet)" + wordEnd)
  /// Counts like "frist": "Betalingstiden er 14 dager", "Tiden for å klage er 3 uker". Not
  /// "saksbehandlingstiden" or "oppsigelsestiden".
  private static let timeToAct = regex(
    wordStart + "(?:(?:svar|betalings)tid(?:en|a)?|ti(?:d|den|da) for å)" + wordEnd)
  private static let english = regex(
    wordStart + "within (?:[0-9]{1,3}|one|two|three|four|five|six|eight|ten|fourteen|thirty) "
      + "(?:calendar |working |business )?(?:day|week|month)s?" + wordEnd)

  static func namesCountedLimit(in text: RedactedText) -> Bool {
    let nt = QuoteNormaliser.normalise(text.value) as NSString
    if has(english, nt as String) { return true }
    let periods = NorwegianDates.periodRanges(inNormalised: nt as String)
    if periods.isEmpty { return false }
    let sentences = sentences(in: nt)
    var own = 0
    // Asked once for each sentence, however many periods it has.
    var namesLimit: Bool?
    for period in periods {
      while own + 1 < sentences.count, NSMaxRange(sentences[own]) <= period.location {
        own += 1
        namesLimit = nil
      }
      // Longer than any of the words, so that none is cut into another.
      let start = max(0, period.location - 20)
      let before = part(nt, NSRange(location: start, length: period.location - start))
      if has(limitBefore, before) { return true }
      guard has(linkBefore, before) else { continue }
      let end = NSMaxRange(period)
      // Longer than any of the words of `toAct`.
      let behind = part(nt, NSRange(location: end, length: min(16, nt.length - end)))
      if has(have, before), has(toAct, behind) { return true }
      if namesLimit == nil {
        let sentence = part(nt, sentences[own])
        namesLimit = has(limitName, sentence) || has(timeToAct, sentence)
      }
      if namesLimit == true { return true }
    }
    return false
  }
}
