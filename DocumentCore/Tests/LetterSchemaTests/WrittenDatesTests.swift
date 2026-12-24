import Foundation
import Redaction
import Testing

@testable import LetterSchema

/// `day.month.year`, with "-" for what the text does not say, "?" before a date that is only
/// possible and "~" after a year taken from the next date.
private func shown(_ date: WrittenDates.Found) -> String {
  let day = date.day.map(String.init) ?? "-"
  let year = date.year.map { "\($0.value)" + ($0.isInherited ? "~" : "") } ?? "-"
  return (date.standing == .possible ? "?" : "") + "\(day).\(date.month).\(year)"
}

private func dates(_ text: String) -> [String] {
  WrittenDates.find(in: text).filter { $0.standing > .notADate }.map(shown)
}

/// The sentences proposed as a list shared with the proxy (Task 15b report).
private let sentences: [(String, [String])] = [
  // Norwegian
  ("Svar innen 23.01.2027.", ["23.1.2027"]),
  ("Svar innen 23.1.27.", ["23.1.27"]),
  ("Svar innen 23. 01. 2027.", ["23.1.2027"]),
  ("Svar innen 23/1-2027 eller 24/1-27.", ["23.1.2027", "24.1.27"]),
  ("Svar innen 23-01-2027.", ["23.1.2027"]),
  ("Skjemaet er datert 23 01 2027.", ["?23.1.2027"]),
  ("Du må svare innen 23. januar 2027.", ["23.1.2027"]),
  ("Du må svare innen 23. januar.", ["23.1.-"]),
  ("Møtet er lørdag 23 januar kl. 10.00.", ["23.1.-"]),
  ("Møtet er 23.januar 2027", ["23.1.2027"]),
  ("Møtet er 23. jan. 2027", ["23.1.2027"]),
  ("Møtet er 5. des. klokken 09.10.", ["5.12.-"]),
  ("Fristen er den tjuetredje januar.", ["23.1.-"]),
  ("Fristen er første mars 2027.", ["1.3.2027"]),
  ("Brevet gjelder 1. og 15. januar.", ["1.1.-", "15.1.-"]),
  ("Brevet gjelder 1., 8. og 15. januar 2027.", ["1.1.2027~", "8.1.2027~", "15.1.2027"]),
  ("Fra 1. til og med 15. januar 2027.", ["1.1.2027~", "15.1.2027"]),
  ("Fra 1.–15. januar", ["1.1.-", "15.1.-"]),
  ("Fra 1. januar til 15. februar 2027.", ["1.1.2027~", "15.2.2027"]),
  ("Fra 15. desember til 15. januar 2027.", ["15.12.2026~", "15.1.2027"]),
  ("Perioden 01.01–31.12.2026", ["1.1.2026~", "31.12.2026"]),
  ("Fra 1. til 15.01.2027", ["1.1.2027~", "15.1.2027"]),
  ("Frist: 23.01", ["23.1.-"]),
  ("Tirsdag 19.01 kl. 10.00", ["19.1.-"]),
  ("Pengene kommer 31.01.", ["31.1.-"]),
  ("Pengene kommer 23/1.", ["?23.1.-"]),
  ("Pengene kommer i januar 2027.", ["-.1.2027"]),
  ("Pengene kommer i januar.", ["-.1.-"]),
  ("Pengene kommer i januar og februar 2027.", ["-.1.2027~", "-.2.2027"]),
  ("Møtet er 15. januar 10 personer kommer.", ["15.1.-"]),
  ("Betal innen 15. januar 2000 kroner.", ["15.1.-"]),
  ("Betal innen 15. januar 2027 kr 500.", ["15.1.2027"]),
  ("Betal innen 23.01 kr 500.", ["23.1.-"]),
  ("Fristen er 31. februar 2027.", ["31.2.2027"]),
  ("Møtet er 6. febr. 2027 eller 7. febr.", ["6.2.2027", "7.2.-"]),
  ("Fristen er 24. 01.", ["24.1.-"]),
  ("Svar innen 24/ 1.", ["24.1.-"]),
  ("Fristen er 11.01.", ["11.1.-"]),
  ("Fristen er den sjuande januar.", ["7.1.-"]),
  ("Fristen er fyrste februar, tiande mars eller tjuefyrste mai.", ["1.2.-", "10.3.-", "21.5.-"]),
  ("Fristen er femtande, attande eller tjuande juni.", ["15.6.-", "18.6.-", "20.6.-"]),
  ("Fristen er åttande juli.", ["8.7.-"]),
  ("Betal den første i august og den andre i september.", ["-.8.-", "-.9.-"]),
  ("Fristen er den første august.", ["1.8.-"]),
  ("Fristen er den femte i januar.", ["5.1.-"]),
  // English
  ("Reply by 23 January 2027.", ["23.1.2027"]),
  ("Reply by January 23, 2027.", ["23.1.2027"]),
  ("Reply by Jan. 23, 2027.", ["23.1.2027"]),
  ("Reply by the 23rd of January.", ["23.1.-"]),
  ("Reply by January 23rd.", ["23.1.-"]),
  ("Reply by the 23rd day of January 2027.", ["23.1.2027"]),
  ("Reply by the twenty-third of January.", ["23.1.-"]),
  ("Reply by 23-Jan-27.", ["23.1.27"]),
  ("Reply by 23 Jan '27.", ["23.1.27"]),
  ("Reply by 1/23/2027.", ["23.1.2027"]),
  ("Reply by 2027-01-23.", ["23.1.2027"]),
  ("Reply by 2027-01-23T12:00.", ["23.1.2027"]),
  ("Reply by 2027 January 23.", ["23.1.2027"]),
  ("Come between 1 and 15 January.", ["1.1.-", "15.1.-"]),
  ("Come on January 1–15, 2027.", ["1.1.2027~", "15.1.2027"]),
  ("Come on January 5 and February 3.", ["5.1.-", "3.2.-"]),
  ("Come on 5 May or in May.", ["5.5.-", "-.5.-"]),
  ("Come from 1 January-15 February.", ["1.1.-", "15.2.-"]),
  ("Case TEST-01, 15 January. Call 12 34 56 78, 16 January.", ["15.1.-", "16.1.-"]),
  ("It covers December 2026.", ["-.12.2026"]),
  ("The first is due August 20 and the second is due September 24.", ["20.8.-", "24.9.-"]),
  ("Pay by August 20, and the second by September 24.", ["20.8.-", "24.9.-"]),
  ("You pay the first in August and the second in September.", ["-.8.-", "-.9.-"]),
  ("Reply by the first of August.", ["1.8.-"]),
  ("Pay the first now, or the second and 15 January.", ["15.1.-"]),
  ("Pay on the first and 15.01.2027.", ["15.1.2027"]),
  ("Reply by the first day in August.", ["1.8.-"]),
  ("The first and second of August.", ["1.8.-", "2.8.-"]),
  ("Reply no later than May.", ["-.5.-"]),
  ("The deadline is May.", ["-.5.-"]),
  ("Rent for May comes next May.", ["-.5.-", "-.5.-"]),
  ("Item 3 January 23, 2027 is due.", ["3.1.-", "?23.1.2027"]),
  ("Reply by 15, January 2027.", ["?15.1.2027"]),
  ("Reply by 5, 15 January.", ["?5.1.-", "15.1.-"]),
  // Somali
  ("Jawaab ka hor Janaayo 23, 2027.", ["23.1.2027"]),
  ("Jawaab ka hor 23 Janaayo 2027.", ["23.1.2027"]),
  ("Jawaab ka hor 23-ka Janaayo.", ["23.1.-"]),
  ("Jawaab ka hor 23ka bisha Janaayo ee sannadka 2027.", ["23.1.2027"]),
  ("Jawaab ka hor bisha Janaayo 23-keeda.", ["23.1.-"]),
  ("Kulanku waa 1-da iyo 15-ka Febraayo.", ["1.2.-", "15.2.-"]),
  ("Kulanku waa kowda Maarso.", ["1.3.-"]),
  ("Kulanku waa labaatan iyo saddexda Sebteembar 2027-ka.", ["23.9.2027"]),
  ("Lacagtu waxay imaanaysaa Diseembar 2026.", ["-.12.2026"]),
  ("Lacagtu waxay imaanaysaa bisha Maayo.", ["-.5.-"]),
  ("Jawaab ka hor 23-ka bisha koowaad 2027.", ["23.1.2027"]),
  ("Jawaab ka hor 23ka bisha 1-aad.", ["23.1.-"]),
  ("Jawaab ka hor 5-ta bisha laba iyo tobnaad.", ["5.12.-"]),
  ("Laba iyo labaatanka Juun iyo soddonka Abriil.", ["22.6.-", "30.4.-"]),
  ("Laga bilaabo 5 Nofeembar ilaa 3 Diseembar 2026.", ["5.11.2026~", "3.12.2026"]),
  ("Qaybta koowaad Agoosto 20, qaybta labaad Sebtembar 24.", ["20.8.-", "24.9.-"]),
  ("Bixi lacagta labaad bisha Sebtembar.", ["-.9.-"]),
  ("Lacagtu waxay imaanaysaa Oktoobarta.", ["-.10.-"]),
  // Spelling and hidden characters
  ("Svar innen 23. janaur 2027.", ["23.1.2027"]),
  ("Svar innen 23. januari 2027.", ["23.1.2027"]),
  ("Svar innen 23.\u{200B}01.\u{200E}2027.", ["23.1.2027"]),
  ("Svar innen ٢٣.٠١.٢٠٢٧.", ["23.1.2027"]),
  ("SVAR INNEN 23. JANUAR 2027", ["23.1.2027"]),
  ("Svar innen 23.\u{00A0}januar\n2027", ["23.1.2027"]),
  ("Reply by 2027\u{2011}01\u{2011}23.", ["23.1.2027"]),
  // Amounts after a month
  ("Renter for mars 12,50 kroner.", ["-.3.-"]),
  ("Renter for mars 28.50 kroner.", ["-.3.-"]),
  ("In March 35,00 kroner was added.", ["-.3.-"]),
  ("In January 9,120 kroner, in February 9.340 kroner.", ["-.1.-", "-.2.-"]),
  ("Reply by January 9,2027.", ["9.1.2027"]),
  // Not dates
  ("Svar i dag eller innen 6 uker.", []),
  ("Send meldekort hver 14. dag.", []),
  ("Møtet er klokken 09.10.", []),
  ("Åpent kl. 09.10–15.10.", []),
  ("Åpent 09.00–15.10.", []),
  ("Open at 10:05, closed at 3.10 pm.", []),
  ("Saacadda 09.10 subaxnimo.", []),
  ("Beløpet er 12.10 kr, kr 11.10 og 1.180 kroner.", []),
  ("Beløpet er 3 200,00 kr eller 2.5 prosent.", []),
  ("Etter folketrygdloven § 21-12 og § 21.12.", []),
  ("Se punkt 3.4 på side 2/3.", []),
  ("Ring 12 34 56 78 eller 22.01.20.27.", []),
  ("Kontonummer 4506.07.10100, KID 01020312345", []),
  ("Saksnummer SAK-2026-TEST-01 for 2025.", []),
  ("Kundeservice er åpen 24/7.", []),
  ("You may call. The first may be paid later.", []),
  ("This may take time. What it is for may be unclear.", []),
  ("Ma bixin maayo.", []),
  ("Lacagtu waa 1 180 karoon bishii labaad, 20-ka bil kasta.", []),
  ("From 3 to 5 days, 2 children and 4 people.", []),
]

