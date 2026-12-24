import Foundation
import LetterPipeline
import LetterSchema
import Schema
import Testing

/// Ruling P123 through the whole pipeline, on the synthetic letters: an explanation that names
/// a date the letter does not prove shows no AI text, and one that names only proven dates is
/// left alone.
@Suite struct UnprovenDatesTests {
  /// All but L20, whose expected answer is low confidence already.
  private static let ids = Letter.ids.filter { $0 != "L20" }

  /// 23 ways of writing for each letter, 437 answers in all, each wrong in one text only.
  @Test(arguments: ids)
  func aWrongDateIsCaughtInEveryTextAndEveryWay(id: String) throws {
    let letter = try Letter(id)
    let prepared = LetterPipeline.prepare(letter.document)
    let printed = PrintedDate.all(in: prepared.text.value)
    let answer = try letter.answer()
    #expect(LetterPipeline.variant(of: answer) != .lowConfidenceA)
    let base = try #require(printed.first)
    var missed: [String] = []
    for (language, ways) in Self.ways {
      let places = Place.all(language, in: answer)
      #expect(places.count <= ways.count, "a text of \(language) is never tried")
      for (index, way) in ways.enumerated() {
        let wrong = base.neighbours(notIn: printed, sharingDayAndMonth: way.hasYear)
        let sentence = Self.frame(language, way.write(wrong[index % wrong.count]))
        let changed = try places[index % places.count].setting(sentence, in: answer)
        let result = LetterPipeline.conclude(.valid(changed), for: prepared)
        if result.variant != .lowConfidenceA || result.explanation?.confidence != .low
          || result.explanation?.confidenceReasons.contains(.quoteNotFound) != true
        {
          missed.append(sentence)
        }
      }
    }
    #expect(missed.isEmpty, "\(missed)")
  }

  /// Every date of the letter in every way of writing, over 1 800 sentences in all, beside a
  /// time, an amount, a case number or a period. One answer carries one sentence per language.
  @Test(arguments: ids)
  func aCorrectExplanationIsKept(id: String) throws {
    let letter = try Letter(id)
    let prepared = LetterPipeline.prepare(letter.document)
    let text = prepared.text.value
    let answer = try letter.answer()
    var dates = PrintedDate.all(in: text)
    if let deadline = answer.deadline.flatMap(PrintedDate.init(iso:)) { dates.append(deadline) }
    let numbers = Self.otherNumbers(in: text)
    let sentences = Self.ways.map { language, ways in
      ways.enumerated().flatMap { index, way in
        dates.enumerated().map { n, date in
          Self.frame(language, way.write(date)) + " Aa \(numbers[(n + index) % numbers.count])."
        }
      }
    }
    #expect(sentences.reduce(0) { $0 + $1.count } >= 23)
    var lost: [[String]] = []
    for n in 0..<(sentences.map(\.count).max() ?? 0) {
      var changed = answer
      var tried: [String] = []
      for ((language, _), all) in zip(Self.ways, sentences) where n < all.count {
        let places = Place.all(language, in: answer)
        changed = try places[n % places.count].setting(all[n], in: changed)
        tried.append(all[n])
      }
      if LetterPipeline.conclude(.valid(changed), for: prepared).explanation != changed {
        lost.append(tried)
      }
    }
    #expect(lost.isEmpty, "\(lost.count): \(lost.prefix(5))")
  }

