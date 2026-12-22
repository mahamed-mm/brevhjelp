import Foundation
import SwiftUI
import Testing

@testable import Brevhjelp

@MainActor
struct LocalizationTests {
  private func controller(_ language: AppLanguage) -> LocalizationController {
    LocalizationController(language: language)
  }

  @Test func languages() {
    #expect(AppLanguage.allCases.map(\.rawValue) == ["so", "nb", "en"])
    #expect(AppLanguage.allCases.map(\.locale.identifier) == ["so", "nb", "en_GB"])
    #expect(AppLanguage.allCases.allSatisfy { $0.layoutDirection == .leftToRight })
    #expect(AppLanguage.allCases.map(\.endonym) == [.langOptionSo, .langOptionNb, .langOptionEn])
  }

  @Test func dates() {
    #expect(controller(.so).date(iso: "2027-01-23") == "Janaayo 23, 2027")
    #expect(controller(.nb).date(iso: "2027-01-23") == "23. januar 2027")
    #expect(controller(.en).date(iso: "2027-01-23") == "23 January 2027")
    #expect(controller(.en).date(iso: "2027-02-31") == nil)
  }

  @Test(arguments: ["", "23.01.2027", "2027-1-23", "2027-01-23T00:00", "2027-13-01", "+027-01-23"])
  func otherTextIsNotADate(_ iso: String) {
    #expect(controller(.en).date(iso: iso) == nil)
  }

  /// A letter date is a Gregorian year, month and day, whatever calendar or time zone the
  /// components claim.
  @Test func dayComponents() {
    var day = DateComponents(year: 2027, month: 1, day: 23)
    #expect(controller(.en).date(day) == "23 January 2027")
    day.calendar = Calendar(identifier: .buddhist)
    day.timeZone = TimeZone(secondsFromGMT: -12 * 3600)
    #expect(controller(.en).date(day) == "23 January 2027")
    #expect(controller(.nb).date(day) == "23. januar 2027")
    #expect(controller(.en).date(DateComponents(year: 2027, month: 1)) == nil)
    #expect(controller(.en).date(DateComponents(year: 2027, month: 2, day: 29)) == nil)
    #expect(controller(.en).date(DateComponents(year: 2028, month: 2, day: 29)) != nil)
  }