@Suite struct WrittenDatesTests {
  @Test(arguments: sentences.indices)
  func sentence(_ index: Int) {
    let (text, expected) = sentences[index]
    #expect(dates(text) == expected, "\(text)")
  }

  /// A case number in the letter with a date inside does not prove that date in words.
  @Test func aReferenceIsOnlyPossiblyADate() {
    #expect(dates("SAK-2027-01-23") == ["?23.1.2027"])
    #expect(dates("Sak 12/2026") == ["?-.12.2026"])
    #expect(dates("Saksnummer 23.01.2027") == ["?23.1.2027"])
    #expect(dates("Saksnr. 2027-01-23") == ["?23.1.2027"])
    // A label weakens only what stands on its own line.
    #expect(dates("Dato: Saksnummer:\n10.12.2026 SAK-2026-TEST-01") == ["10.12.2026"])
    #expect(dates("Vår ref.\n2026-12-10") == ["10.12.2026"])
    #expect(dates("Vår ref.\n10.12.26") == ["10.12.26"])
    #expect(dates("Rom 3\nJanuar 2027") == ["-.1.2027"])
    #expect(dates("Antall 3\njanuar 2027") == ["?3.1.2027"])
  }

  /// Every spelling the app itself writes, on every day of a year.
  @Test func everyDayInTheFormatsOfTheApp() throws {
    let calendar = NorwegianDates.calendar
    let start = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
    var missed = 0
    var count = 0
    for language in ["so", "nb", "nn", "en", "en_GB"] {
      for style in [DateFormatter.Style.medium, .long, .full] {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: language)
        formatter.dateStyle = style
        for offset in 0..<365 {
          let date = try #require(calendar.date(byAdding: .day, value: offset, to: start))
          let parts = calendar.dateComponents([.month, .day], from: date)
          let expected = "\(parts.day ?? 0).\(parts.month ?? 0).2027"
          count += 1
          if dates("Aa \(formatter.string(from: date)) bb.") != [expected] { missed += 1 }
        }
      }
    }
    #expect(count == 5 * 3 * 365)
    #expect(missed == 0)
  }

  /// A word that never ends must not take more than linear time.
  @Test func oneEndlessWord() {
    func time(_ length: Int) -> Double {
      let text = String(repeating: "x", count: length)
      return (0..<3).map { _ in processorSeconds { _ = WrittenDates.find(in: text) } }.min() ?? 0
    }
    #expect(time(400_000) < time(50_000) * 16 + 0.02)
  }

  @Test func linearOnALongLetter() {
    let hard = [
      "1, 2 og 3 ", "1.1, 2.2 og ", "januar og ", "1. januar, ", "2027-01-23 - ", "jjjjjjjanuar ",
      "1.", "1.1.", "- ", "iyo ", "x", "kow iyo ", "23. of the of the ", "januar the the the ",
      "Dato Frist\n1.1.2027 2.1.2027\n", "Frist\n1.1.2027 1\n", "Frist\n", "Frist ", "1.1.2027\n",
    ]
    for piece in hard {
      func time(_ length: Int) -> Double {
        let text = String(String(repeating: piece, count: length / piece.count + 1).prefix(length))
        return (0..<3).map { _ in processorSeconds { _ = WrittenDates.find(in: text) } }.min() ?? 0
      }
      let short = time(10_000)
      let long = time(40_000)
      #expect(long < 2, "\(piece)")
      // Four times the text; quadratic work would take sixteen times as long.
      #expect(long < short * 9 + 0.02, "\(piece)")
    }
  }
}

