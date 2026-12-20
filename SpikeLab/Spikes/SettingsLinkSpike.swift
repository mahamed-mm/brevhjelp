import SwiftUI
import UIKit

/// S5: V-M. Opens `UIApplication.openSettingsURLString` and records whether the call reported success.
struct SettingsLinkSpike: View {
  @State private var outcome = "not tapped yet"

  var body: some View {
    Form {
      Section {
        Button("Open Settings link") {
          guard let url = URL(string: UIApplication.openSettingsURLString) else {
            outcome = "URL could not be built"
            return
          }
          UIApplication.shared.open(url) { success in
            outcome = "open(_:) completion success = \(success)"
          }
        }
      }
      Section("Result") {
        Text(outcome)
        Text("Check by eye which Settings page opened: SpikeLab's own page or the top-level list.")
          .font(.footnote)
      }
    }
    .navigationTitle("S5 Settings link")
  }
}
