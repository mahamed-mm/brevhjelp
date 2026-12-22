import SwiftUI

/// The only source of the app's text and dates, in the language chosen in the app.
@MainActor @Observable final class LocalizationController {
  private(set) var language: AppLanguage

  private let bundle: (AppLanguage) -> Bundle?
  private let onFault: (L10nKey) -> Void

  /// `onFault` is told the key of a text that cannot be shown. It gets no argument values: they
  /// may be letter text. The default stops a Debug build and does nothing in Release.
  init(
    language: AppLanguage,
    bundle: @escaping (AppLanguage) -> Bundle? = { $0.bundle },
    onFault: @escaping (L10nKey) -> Void = { assertionFailure("No text for \($0.rawValue)") }
  ) {
    self.language = language
    self.bundle = bundle
    self.onFault = onFault
  }

  func setLanguage(_ language: AppLanguage) {
    self.language = language
  }

  /// The text for `key`. When the arguments are not the ones it takes (`L10nKey.arguments`), or
  /// the language's strings are missing, it calls `onFault` and gives "": formatting those
  /// arguments would show "%@" or crash.
  func text(_ key: L10nKey, _ arguments: any CVarArg...) -> String {
    text(key, arguments: arguments)
  }

  func text(_ key: L10nKey, arguments: [any CVarArg]) -> String {
    text(key, arguments: arguments, in: language)
  }

  /// The same in another language than the app's, for words inside an explanation, which has a
  /// language of its own.
  func text(_ key: L10nKey, arguments: [any CVarArg] = [], in language: AppLanguage) -> String {
    let expected = key.arguments
    let fits =
      arguments.count == expected.count
      && zip(arguments, expected).allSatisfy { argument, kind in
        kind == .number ? argument is Int : argument is String
      }
    guard fits, let strings = bundle(language) else {
      onFault(key)
      return ""
    }
    let format = strings.localizedString(forKey: key.rawValue, value: nil, table: nil)
    // Passing the looked-up string straight on keeps its plural forms.
    return arguments.isEmpty
      ? format : String(format: format, locale: language.locale, arguments: arguments)
  }

  /// A letter date written "2027-01-23", or nil when it is not a real day.
  func date(iso: String) -> String? {
    guard iso.wholeMatch(of: /[0-9]{4}-[0-9]{2}-[0-9]{2}/) != nil else { return nil }
    let parts = iso.split(separator: "-").compactMap { Int($0) }
    return date(DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }

  /// A letter date: its year, month and day are Gregorian. Any calendar or time zone in `day`
  /// is ignored. nil when a part is missing, there is no such day or the year is before 1900,
  /// which only a misread gives.
  func date(_ day: DateComponents) -> String? {
    guard let year = day.year, let month = day.month, let dayOfMonth = day.day, year >= 1900
    else { return nil }
    let calendar = gregorian(in: .gmt)
    let wanted = DateComponents(year: year, month: month, day: dayOfMonth)
    guard wanted.isValidDate(in: calendar), let instant = calendar.date(from: wanted) else {
      return nil
    }
    return long(instant, calendar)
  }

  /// When something was saved: the day it was on this phone, so in the phone's time zone.
  func date(_ instant: Date) -> String {
    long(instant, gregorian(in: .current))
  }

  private func gregorian(in timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
  }

  private func long(_ instant: Date, _ calendar: Calendar) -> String {
    instant.formatted(
      Date.FormatStyle(
        date: .long, time: .omitted, locale: language.locale, calendar: calendar,
        timeZone: calendar.timeZone))
  }
}

extension View {
  /// Gives the views below the app language's locale and writing direction, and the controller
  /// itself for the components that have words of their own, as `ScreenScaffold` (Back),
  /// `DeadlineBanner` and `ContactBlock`.
  func localized(by controller: LocalizationController) -> some View {
    environment(\.locale, controller.language.locale)
      .environment(\.layoutDirection, controller.language.layoutDirection)
      .environment(controller)
  }

  /// UI tests find an element by the copy key of the text it shows.
  func identified(by key: L10nKey) -> some View {
    accessibilityIdentifier(key.rawValue)
  }
}
