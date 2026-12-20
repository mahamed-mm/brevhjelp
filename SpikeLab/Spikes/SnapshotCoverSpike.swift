import SwiftUI
import UIKit

/// S4: V-F. Shows fake letter text. A full-screen cover is applied while `scenePhase == .inactive`;
/// a switch enables the UIKit fallback (overlay window on `willResignActive`) instead.
struct SnapshotCoverSpike: View {
  @Environment(\.scenePhase) private var scenePhase
  @State private var useUIKitFallback = false
  @State private var overlay = OverlayWindowController()

  var body: some View {
    ZStack {
      Form {
        Section {
          Toggle("Use UIKit fallback (willResignActive overlay)", isOn: $useUIKitFallback)
        }
        Section("Fake letter (synthetic)") {
          Text("SAK-2026-TEST-01, Hodan")
            .font(.title2.bold())
          Text("This is a synthetic test letter. It contains no real data.")
        }
        Section("Checks") {
          Text("Swipe home, open the app switcher, open Control Centre, open Notification Centre.")
            .font(.footnote)
        }
      }
      if scenePhase != .active && !useUIKitFallback {
        Color.indigo
          .ignoresSafeArea()
          .overlay(Text("Cover (SwiftUI)").font(.title).foregroundStyle(.white))
      }
    }
    .navigationTitle("S4 Snapshot cover")
    .onReceive(
      NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
    ) { _ in
      if useUIKitFallback { overlay.show() }
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
    ) { _ in
      overlay.hide()
    }
  }
}

/// Fallback: a separate window above everything, so it is part of the snapshot.
@MainActor
final class OverlayWindowController {
  private var window: UIWindow?

  func show() {
    guard window == nil,
      let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
    else { return }
    let newWindow = UIWindow(windowScene: scene)
    newWindow.windowLevel = .alert + 1
    let controller = UIViewController()
    controller.view.backgroundColor = .systemOrange
    let label = UILabel()
    label.text = "Cover (UIKit overlay)"
    label.textColor = .white
    label.translatesAutoresizingMaskIntoConstraints = false
    controller.view.addSubview(label)
    NSLayoutConstraint.activate([
      label.centerXAnchor.constraint(equalTo: controller.view.centerXAnchor),
      label.centerYAnchor.constraint(equalTo: controller.view.centerYAnchor),
    ])
    newWindow.rootViewController = controller
    newWindow.isHidden = false
    window = newWindow
  }

  func hide() {
    window?.isHidden = true
    window = nil
  }
}
