import Foundation
import Redaction

/// Ruling P123: a date in the AI's own texts must be printed in the letter or be the deadline
/// that `QuoteGuard` kept. Ruling P132: one named as a time limit must be that deadline or a time
/// limit in the letter too, and so must one that stands below the label of a limit without being
/// tied to it (P204). Any other makes the whole answer low confidence, which shows none of
/// these texts. Runs after `QuoteGuard`, whose removals it depends on.
public enum DateGuard {
  public static func apply(to e: LetterExplanation, text: RedactedText) -> LetterExplanation {
    let named = e.ownTexts.flatMap(WrittenDates.find).filter { $0.standing > .notADate }
    guard !named.isEmpty else { return e }
    var printed = DateProof()
    var limits = DateProof()
    for date in WrittenDates.find(in: text.value) {
      printed.add(date)
      if date.isTimeLimit { limits.add(date) }
    }
    if let deadline = e.deadline.flatMap(NorwegianDates.components(iso:)),
      let day = deadline.day, let month = deadline.month, let year = deadline.year
    {
      let kept = WrittenDates.Found(
        day: day, month: month, year: WrittenDates.Year(value: year), standing: .certain)
      printed.add(kept)
      limits.add(kept)
    }
    // A time limit of the letter is printed there, so `limits` asks for more, never less.
    let isProven = named.allSatisfy { date in
      (date.isTimeLimit || date.isUntied ? limits : printed).covers(date)
    }
    if isProven { return e }

    var reasons = e.confidenceReasons
    reasons.add(.quoteNotFound)
    // Schema 4.1: low confidence implies that help is needed.
    return e.replacing(
      confidence: .set(.low), confidenceReasons: .set(reasons), needsHumanHelp: .set(true))
  }
}

/// The dates of a letter, in sets, so that each question takes the same time however long it is.
private struct DateProof {
  private struct Key: Hashable {
    /// Nil asks for the month only.
    var day: Int?
    var month: Int
    var year: WrittenYear
  }
  private enum WrittenYear: Hashable {
    case any
    case none
    case full(Int)
    /// The last two digits, however the year is written.
    case ending(Int)
    /// Written with two digits only.
    case short(Int)
  }

  private var certain: Set<Key> = []
  private var all: Set<Key> = []

  mutating func add(_ date: WrittenDates.Found) {
    var years: [WrittenYear] = [.any]
    if let year = date.year {
      years.append(.ending(year.value % 100))
      years.append(year.isShort ? .short(year.value) : .full(year.value))
    }
    if date.year == nil || date.year?.isInherited == true { years.append(.none) }
    // A whole date also proves its month.
    for day in Set([date.day, nil]) {
      for year in years {
        let key = Key(day: day, month: date.month, year: year)
        all.insert(key)
        if date.standing == .certain { certain.insert(key) }
      }
    }
  }

  func covers(_ date: WrittenDates.Found) -> Bool {
    let keys = date.standing == .certain ? certain : all
    func has(_ year: WrittenYear) -> Bool {
      keys.contains(Key(day: date.day, month: date.month, year: year))
    }
    guard let year = date.year else { return has(.any) }
    if year.isInherited && has(.none) { return true }
    if year.isShort { return has(.ending(year.value)) }
    return has(.full(year.value)) || has(.short(year.value % 100))
  }
}
