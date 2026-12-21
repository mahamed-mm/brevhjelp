import SwiftUI

/// Menu of device spikes. Never shipped; each spike shows its observations on screen.
struct SpikeList: View {
  var body: some View {
    NavigationStack {
      List {
        NavigationLink("S1 Capture (V-A, V-B)") {
          CaptureSpike()
        }
        NavigationLink("S2 OCR (V-C, V-D)") {
          OCRSpike()
        }
        NavigationLink("S3 Backup flag (V-E)") {
          BackupFlagSpike()
        }
        NavigationLink("S4 Snapshot cover (V-F)") {
          SnapshotCoverSpike()
        }
        NavigationLink("S4b PrivacyUI cover (V-F, shipped code)") {
          PrivacyUISpike()
        }
        NavigationLink("S5 Bytes sent (V-G)") {
          BytesSentSpike()
        }
        NavigationLink("S5 Settings link (V-M)") {
          SettingsLinkSpike()
        }
        NavigationLink("S6 Locale (V-H, V-I)") {
          LocaleSpike()
        }
        NavigationLink("S7 VoiceOver language (V-J)") {
          VoiceOverLanguageSpike()
        }
        NavigationLink("S8 Logger (V-L)") {
          LoggerSpike()
        }
      }
      .navigationTitle("SpikeLab")
    }
  }
}
