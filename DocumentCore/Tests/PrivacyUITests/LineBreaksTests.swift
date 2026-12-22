import SwiftUI
import Testing

@testable import PrivacyUI

@Suite struct LineBreaksTests {
  @Test(arguments: [
    ("23.01.2027", "23.|01.|2027"),
    ("12 34 56 78", "12 34 56 78"),
    ("(12) 34-56-78", "(12) 34-|56-|78"),
    ("Dato: 12.12.2026", "Dato: 12.|12.|2026"),
    ("12\u{A0}34", "12\u{A0}|34"),
    ("kl. 10:30, side 1/2", "kl. 10:|30, side 1/|2"),
    ("SAK-2026-TEST-01", "SAK-|2026-|TEST-|01"),
    ("1.12.2026.", "1.|12.|2026."),
    ("Søknad nr. 5 er innvilget.", "Søknad nr. 5 er innvilget."),
    ("", ""),
  ])
  func aBreakFollowsEverySeparator(text: String, expected: String) {
    #expect(LineBreaks.betweenDigitGroups(text) == expected.replacing("|", with: "\u{200B}"))
  }

  @available(iOS 18, *)
  @MainActor private func lines(
    of text: String, size: DynamicTypeSize, width: CGFloat, height: CGFloat? = nil
  ) throws -> [String] {
    try drawnLines(of: text, width: width) {
      SensitiveText(text).font(.body.monospacedDigit()).dynamicTypeSize(size)
        .frame(height: height, alignment: .top)
    }
  }

  /// "uke" is another time limit than "uker". A word, a number or an address is broken only when
  /// it is wider than the line by itself, whatever else the text holds.
  @available(iOS 18, *)
  @Test(arguments: Letter.samples, [DynamicTypeSize.large, .accessibility3, .accessibility5])
  @MainActor func whatFitsOnALineIsWhole(letter: Letter, size: DynamicTypeSize) throws {
    for width in stride(from: size == .large ? 60 : 170, through: 370, by: 13) {
      let lines = try lines(of: letter.text, size: size, width: CGFloat(width))
      let faults = try letter.faults(in: lines, width: CGFloat(width)) { piece in
        piece.font(.body.monospacedDigit()).dynamicTypeSize(size)
      }
      #expect(faults == [], "\(width): \(lines)")
    }
  }

  /// Body at AX5 is 53 pt, and a card is 302 pt wide inside a quote. A date split inside a group
  /// can be read as another date (design-system 3.2).
  @available(iOS 18, *)
  @Test(arguments: [
    "23.01.2027", "12 34 56 78", "«Dato: 12.12.2026»", "«Frist: 23-01-2027»",
    "Saksnummer: SAK-2026-TEST-01", "12\u{A0}34\u{A0}56\u{A0}78",
  ])
  @MainActor func digitGroupsStayWholeAtAX5(text: String) throws {
    let groups = text.split { !$0.isNumber }
    // From the narrowest line that holds "2026»".
    for width in stride(from: 170, through: 330, by: 10) {
      let lines = try lines(of: text, size: .accessibility5, width: CGFloat(width))
      #expect(lines.flatMap { $0.split { !$0.isNumber } } == groups, "\(width): \(lines)")
    }
  }

  /// Numbers run from left to right in every language: "2026.12.12." would be another date.
  @available(iOS 18, *)
  @Test @MainActor func aNumberIsNotMirrored() throws {
    let text = "12.12.2026 12 34 56 78 90 12"
    for width in stride(from: 170, through: 370, by: 25) {
      func lines(_ direction: LayoutDirection) throws -> [String] {
        try drawnLines(of: text, width: CGFloat(width)) {
          SensitiveText(text).font(.body).dynamicTypeSize(.accessibility3)
            .environment(\.layoutDirection, direction)
        }
      }
      let expected = try lines(.leftToRight)
      #expect(!expected.isEmpty)
      #expect(try lines(.rightToLeft) == expected, "\(width)")
    }
  }

  /// As few lines as the system makes, and its own hyphens: "Fødsel-snummer" is not how the word
  /// is divided.
  @available(iOS 18, *)
  @Test(arguments: [
    ("SAK-2026-TEST-01 er åpen 12 34 56 78 90 12", ["SAK-2026-", "TEST-01 er"]),
    ("Fødselsnummer: 12 34 56 78 90 12", ["Fødselsnum‐", "mer:"]),
    ("Ditt fødselsnummer.", ["Ditt", "fødselsnum‐", "mer."]),
  ])
  @MainActor func aWordThatIsTooWideIsDividedAsUsual(text: String, expected: [String]) throws {
    let lines = try lines(of: text, size: .accessibility5, width: 330)
    #expect(Array(lines.prefix(expected.count)) == expected, "\(lines)")
  }

  /// A word wider than the line breaks anywhere, and then the mark after it could be left alone.
  @available(iOS 18, *)
  @Test(arguments: [
    "«Vi har mottatt søknaden om arbeidsavklaringspenger»", "«Du får dagpenger»",
    "Du får arbeidsavklaringspenger.", "«Klagefristen er 6 uker fra datoen på dette brevet.»",
    "«Dato: 12.12.2026»",
  ])
  @MainActor func theLastMarkIsNeverAlone(text: String) throws {
    for width in stride(from: 170, through: 350, by: 7) {
      let last = try #require(
        try lines(of: text, size: .accessibility5, width: CGFloat(width)).last)
      #expect(last.contains { $0.isLetter || $0.isNumber }, "\(width): \(last)")
    }
  }

  /// "…" in the place of a date or a phone number is worse than text that needs more room.
  @available(iOS 18, *)
  @Test(arguments: [
    "Klagefristen er 6 uker fra datoen på dette brevet.",
    "Ring oss på +47 12 34 56 78 innen tre uker.",
  ])
  @MainActor func letterTextIsNeverCut(text: String) throws {
    for (height, width) in [(10, 200), (25, 200), (60, 200), (25, 110)] {
      let lines = try lines(
        of: text, size: .large, width: CGFloat(width), height: CGFloat(height))
      #expect(lines.count > 1)
      #expect(lines.joined(separator: " ") == text, "\(height): \(lines)")
    }
  }
}
