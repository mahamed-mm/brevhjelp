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
      Section("redact.count.some, Bundle.main lookup + locale formatting (V-H claim)") {
        ForEach([0, 1, 2], id: \.self) { n in
          Text("n=\(n): \(Self.plural(n, bundle: .main, locale: locale))")
        }
      }
      Section("redact.count.some, language .lproj bundle + locale (fallback check)") {
        ForEach([0, 1, 2], id: \.self) { n in
          Text("n=\(n): \(Self.plural(n, bundle: Self.lproj(code), locale: locale))")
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

  private static func lproj(_ code: String) -> Bundle {
    guard let path = Bundle.main.path(forResource: code, ofType: "lproj"),
      let bundle = Bundle(path: path)
    else { return .main }
    return bundle
  }
}