  @Test func savedAtUsesThePhonesTimeZone() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    for hour in [0, 23] {
      let instant = try #require(
        calendar.date(from: DateComponents(year: 2027, month: 1, day: 23, hour: hour)))
      #expect(controller(.en).date(instant) == "23 January 2027")
      #expect(controller(.so).date(instant) == "Janaayo 23, 2027")
    }
  }

  @Test func plurals() {
    #expect(controller(.en).text(.redactCountSome, 1) == "We removed 1 ID number.")
    #expect(controller(.en).text(.redactCountSome, 2) == "We removed 2 ID numbers.")
    #expect(controller(.nb).text(.multipageCount, 1) == "1 side så langt.")
    #expect(controller(.nb).text(.multipageCount, 2) == "2 sider så langt.")
    #expect(controller(.so).text(.multipageCount, 2) == "2 bog ilaa hadda.")
  }

  @Test func textArguments() {
    #expect(controller(.en).text(.pageMarker, "2") == "Page 2")
    #expect(controller(.en).text(.deniedA11yStep, "1", "3") == "Step 1 of 3")
    #expect(controller(.en).text(.pageMarker, "%@ 100%") == "Page %@ 100%")
  }

  @Test func twoArgumentsKeepTheirPlaces() {
    #expect(
      controller(.nb).text(.resultSenderType, "NAV", "vedtak") == "Fra NAV. Dette er vedtak.")
    #expect(
      controller(.so).text(.resultSenderType, "NAV", "vedtak")
        == "Waxaa soo diray NAV. Tani waa vedtak.")
  }

  /// A missing, extra or wrongly typed argument gives no text (never "%@", never a crash)
  /// and is reported by its key alone.
  @Test func wrongArgumentsGiveNoText() {
    var faults: [L10nKey] = []
    let english = LocalizationController(language: .en, onFault: { faults.append($0) })
    #expect(english.text(.pageMarker).isEmpty)
    #expect(english.text(.pageMarker, "1", "2").isEmpty)
    #expect(english.text(.pageMarker, 2).isEmpty)
    #expect(english.text(.deniedA11yStep, "1").isEmpty)
    #expect(english.text(.redactCountSome).isEmpty)
    #expect(english.text(.redactCountSome, "1").isEmpty)
    #expect(english.text(.langContinue, "x").isEmpty)
    #expect(
      faults == [
        .pageMarker, .pageMarker, .pageMarker, .deniedA11yStep, .redactCountSome,
        .redactCountSome, .langContinue,
      ])
    #expect(english.text(.pageMarker, "2") == "Page 2")
    #expect(faults.count == 7)
  }

  @Test func aMissingLanguageBundleIsReported() {
    var faults: [L10nKey] = []
    let broken = LocalizationController(
      language: .so, bundle: { _ in nil }, onFault: { faults.append($0) })
    #expect(broken.text(.langContinue).isEmpty)
    #expect(faults == [.langContinue])
  }

  /// A year before 1900 is a misread, not a date to show.
  @Test func yearsBefore1900AreNotDates() {
    let english = controller(.en)
    #expect(english.date(iso: "0027-01-23") == nil)
    #expect(english.date(iso: "1899-12-31") == nil)
    #expect(english.date(iso: "1900-01-01") == "1 January 1900")
    #expect(english.date(DateComponents(year: 27, month: 1, day: 23)) == nil)
    #expect(english.date(DateComponents(year: 1899, month: 12, day: 31)) == nil)
    #expect(english.date(DateComponents(year: 1900, month: 1, day: 1)) == "1 January 1900")
  }

  @Test func theCameraSentenceIsInTheSomaliBundle() throws {
    let somali = try #require(AppLanguage.so.bundle)
    let sentence = somali.localizedString(
      forKey: "NSCameraUsageDescription", value: nil, table: "InfoPlist")
    #expect(sentence == controller(.so).text(.primerSentence))
  }

  @Test(arguments: AppLanguage.allCases)
  func everyKeyHasAllLanguages(_ language: AppLanguage) {
    for key in L10nKey.allCases {
      let arguments: [any CVarArg] = key.arguments.map {
        $0 == .number ? 2 as any CVarArg : "x" as any CVarArg
      }
      let text = controller(language).text(key, arguments: arguments)
      #expect(!text.isEmpty, "\(language) \(key.rawValue)")
      #expect(text != key.rawValue, "\(language) \(key.rawValue)")
      #expect(!text.contains("%") && !text.contains("{"), "\(language) \(key.rawValue)")
    }
  }

  @Test func systemWordIsNotAKey() {
    #expect(L10nKey(rawValue: "system.ios_allow_word") == nil)
  }

  @Test func phoneLanguageDoesNotLeak() {
    #expect(controller(.so).text(.langContinue) == "Sii wad")
    #expect(controller(.nb).text(.langContinue) == "Fortsett")
    #expect(controller(.en).text(.langContinue) == "Continue")
  }

  @Test func changingTheLanguage() {
    let localization = controller(.so)
    localization.setLanguage(.nb)
    #expect(localization.language == .nb)
    #expect(localization.text(.langContinue) == "Fortsett")
    #expect(localization.date(iso: "2027-01-23") == "23. januar 2027")
  }

  @Test func viewsGetTheAppsLocaleAndDirection() {
    final class Seen {
      var locale: Locale?
      var direction: LayoutDirection?
    }
    struct Probe: View {
      @Environment(\.locale) private var locale
      @Environment(\.layoutDirection) private var direction
      let seen: Seen
      var body: some View {
        seen.locale = locale
        seen.direction = direction
        return Color.clear.frame(width: 1, height: 1)
      }
    }
    let seen = Seen()
    let probe = Probe(seen: seen)
      .localized(by: controller(.nb))
      .environment(\.layoutDirection, .rightToLeft)
    _ = ImageRenderer(content: probe).uiImage
    #expect(seen.locale?.identifier == "nb")
    #expect(seen.direction == .leftToRight)
  }

  @Test(arguments: [
    (["en"], "Allow"), (["en-GB", "nb-NO"], "Allow"), (["en-US"], "Allow"),
    (["nb"], "Tillat"), (["nb-NO"], "Tillat"), (["no"], "Tillat"), (["no-NO", "en"], "Tillat"),
  ])
  func systemWord(_ preferred: [String], _ word: String) {
    #expect(SystemWords.cameraAllow(preferredLanguages: preferred) == word)
  }

  @Test(arguments: [
    ["nn-NO"], ["nn", "nb"], ["so"], ["so-SO", "en"], ["sv-SE"], ["ar", "nb"], [],
  ])
  func noSystemWord(_ preferred: [String]) {
    #expect(SystemWords.cameraAllow(preferredLanguages: preferred) == nil)
  }
}
