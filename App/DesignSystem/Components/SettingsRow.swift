import SwiftUI

/// The rows of Settings that belong together, in one frame (design-system 6.23).
struct SettingsGroup<Rows: View>: View {
  @ViewBuilder let rows: Rows

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: Radius.control)
    VStack(spacing: 0) { rows }
      .clipShape(shape)
      .overlay { shape.strokeBorder(Color(.border), lineWidth: Size.edge) }
  }
}

/// One row of a `SettingsGroup`. Each row draws the line above itself.
struct SettingsRow: View {
  enum Style {
    case normal
    /// Deletes something: red, always with the trash symbol and never with a chevron.
    case destructive
  }

  private let title: String
  private let value: String?
  private let line: String?
  private let symbol: Symbol?
  private let style: Style
  private let action: (() -> Void)?

  /// `value` stands beside the title and `line` explains it underneath. Without an `action` the
  /// row is text: no chevron, and not a button.
  init(
    _ title: String, value: String?, line: String?, symbol: Symbol? = nil, style: Style,
    action: (() -> Void)?
  ) {
    self.title = title
    self.value = value
    self.line = line
    self.symbol = style == .destructive ? .trash : symbol
    self.style = style
    self.action = action
  }

  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @ScaledMetric(relativeTo: .headline) private var iconColumn = Space.s6

  var body: some View {
    if let action {
      Button(role: style == .destructive ? .destructive : nil, action: action) { content }
        .buttonStyle(SettingsRowStyle())
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: spokenValue))
    } else {
      content
        .settingsRow(fill: .surface)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: spokenValue))
    }
  }

  private var spokenValue: String {
    [value, line].compactMap { $0 }.joined(separator: ", ")
  }

  private var opensSomething: Bool { action != nil && style == .normal }

  @ViewBuilder private var content: some View {
    if dynamicTypeSize.stacksSymbols {
      VStack(alignment: .leading, spacing: Space.s2) {
        // The trash is kept above the words; the other symbols only decorate them (5.4).
        if style == .destructive { icon }
        titleAndValue
        if opensSomething { chevron.frame(maxWidth: .infinity, alignment: .trailing) }
        explanation
      }
    } else {
      VStack(alignment: .leading, spacing: Space.s1) {
        HStack(alignment: .firstTextBaseline, spacing: Space.iconText) {
          // Equally wide, so that the titles of a group start at the same place.
          icon?.frame(width: iconColumn)
          titleAndValue
          if opensSomething { chevron }
        }
        explanation
      }
    }
  }

  private var titleColor: ColorToken { style == .destructive ? .destructive : .textPrimary }

  private var icon: (some View)? {
    symbol.map {
      SymbolImage(symbol: $0, style: .headline).foregroundStyle(Color(titleColor))
    }
  }

  private var chevron: some View {
    SymbolImage(symbol: .chevronForward, style: .headline)
      .foregroundStyle(Color(.textSecondary))
  }

  /// Beside each other when both fit on one line, otherwise the value underneath.
  private var titleAndValue: some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline, spacing: Space.s3) {
        titleText
        Spacer(minLength: 0)
        valueText
      }
      VStack(alignment: .leading, spacing: Space.s1) {
        titleText
        valueText
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private var titleText: some View {
    Text(verbatim: title)
      .typeStyle(.headline)
      .foregroundStyle(Color(titleColor))
      .multilineTextAlignment(.leading)
  }

  @ViewBuilder private var valueText: some View {
    if let value { secondary(value, .body) }
  }

  @ViewBuilder private var explanation: some View {
    if let line { secondary(line, .paragraph) }
  }

  private func secondary(_ text: String, _ style: TypeStyle) -> some View {
    Text(verbatim: text)
      .typeStyle(style)
      .foregroundStyle(Color(.textSecondary))
      .multilineTextAlignment(.leading)
  }
}

private struct SettingsRowStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.settingsRow(fill: configuration.isPressed ? .primaryTint : .surface)
  }
}

extension View {
  fileprivate func settingsRow(fill: ColorToken) -> some View {
    padding(Space.s4)
      .frame(maxWidth: .infinity, minHeight: Size.row, alignment: .leading)
      .controlSurface(Rectangle(), fill: fill, isInGroup: true)
      .overlay(alignment: .top) { Color(.border).frame(height: Size.edge) }
  }
}
