import SwiftUI
import UIKit

/// What the app gives the cover: its own colours and its name. Never letter text.
public struct PrivacyCoverStyle: Sendable {
  let background: UIColor
  let foreground: UIColor
  let title: String

  public init(background: UIColor, foreground: UIColor, title: String) {
    self.background = background
    self.foreground = foreground
    self.title = title
  }
}

/// A fill, and with a style the title in its middle. Nothing else, and nothing for VoiceOver:
/// the cover is for the system's picture of the app, not for the person.
final class PrivacyCoverView: UIView {
  init(style: PrivacyCoverStyle?) {
    super.init(frame: .zero)
    backgroundColor = style?.background ?? .systemBackground
    accessibilityElementsHidden = true
    guard let style else { return }
    let title = UILabel()
    title.text = style.title
    title.textColor = style.foreground
    title.font = UIFontMetrics(forTextStyle: .title1)
      .scaledFont(for: .systemFont(ofSize: 28, weight: .semibold))
    title.adjustsFontForContentSizeCategory = true
    title.numberOfLines = 0
    title.textAlignment = .center
    title.translatesAutoresizingMaskIntoConstraints = false
    addSubview(title)
    NSLayoutConstraint.activate([
      title.centerXAnchor.constraint(equalTo: centerXAnchor),
      title.centerYAnchor.constraint(equalTo: centerYAnchor),
      title.leadingAnchor.constraint(greaterThanOrEqualTo: layoutMarginsGuide.leadingAnchor),
    ])
  }

  @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not in a nib") }
}

/// The same view for SwiftUI, so that there is one cover.
private struct PrivacyCover: UIViewRepresentable {
  let style: PrivacyCoverStyle?

  func makeUIView(context: Context) -> PrivacyCoverView { PrivacyCoverView(style: style) }
  func updateUIView(_ view: PrivacyCoverView, context: Context) {}
}

private struct PrivacyCoverModifier: ViewModifier {
  let style: PrivacyCoverStyle?
  let whileInactive: Bool

  @Environment(\.scenePhase) private var scenePhase

  private var isNeeded: Bool {
    switch scenePhase {
    case .active: false
    case .inactive: whileInactive
    default: true
    }
  }

  func body(content: Content) -> some View {
    content.overlay {
      if isNeeded {
        PrivacyCover(style: style)
          .ignoresSafeArea()
          .accessibilityHidden(true)
      }
    }
  }
}

extension View {
  /// Covers the view whenever the scene is not active, so the app switcher snapshot shows no
  /// letter content. Without a style the cover is a neutral fill.
  ///
  /// `whileInactive` is false where the view may be seen in a scene that is only inactive, as
  /// behind a question of the system. In the background it is always covered.
  public func privacyCover(
    style: PrivacyCoverStyle? = nil, whileInactive: Bool = true
  ) -> some View {
    modifier(PrivacyCoverModifier(style: style, whileInactive: whileInactive))
  }
}