/// Time of this thread only, so that other work on the Mac does not count.
func processorSeconds(_ work: () -> Void) -> Double {
  let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
  work()
  return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e9
}

// MARK: - A second reader

/// Finds dates with regular expressions, one for each way of writing, and removes what it found.
/// Shares nothing with `WrittenDates`. It knows only the ways that `RandomText` writes.
private enum Oracle {
  static let months: [(String, Int)] = [
    ("januar|january|janaayo|jan", 1), ("februar|february|febraayo|feb", 2),
    ("mars|march|maarso|mar", 3), ("april|abriil|apr|abr", 4), ("mai|may|maayo", 5),
    ("juni|june|juun|jun", 6), ("juli|july|luulyo|jul|lul", 7),
    ("august|agosto|aug|ogs", 8), ("september|sebtembar|sebteembar|sep|seb", 9),
    ("oktober|october|oktoobar|okt|oct", 10), ("november|noofeembar|nov|nof", 11),
    ("desember|december|diseembar|des|dec|dis", 12),
  ]
  static let name = "(" + months.map(\.0).joined(separator: "|") + ")"
  static let link = #"\s*(?:og|and|to|til|iyo|ilaa|–|-)\s*"#
  static let day = #"(\d{1,2})(?:\.|st|nd|rd|th|-?ka|-?da)?"#
  static let gap = #"\s*(?:-|of|bisha)?\s*"#