  /// Ruling P132: the letter's own date is printed in it and is no time limit. The deadline is one.
  @Test(arguments: ids)
  func aTimeLimitIsTheDeadlineAndNotTheDateOfTheLetter(id: String) throws {
    let letter = try Letter(id)
    let prepared = LetterPipeline.prepare(letter.document)
    let answer = try letter.answer()
    let own = try #require(answer.letterDate.flatMap(PrintedDate.init(iso:)))
    let deadline = answer.deadline.flatMap(PrintedDate.init(iso:))
    for (key, phrases, months) in [
      (
        "nb_easy", ["Svar innen %.", "Svar senest fredag %.", "Svar før %.", "Fristen er %."],
        Self.nb
      ),
      (
        "nb_easy", ["Svar innan %.", "Svar seinast %.", "Klagefristen for vedtaket er %."], Self.nb
      ),
      (
        "en", ["Reply by %.", "Reply before %.", "Reply no later than %.", "Deadline: %."], Self.en
      ),
      (
        "so", ["Ku jawaab ka hor %.", "Ku jawaab % ka hor.", "Ku jawaab ugu dambayn %."], Self.so
      ),
      ("so", ["Waqtiga kama dambaysta ah waa %."], Self.so),
    ] {
      let place = Place(key: "summary_\(key)", item: nil)
      for phrase in phrases {
        func variant(_ date: PrintedDate) throws -> ResultVariant {
          let dot = key == "nb_easy" ? "." : ""
          let written = "\(date.day)\(dot) \(months[date.month - 1]) \(date.year)"
          let changed = try place.setting(phrase.replacing("%", with: written), in: answer)
          return LetterPipeline.conclude(.valid(changed), for: prepared).variant
        }
        #expect(try variant(own) == .lowConfidenceA, "\(phrase)")
        if let deadline {
          #expect(try variant(deadline) == LetterPipeline.variant(of: answer), "\(phrase)")
        }
      }
    }
  }

