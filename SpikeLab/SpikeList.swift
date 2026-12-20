import SwiftUI

/// Menu of device spikes. Never shipped; each spike shows its observations on screen.
struct SpikeList: View {
  var body: some View {
    NavigationStack {
      List {
        NavigationLink("S1 Capture (V-A, V-B)") {
          CaptureSpike()
        }
      }
      .navigationTitle("SpikeLab")
    }
  }
}
