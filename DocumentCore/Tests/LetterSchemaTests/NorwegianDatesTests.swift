import Foundation
import Testing

@testable import LetterSchema

@Suite struct NorwegianDatesTests {
  private func ymd(_ y: Int, _ m: Int, _ d: Int) -> DateComponents {
    DateComponents(year: y, month: m, day: d)
  }

  @Test func parsesNumericDates() {
    #expect(NorwegianDates.dates(in: "Frist 10.12.2026.") == [ymd(2026, 12, 10)])
    #expect(NorwegianDates.dates(in: "Frist 10.12.26.") == [ymd(2026, 12, 10)])
  }

  @Test func rejectsImpossibleDates() {
    #expect(NorwegianDates.dates(in: "31.02.2026").isEmpty)
    #expect(NorwegianDates.dates(in: "110.12.2026").isEmpty)
  }

  @Test func parsesMonthNames() {
    #expect(NorwegianDates.dates(in: "innen 10. desember 2026") == [ymd(2026, 12, 10)])
    let names = [
      "januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september",
      "oktober", "november", "desember",
    ]
    for (i, name) in names.enumerated() {
      #expect(NorwegianDates.dates(in: "5. \(name) 2027") == [ymd(2027, i + 1, 5)], "\(name)")
      #expect(NorwegianDates.dates(in: "5. \(name.uppercased()) 2027") == [ymd(2027, i + 1, 5)])
    }
  }

  @Test func periodRegex() {
    #expect(NorwegianDates.period(in: "Fristen er 6 uker") == DateComponents(day: 42))
    #expect(NorwegianDates.period(in: "innen tre veker") == DateComponents(day: 21))
    #expect(NorwegianDates.period(in: "innen fjorten dagar") == DateComponents(day: 14))
    #expect(NorwegianDates.period(in: "innen 1 måned") == DateComponents(month: 1))
    #expect(NorwegianDates.period(in: "innen to månader") == DateComponents(month: 2))
    #expect(NorwegianDates.period(in: "innen tretti dager") == DateComponents(day: 30))
    #expect(NorwegianDates.period(in: "ingen frist") == nil)
  }

  @Test func monthPeriodClampsToLastDay() {
    let result = NorwegianDates.adding(DateComponents(month: 1), to: ymd(2027, 1, 31))
    #expect(result == ymd(2027, 2, 28))
  }

  /// Review T10a: `DateComponents ==` also compares calendar, time zone and every other
  /// field, so a runtime whose `dateComponents(from:)` fills one more field would make an
  /// anchored deadline fail. The deadline checks compare year, month and day only.
  @Test func sameDayComparesYearMonthDayOnly() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let withCalendar = DateComponents(
      calendar: calendar, timeZone: calendar.timeZone, year: 2027, month: 1, day: 21)
    var withEra = ymd(2027, 1, 21)
    withEra.era = 1
    var withHour = ymd(2027, 1, 21)
    withHour.hour = 0
    for extra in [withCalendar, withEra, withHour] {
      #expect(extra != ymd(2027, 1, 21))
      #expect(NorwegianDates.sameDay(extra, ymd(2027, 1, 21)))
      #expect(NorwegianDates.sameDay(ymd(2027, 1, 21), extra))
    }
    #expect(!NorwegianDates.sameDay(ymd(2027, 1, 22), ymd(2027, 1, 21)))
    #expect(!NorwegianDates.sameDay(ymd(2027, 2, 21), ymd(2027, 1, 21)))
    #expect(!NorwegianDates.sameDay(ymd(2028, 1, 21), ymd(2027, 1, 21)))
    #expect(!NorwegianDates.sameDay(DateComponents(year: 2027, month: 1), ymd(2027, 1, 21)))
    #expect(!NorwegianDates.sameDay(DateComponents(), DateComponents()))
  }

  /// The anchored check end to end with an anchor carrying a calendar and time zone:
  /// `adding` may return such components, and the result must still match the target.
  @Test func addedDateWithExtraFieldsMatchesTarget() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    let anchor = DateComponents(
      calendar: calendar, timeZone: calendar.timeZone, year: 2026, month: 12, day: 10)
    let sum = NorwegianDates.adding(DateComponents(day: 42), to: anchor)
    #expect(NorwegianDates.sameDay(sum, ymd(2027, 1, 21)))
    #expect(NorwegianDates.contains(NorwegianDates.dates(in: "10.12.2026"), anchor))
    #expect(!NorwegianDates.contains(NorwegianDates.dates(in: "11.12.2026"), anchor))
  }

  @Test func addsDays() {
    #expect(
      NorwegianDates.adding(DateComponents(day: 42), to: ymd(2026, 12, 10)) == ymd(2027, 1, 21))
  }
}
