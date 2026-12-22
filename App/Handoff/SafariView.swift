import LetterSchema
import SafariServices
import SwiftUI

/// An official website in Safari's own page, over the app. It takes a key of the shipped
/// allowlist and never an address, so nothing in a letter or an answer can choose the page.
struct SafariView: UIViewControllerRepresentable {
  let domain: DomainKey

  var url: URL { Allowlist.canonicalURL(for: domain) }

  func makeUIViewController(context: Context) -> SFSafariViewController {
    SFSafariViewController(url: url)
  }

  func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

private struct OfficialPageKey: EnvironmentKey {
  static let defaultValue: @MainActor @Sendable (DomainKey) -> AnyView = {
    AnyView(SafariView(domain: $0).ignoresSafeArea())
  }
}

extension EnvironmentValues {
  /// Test seam: what `LinkRow` presents. A test puts an empty page here, because a test never
  /// opens a real one. The app never sets it.
  var officialPage: @MainActor @Sendable (DomainKey) -> AnyView {
    get { self[OfficialPageKey.self] }
    set { self[OfficialPageKey.self] = newValue }
  }
}