  /// What the reviewer saw: the deadline falls because its quote does not prove it, and the
  /// texts still name it.
  @Test func aFallenDeadlineIsNotNamedInTheTexts() throws {
    let letter = try Letter("L06")
    let prepared = LetterPipeline.prepare(letter.document)
    let summary = "This letter is from Skatteetaten. You must answer before 23 January 2027."
    let answer = try letter.answer(changing: [
      "deadline": "2027-01-23", "summary_en": summary,
    ])
    let result = LetterPipeline.conclude(.valid(answer), for: prepared)
    #expect(result.explanation?.deadline == nil)
    #expect(result.variant == .lowConfidenceA)

    // A saved letter is not checked again, so what is saved must carry the outcome.
    let saved = try JSONEncoder().encode(try #require(result.explanation))
    let opened = try SchemaDecoding.decode(LetterExplanation.self, from: saved)
    #expect(LetterResult(alreadyGuarded: opened).variant == .lowConfidenceA)
  }

  /// Rulings P199 and P203: the letter's own date is no time limit, beside one with a day (L06)
  /// and beside a counted one (L01). The reader is sent to the letter, and the texts stay unless
  /// they say the same.
  @Test(arguments: ["L01", "L06"])
  func theLettersOwnDateIsNoDeadline(id: String) throws {
    let letter = try Letter(id)
    let prepared = LetterPipeline.prepare(letter.document)
    let own = try letter.answer()
    let date = try #require(own.letterDate.flatMap(PrintedDate.init(iso:)))
    let changes: [String: Any] = [
      "deadline": try #require(own.letterDate), "deadline_basis": "absolute",
      "deadline_source_quote": try #require(own.letterDateSourceQuote),
    ]
    let result = LetterPipeline.conclude(
      .valid(try letter.answer(changing: changes)), for: prepared)
    #expect(result.explanation?.deadline == nil)
    #expect(result.explanation?.deadlineSourceQuote == nil)
    #expect(result.variant == .lowConfidenceB)

    let summary = "You must answer by \(date.day) \(Self.en[date.month - 1]) \(date.year)."
    let named = changes.merging(["summary_en": summary]) { $1 }
    let refused = LetterPipeline.conclude(
      .valid(try letter.answer(changing: named)), for: prepared)
    #expect(refused.explanation?.deadline == nil)
    #expect(refused.variant == .lowConfidenceA)
  }

  /// An item whose quote is not in the letter is gone, and so is the date in it.
  @Test func aRemovedItemIsNotChecked() throws {
    let letter = try Letter("L06")
    let item: [String: Any] = [
      "text_so": "Aa", "text_nb_easy": "Svar innen 23. januar 2027.", "text_en": "Aa",
      "source_quote": "Svar innen 23. januar 2027 til oss.", "uncertain": false,
    ]
    let answer = try letter.answer(changing: ["what_to_do": [item]])
    let result = LetterPipeline.conclude(
      .valid(answer), for: LetterPipeline.prepare(letter.document))
    #expect(result.explanation?.whatToDo.isEmpty == true)
    #expect(result.variant == .result)
  }

  // MARK: Ways of writing

  private struct Way: Sendable {
    let hasYear: Bool
    let write: @Sendable (PrintedDate) -> String
  }

  private static func way(
    year: Bool = true, _ write: @escaping @Sendable (PrintedDate) -> String
  ) -> Way {
    Way(hasYear: year, write: write)
  }

  private static let numeric = [
    way { "\($0.two(\.day)).\($0.two(\.month)).\($0.year)" },
    way { "\($0.day).\($0.month).\($0.year % 100)" },
    way { "\($0.year)-\($0.two(\.month))-\($0.two(\.day))" },
    way { "\($0.two(\.day))/\($0.two(\.month))/\($0.year)" },
  ]

  private static let ways: [(String, [Way])] = [
    (
      "nb",
      numeric + [
        way { "\($0.day). \(nb[$0.month - 1]) \($0.year)" },
        way(year: false) { "\($0.day). \(nb[$0.month - 1])" },
        way { "\($0.day). \(nb[$0.month - 1].prefix(3)). \($0.year)" },
        way { "\($0.day)/\($0.month)-\($0.year)" },
      ]
    ),
    (
      "en",
      numeric + [
        way { "\($0.day) \(en[$0.month - 1]) \($0.year)" },
        way(year: false) { "\($0.day) \(en[$0.month - 1])" },
        way { "\(en[$0.month - 1]) \($0.day), \($0.year)" },
        way(year: false) { "\(en[$0.month - 1]) \($0.day)" },
        way(year: false) { "the \($0.day)th of \(en[$0.month - 1])" },
        way { "\($0.day) \(en[$0.month - 1].prefix(3)) \($0.year)" },
      ]
    ),
    (
      "so",
      numeric + [
        way { "\(so[$0.month - 1]) \($0.day), \($0.year)" },
        way { "\($0.day) \(so[$0.month - 1]) \($0.year)" },
        way(year: false) { "\($0.day)-ka \(so[$0.month - 1])" },
        way { "\($0.day)ka bisha \(so[$0.month - 1]) ee sannadka \($0.year)" },
        way(year: false) { "bisha \(so[$0.month - 1]) \($0.day)-keeda" },
      ]
    ),
  ]

  private static let nb = [
    "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september", "oktober",
    "november", "desember",
  ]
  private static let en = [
    "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December",
  ]
  private static let so = [
    "Janaayo", "Febraayo", "Maarso", "Abriil", "Maayo", "Juun", "Luulyo", "Agosto", "Sebtembar",
    "Oktoobar", "Noofeembar", "Diseembar",
  ]

  private static func frame(_ language: String, _ date: String) -> String {
    switch language {
    case "nb": "Brevet er fra kontoret og nevner \(date)."
    case "en": "The letter is from the office and names \(date)."
    default: "Warqaddu waxay ka timid xafiiska waxayna sheegaysaa \(date)."
    }
  }

  /// Times, amounts, case numbers, phone numbers and periods of the letter, and periods that
  /// `LengthGuard` does not check.
  private static func otherNumbers(in text: String) -> [String] {
    let patterns = [
      #"(?:kl\.|klokken|klokka) \d\d\.\d\d"#, #"\d{1,3} \d{3}(?:,\d\d)? k(?:rone)?r"#,
      #"[A-Z]+-\d{4}-TEST-\d\d"#, #"\d\d \d\d \d\d \d\d"#, #"§ [\d-]+"#,
      #"\d+ (?:uker|dager|månedene)"#,
    ]
    var out = ["6 år", "14 hours", "3 sano", "2027", "12 timer", "1.250 kroner"]
    for pattern in patterns {
      out += Matches.of(pattern, in: text).map { $0[0] }
    }
    return out
  }
}

/// A place where the AI writes its own words.
private struct Place {
  let key: String
  let item: Int?