  /// `year` is group 0 when the form has none.
  static let forms: [(String, days: [Int], month: Int, year: Int)] = [
    (#"(?<![\d.])(\d{4})-(\d{2})-(\d{2})(?![\d])"#, [3], 2, 1),
    (#"(?<![\d.])(\d{1,2})[./](\d{1,2})[./-](\d{4}|\d{2})(?![\d])"#, [1], 2, 3),
    (#"(?<![\d.])\#(day)\#(link)\#(day)\#(gap)\#(name)\b\.?,?\s*(\d{4})\b"#, [1, 2], 3, 4),
    (#"(?<![\d.])\#(day)\#(link)\#(day)\#(gap)\#(name)\b"#, [1, 2], 3, 0),
    (#"(?<![\d.])\#(day)\#(gap)\#(name)\b\.?,?[\s-]*(\d{4})\b"#, [1], 2, 3),
    (#"(?<![\d.])\#(day)\#(gap)\#(name)\b"#, [1], 2, 0),
    (#"\b\#(name)\s+\#(day),?\s*(\d{4})\b"#, [2], 1, 3),
    (#"\b\#(name)\s+\#(day)(?![\d:])"#, [2], 1, 0),
    (#"\b\#(name)\s+(\d{4})\b"#, [], 1, 2),
  ]
  static let expressions = forms.map {
    (try! NSRegularExpression(pattern: $0.0, options: .caseInsensitive), $0.1, $0.2, $0.3)
  }

  static func dates(_ text: String) -> [String] {
    var rest = text
    var out: [String] = []
    for (expression, days, month, year) in expressions {
      while let match = expression.firstMatch(
        in: rest, range: NSRange(rest.startIndex..., in: rest))
      {
        func group(_ n: Int) -> String {
          Range(match.range(at: n), in: rest).map { String(rest[$0]) } ?? ""
        }
        let written = group(month).lowercased()
        let number =
          Int(written)
          ?? months.first { $0.0.split(separator: "|").contains(Substring(written)) }?.1 ?? 0
        let printed = year == 0 ? "-" : String(Int(group(year)) ?? 0)
        for day in days.isEmpty ? ["-"] : days.map({ String(Int(group($0)) ?? 0) }) {
          out.append("\(day).\(number).\(printed)")
        }
        guard let range = Range(match.range, in: rest) else { break }
        rest.replaceSubrange(range, with: " ¤ ")
      }
    }
    return out.sorted()
  }
}

/// Texts put together from ways of writing a date and from numbers that are none.
private struct RandomText {
  var random: SeededRandom

  mutating func next() -> (text: String, dates: [String]) {
    var text = ""
    var dates: [String] = []
    for _ in 0..<Int.random(in: 1...8, using: &random) {
      if Bool.random(using: &random) {
        text += Self.others.randomElement(using: &random)!
      } else {
        let (written, named) = date()
        text += written
        dates += named
      }
      text += Self.between.randomElement(using: &random)!
    }
    return (text, dates.sorted())
  }

  private static let between = [" abc ", ". Det er ", ", waa ", "; the ", "\nog så ", " (x) "]
  private static let others = [
    "kl. 09.10", "klokken 10.05", "10:05", "1 180 kroner", "3 200,00 kr", "kr 12.10",
    "12 34 56 78", "SAK-2026-TEST-01", "§ 21-12", "6 uker", "14 days", "hver 14. dag", "2027",
    "100 prosent", "4506.07.10100", "you may ask", "saacadda 09.10", "i dag",
  ]

  private mutating func date() -> (String, [String]) {
    let day = Int.random(in: 1...31, using: &random)
    let other = Int.random(in: 1...31, using: &random)
    let month = Int.random(in: 1...12, using: &random)
    let year = Int.random(in: 2020...2035, using: &random)
    let spellings = Oracle.months[month - 1].0.split(separator: "|").map(String.init)
    var name = spellings.randomElement(using: &random)!
    if Bool.random(using: &random) { name = name.capitalized }
    let two = { (n: Int) in n < 10 ? "0\(n)" : "\(n)" }
    let full = "\(day).\(month).\(year)"
    let bare = "\(day).\(month).-"
    switch Int.random(in: 0..<16, using: &random) {
    case 0: return ("\(two(day)).\(two(month)).\(year)", [full])
    case 1: return ("\(day).\(month).\(year % 100)", ["\(day).\(month).\(year % 100)"])
    case 2: return ("\(year)-\(two(month))-\(two(day))", [full])
    case 3: return ("\(day). \(name) \(year)", [full])
    case 4: return ("\(day). \(name)", [bare])
    case 5: return ("\(day) \(name) \(year)", [full])
    case 6: return ("\(name) \(day), \(year)", [full])
    case 7: return ("\(name) \(day)", [bare])
    case 8: return ("\(day)th of \(name)", [bare])
    case 9: return ("\(day)-ka \(name) \(year)", [full])
    case 10: return ("\(day)ka bisha \(name)", [bare])
    case 11: return ("\(day)-\(name)-\(year)", [full])
    case 12: return ("\(day). og \(other). \(name)", [bare, "\(other).\(month).-"])
    case 13: return ("\(day)–\(other) \(name) \(year)", [full, "\(other).\(month).\(year)"])
    case 14: return ("\(two(day))/\(two(month))/\(year)", [full])
    default: return ("\(name) \(year)", ["-.\(month).\(year)"])
    }
  }
}

/// The same texts on every run.
struct SeededRandom: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

@Suite struct TwoReadersTests {
  @Test func bothReadersFindTheSameDates() {
    var texts = RandomText(random: SeededRandom(state: 15))
    var different: [String] = []
    var oracleWrong: [String] = []
    var count = 0
    for _ in 0..<5_000 {
      let (text, named) = texts.next()
      count += named.count
      let found = dates(text).map { $0.filter { $0 != "?" && $0 != "~" } }.sorted()
      if Oracle.dates(text) != named { oracleWrong.append(text) }
      if found != named { different.append("\(text) => \(found) not \(named)") }
    }
    #expect(count > 10_000)
    #expect(different.count == 0, "\(different.prefix(12).joined(separator: "\n"))")
    #expect(oracleWrong.count == 0, "\(oracleWrong.prefix(5).joined(separator: "\n"))")
  }
}
