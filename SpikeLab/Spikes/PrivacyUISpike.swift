import DocumentText
import PrivacyUI
import Redaction
import SwiftUI
import UIKit

/// S4b: V-F with the shipped `PrivacyUI` code (Phase 8 review I1, Gate 8 device item 6b).
/// Unlike S4 (the Phase 7 spike, `willResignActive` through Combine), this screen uses the
/// code the app will ship: `PrivacyCoverController.shared.install(in:)` on the window scene
/// (`UIScene.willDeactivateNotification`, synchronous, overlay window above alert level,
/// `ignoreSnapshotOnNextApplicationLaunch`) and the SwiftUI `.privacyCover()` modifier
/// (`scenePhase != .active`). Fake text only, shown through `SensitiveText` and
/// `RedactionChipText`.
///
/// The controller stays installed until SpikeLab quits (it has no uninstall), so run S4
/// before S4b, or quit SpikeLab from the switcher between them.
struct PrivacyUISpike: View {
  @State private var installed: Bool?

  /// A synthetic letter line with a committed, never-valid number (prefix 010203 123).
  /// The label rule removes it whatever its checksum, so the chip appears.
  private static let fakeLines = [
    "Saksnummer: SAK-2026-TEST-01",
    "Fødselsnr: 010203 12345",
    "Navn: Hodan (synthetic test letter)",
  ]

  private let redacted: RedactedText? = {
    let lines = PrivacyUISpike.fakeLines.map {
      TextLine(string: $0, boundingBox: .zero, confidence: 1)
    }
    guard let document = try? RecognizedDocument(pages: [RecognizedPage(number: 1, lines: lines)])
    else { return nil }
    return RedactionEngine(rules: [NorwegianIDRule()]).redact(document).text
  }()

  var body: some View {
    Form {
      Section("Status") {
        switch installed {
        case .some(true): Text("PrivacyCoverController installed on this window scene.")
        case .some(false): Text("No window scene found: the UIKit overlay is NOT installed.")
        case .none: Text("Installing…")
        }
        Text("SwiftUI cover: .privacyCover() on this form.")
          .font(.footnote)
      }
      Section("Fake letter (synthetic, SensitiveText)") {
        SensitiveText("SAK-2026-TEST-01, Hodan")
          .font(.title2.bold())
        SensitiveText("This is a synthetic test letter. It contains no real data.")
      }
      Section("Redacted text (RedactionChipText)") {
        if let redacted {
          RedactionChipText(redacted, chipLabel: "ID number removed")
        } else {
          Text("Could not build the fake document.")
        }
      }
      Section("Checks (device item 6b)") {
        Text(
          "Swipe home, open the app switcher (also a slow half swipe), Control Centre,"
            + " Notification Centre, an incoming call. Long-press the fake text."
            + " With VoiceOver, move through the chip."
        )
        .font(.footnote)
      }
    }
    .privacyCover()
    .navigationTitle("S4b PrivacyUI")
    .onAppear(perform: install)
  }

  private func install() {
    guard installed == nil else { return }
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    if let scene {
      PrivacyCoverController.shared.install(in: scene)
      installed = true
    } else {
      installed = false
    }
  }
}