  static func all(_ language: String, in answer: LetterExplanation) -> [Place] {
    let name = language == "nb" ? "nb_easy" : language
    return [Place(key: "summary_\(name)", item: nil)]
      + answer.whatToDo.indices.map { Place(key: "text_\(name)", item: $0) }
  }

  func setting(_ text: String, in answer: LetterExplanation) throws -> LetterExplanation {
    let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(answer))
    var object = try #require(json as? [String: Any])
    if let item {
      var items = try #require(object["what_to_do"] as? [[String: Any]])
      items[item][key] = text
      object["what_to_do"] = items
    } else {
      object[key] = text
    }
    return try SchemaDecoding.decode(
      LetterExplanation.self, from: JSONSerialization.data(withJSONObject: object))
  }
}

private struct PrintedDate: Equatable, Sendable {
  var day: Int
  var month: Int
  var year: Int

  init(day: Int, month: Int, year: Int) {
    self.day = day
    self.month = month
    self.year = year
  }

  init?(iso: String) {
    let parts = iso.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    self.init(day: parts[2], month: parts[1], year: parts[0])
  }

  /// The letters print "15.01.2027" and "15. januar 2027" only.
  static func all(in text: String) -> [PrintedDate] {
    let months = [
      "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september",
      "oktober", "november", "desember",
    ]
    let numeric = Matches.of(#"(?<![\d.])(\d\d)\.(\d\d)\.(\d{4})(?!\d)"#, in: text).map {
      PrintedDate(day: Int($0[1])!, month: Int($0[2])!, year: Int($0[3])!)
    }
    let pattern = #"(\d{1,2})\.\s("# + months.joined(separator: "|") + #")\s(\d{4})"#
    let named = Matches.of(pattern, in: text).map {
      PrintedDate(day: Int($0[1])!, month: months.firstIndex(of: $0[2])! + 1, year: Int($0[3])!)
    }
    return numeric + named
  }

  func two(_ part: KeyPath<PrintedDate, Int>) -> String {
    let value = self[keyPath: part]
    return value < 10 ? "0\(value)" : "\(value)"
  }

  /// Dates close to this one that the letter does not print: another day, another month, day and
  /// month exchanged, and another year when the way of writing shows it.
  func neighbours(notIn printed: [PrintedDate], sharingDayAndMonth: Bool) -> [PrintedDate] {
    var out: [PrintedDate] = []
    for step in 1...27 where out.isEmpty {
      out += [PrintedDate(day: (day + step - 1) % 28 + 1, month: month, year: year)]
        .filter { $0.isNew(printed) }
    }
    for step in 1...11 where out.count < 2 {
      out += [PrintedDate(day: day, month: (month + step - 1) % 12 + 1, year: year)]
        .filter { $0.isNew(printed) }
    }
    if day <= 12 {
      out += [PrintedDate(day: month, month: day, year: year)].filter { $0.isNew(printed) }
    }
    if sharingDayAndMonth { out.append(PrintedDate(day: day, month: month, year: year + 1)) }
    return out
  }

  private func isNew(_ printed: [PrintedDate]) -> Bool {
    !printed.contains { $0.day == day && $0.month == month }
  }
}

private enum Matches {
  /// All groups of every match, the whole match first.
  static func of(_ pattern: String, in text: String) -> [[String]] {
    let expression = try! NSRegularExpression(pattern: pattern)
    return expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).map {
      match in
      (0..<match.numberOfRanges).map { n in
        Range(match.range(at: n), in: text).map { String(text[$0]) } ?? ""
      }
    }
  }
}
