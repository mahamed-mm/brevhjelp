import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

@MainActor
struct TokenTests {
  private func hex(
    _ token: ColorToken, _ style: UIUserInterfaceStyle,
    _ contrast: UIAccessibilityContrast = .normal
  ) throws -> String {
    let traits = UITraitCollection { traits in
      traits.userInterfaceStyle = style
      traits.accessibilityContrast = contrast
    }
    let color = try #require(
      UIColor(named: token.rawValue, in: .main, compatibleWith: traits), "\(token.rawValue)"
    ).resolvedColor(with: traits)
    var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
    #expect(color.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
    let rgb = [red, green, blue].map { String(format: "%02X", Int(($0 * 255).rounded())) }
      .joined()
    return alpha == 1 ? rgb : rgb + String(format: "@%.2f", alpha)
  }

  @Test func everyColourResolves() throws {
    #expect(ColorToken.allCases.count == 38)
    for token in ColorToken.allCases {
      _ = try hex(token, .light)
      _ = try hex(token, .dark)
    }
    // design-system 2.4.
    #expect(try hex(.bg, .light) == "F8F6F3")
    #expect(try hex(.bg, .dark) == "151418")
    #expect(try hex(.primary, .light) == "5B4A8A")
    #expect(try hex(.primary, .dark) == "A99BDC")
    #expect(try hex(.deadlineBg, .light) == "2A2622")
    #expect(try hex(.deadlineBg, .dark) == "E9E4DC")
    #expect(try hex(.scrim, .light) == "1C1A17@0.60")
    #expect(try hex(.deadlineQuoteRule, .dark) == hex(.quoteRule, .light))
  }

  @Test func increaseContrastStrengthensBordersAndSecondaryText() throws {
    for style in [UIUserInterfaceStyle.light, .dark] {
      #expect(try hex(.border, style, .high) == hex(.borderStrong, style))
      #expect(try hex(.textSecondary, style, .high) == hex(.textPrimary, style))
      #expect(try hex(.primary, style, .high) == hex(.primary, style))
    }
  }

  @Test func everySymbolExists() {
    for symbol in Symbol.allCases {
      #expect(UIImage(systemName: symbol.name) != nil, "\(symbol.name)")
      // A fallback is only reached on an older system, so it is checked here too.
      if let fallback = symbol.fallback {
        #expect(UIImage(systemName: fallback) != nil, "\(fallback)")
      }
    }
  }

  @Test func aMissingSymbolNameResolvesToItsFallback() {
    #expect(Symbol.resolve("no.such.symbol", fallback: "globe") == "globe")
    #expect(Symbol.resolve("no.such.symbol", fallback: nil) == "no.such.symbol")
    #expect(Symbol.resolve("camera", fallback: "globe") == "camera")
  }

  private func height(_ style: TypeStyle, _ size: DynamicTypeSize) -> CGFloat {
    let text = Text(verbatim: Array(repeating: "warqadda", count: 30).joined(separator: " "))
      .typeStyle(style)
      .dynamicTypeSize(size)
    return UIHostingController(rootView: text)
      .sizeThatFits(in: CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)).height
  }

  @Test func paragraphHasMoreLineSpacingThanBodyAndBothScale() {
    #expect(height(.paragraph, .large) > height(.body, .large))
    #expect(height(.body, .accessibility5) > height(.body, .large))
    #expect(height(.paragraph, .accessibility5) > height(.body, .accessibility5))
  }
}
