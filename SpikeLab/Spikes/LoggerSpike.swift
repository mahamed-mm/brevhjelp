import OSLog
import SwiftUI

/// S8: V-L. The only SpikeLab file allowed to use Logger (ruling R14). Logs a dynamic value with no
/// privacy annotation; in a Release build Console.app should show it as `<private>`.
struct LoggerSpike: View {
  @State private var status = "not logged yet"

  var body: some View {
    Form {
      Section {
        Button("Log secret") {
          let secret = "SAK-2026-TEST-01"
          Logger(subsystem: "spike", category: "privacy").info("value: \(secret)")
          status = "logged at \(Date.now.formatted(date: .omitted, time: .standard))"
        }
        Text(status)
      }
      Section {
        Text(
          "Run in Release (scheme Run > Release, or xcodebuild -configuration Release). In Console.app filter subsystem:spike. Expected: value: <private>."
        )
        .font(.footnote)
      }
    }
    .navigationTitle("S8 Logger")
  }
}
