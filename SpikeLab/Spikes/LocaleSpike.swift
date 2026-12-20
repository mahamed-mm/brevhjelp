import SwiftUI

/// S6: V-H and V-I. Shows the raw outputs of the String Catalog plural key, a long date and a grouped
/// number for an in-app locale. Judging the Somali output is the founder's job, not the code's.
struct LocaleSpike: View {
  private static let choices = ["so", "nb", "en"]
  @State private var code = "so"

  var body: some View {
    let locale = Locale(identifier: code)
    Form {
      Section {
        Picker("In-app language", selection: $code) {
          ForEach(Self.choices, id: \.self) { Text($0).tag($0) }
        }
        .pickerStyle(.segmented)
      }
      Section("(a) Bundle.main.localizedString (ignores locale by design, not the V-H API)") {
        ForEach([0, 1, 2], id: \.self) { n in
          Text("n=\(n): \(Self.plural(n, bundle: .main, locale: locale))")
        }
      }
      Section("(b) Bundle.localizedString on the language .lproj bundle (lookup table fallback)") {
        ForEach([0, 1, 2], id: \.self) { n in
          Text(
            "n=\(n): "
              + (Self.lproj(code).map { Self.plural(n, bundle: $0, locale: locale) }
                ?? "no lproj for \(code)"))
        }
      }
      Section("(c) V-H claim, fair test: String(localized:...locale:)") {
        ForEach(Self.fairTest(locale: locale, code: code), id: \.self) { line in
          Text(line).font(.system(.footnote, design: .monospaced))
        }
      }
      Section("Plural-rule markers (V-H, V-I): each line must show its own [lang:category] tag") {
        ForEach(Self.markerLines(locale: locale, code: code), id: \.self) { line in
          Text(line).font(.system(.footnote, design: .monospaced))
        }
      }
      Section("Date.FormatStyle date: .long (V-I)") {
        Text(Date.now.formatted(Date.FormatStyle(date: .long, locale: locale)))
      }
      Section("Number 1180 with grouping (V-I)") {
        Text(1180.formatted(.number.grouping(.automatic).locale(locale)))
      }
    }
    .navigationTitle("S6 Locale")
  }

  /// The catalog key is the literal `redact.count.some` (value uses `%lld`), so the format comes from
  /// the bundle lookup and the plural is resolved by formatting with the locale.
  private static func plural(_ n: Int, bundle: Bundle, locale: Locale) -> String {
    let format = bundle.localizedString(
      forKey: "redact.count.some", value: "MISSING", table: "Localizable")
    return String(format: format, locale: locale, n)
  }

  /// Each line names the call that produced it. The raw format is shown with `%lld` unresolved;
  /// the plural lines then feed that format to `String(format:locale:)`.
  private static func fairTest(locale: Locale, code: String) -> [String] {
    var lines: [String] = []
    let key = "redact.count.some"
    let mainResource = LocalizedStringResource(
      String.LocalizationValue(key), table: "Localizable", locale: locale, bundle: .main)
    let rawMain = String(localized: mainResource)
    lines.append("c1 String(localized: LocalizedStringResource(key, table, .main, locale)) raw:")
    lines.append("   \(rawMain)")
    for n in [0, 1, 2] {
      lines.append(
        "c1b n=\(n) String(format: rawMain, locale:): \(String(format: rawMain, locale: locale, n))"
      )
    }
    for n in [0, 1, 2] {
      let interpolated = String(
        localized: String.LocalizationValue("redact.count.some \(n)"), table: "Localizable",
        bundle: .main, locale: locale)
      lines.append(
        "c2 n=\(n) String(localized: LocalizationValue(\"redact.count.some \\(n)\"), .main, locale): \(interpolated)"
      )
    }
    for n in [0, 1, 2] {
      let text = String(
        localized: "redact.count.some \(n)", table: "SpikePlurals", bundle: .main, locale: locale)
      lines.append(
        "c5 n=\(n) String(localized: \"redact.count.some \\(n)\", SpikePlurals, .main, locale): \(text)"
      )
    }
    if let bundle = lproj(code) {
      for n in [0, 1, 2] {
        let text = String(
          localized: "redact.count.some \(n)", table: "SpikePlurals", bundle: bundle, locale: locale
        )
        lines.append(
          "c6 n=\(n) String(localized: \"redact.count.some \\(n)\", SpikePlurals, lproj, locale): \(text)"
        )
      }
    } else {
      lines.append("c6: no lproj for \(code)")
    }
    if let url = Bundle.main.url(forResource: code, withExtension: "lproj") {
      let lprojResource = LocalizedStringResource(
        String.LocalizationValue(key), table: "Localizable", locale: locale, bundle: .atURL(url))
      let rawLproj = String(localized: lprojResource)
      lines.append("c3 String(localized: LocalizedStringResource(key, table, lproj, locale)) raw:")
      lines.append("   \(rawLproj)")
      for n in [0, 1, 2] {
        lines.append(
          "c3b n=\(n) String(format: rawLproj, locale:): \(String(format: rawLproj, locale: locale, n))"
        )
      }
      if let bundle = Bundle(url: url) {
        let direct = String(
          localized: String.LocalizationValue(key), table: "Localizable", bundle: bundle,
          locale: locale)
        lines.append("c4 String(localized: key, table, lproj Bundle, locale) raw: \(direct)")
      }
    } else {
      lines.append("c3/c4: no lproj for \(code)")
    }
    return lines
  }

  /// SpikePlurals values are test tags such as `[so:one] 1`, not copy. CLDR expects `one` for n = 1 and
  /// `other` for n = 0 and 2 in so, nb and en. A wrong rule shows as the wrong category tag.
  /// `multipage.count` (app catalog, nb: "side" / "sider") is a second discriminator for nb.
  private static func markerLines(locale: Locale, code: String) -> [String] {
    guard let bundle = lproj(code) else { return ["no lproj for \(code)"] }
    var lines: [String] = []
    for n in [0, 1, 2] {
      let tag = String(
        localized: "redact.count.some \(n)", table: "SpikePlurals", bundle: bundle, locale: locale)
      let pages = String(
        format: bundle.localizedString(
          forKey: "multipage.count", value: "MISSING", table: "Localizable"),
        locale: locale, n)
      lines.append("n=\(n) tag: \(tag) | multipage.count: \(pages)")
    }
    return lines
  }

  private static func lproj(_ code: String) -> Bundle? {
    guard let path = Bundle.main.path(forResource: code, ofType: "lproj") else { return nil }
    return Bundle(path: path)
  }
}
