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
    ("SAK-2026-TEST-01", "SAK-|2026-TEST-|01"),
    ("1.12.2026.", "1.|12.|2026."),
    ("Søknad nr. 5 er innvilget.", "Søknad nr. 5 er innvilget."),
    ("", ""),
  ])
  func aBreakFollowsEverySeparator(text: String, expected: String) {
    #expect(LineBreaks.betweenDigitGroups(text) == expected.replacing("|", with: "\u{200B}"))
  }

  /// The lines of `SensitiveText(text)`, whichever of its two forms is drawn.
  @available(iOS 18, *)
  @MainActor private func lines(
    of text: String, size: CGFloat, width: CGFloat, height: CGFloat? = nil
  ) throws -> [String] {
    let forms = [LineBreaks.forAWideLine(text), LineBreaks.forANarrowLine(text)]
    return try drawnLines(of: forms, width: width) {
      SensitiveText(text).font(.system(size: size).monospacedDigit())
        .frame(height: height, alignment: .top)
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
      let lines = try lines(of: text, size: 53, width: CGFloat(width))
      #expect(lines.flatMap { $0.split { !$0.isNumber } } == groups, "\(width): \(lines)")
    }
  }

  /// A number moves to the next line whole when the line can hold it. "1" and "180 kroner" on
  /// two lines are only for a line that is too narrow.
  @available(iOS 18, *)
  @Test @MainActor func aNumberThatFitsIsNotBroken() throws {
    let text = "Du får dagpenger fra 01.12.2026. Det er 1 180 kroner per dag. Ring 12 34 56 78."
    for width in stride(from: 110, through: 400, by: 7) {
      let lines = try lines(of: text, size: 17, width: CGFloat(width))
        .map { $0.replacing("\u{2060}", with: "") }
      #expect(lines.count > 1)
      for number in ["01.12.2026.", "1 180", "12 34 56 78."] {
        #expect(lines.contains { $0.contains(number) }, "\(width): \(lines)")
      }
    }
  }

  /// A word wider than the line breaks anywhere, and then the mark after it could be left alone.
  @available(iOS 18, *)
  @Test(arguments: [
    "«Vi har mottatt søknaden om arbeidsavklaringspenger»", "«Du får dagpenger»",
    "Du får arbeidsavklaringspenger.", "«Klagefristen er 6 uker fra datoen på dette brevet.»",
    "«Dato: 12.12.2026»",
  ])
  @MainActor func theLastMarkIsNeverAlone(text: String) throws {
    for width in stride(from: 170, through: 350, by: 3) {
      let last = try #require(try lines(of: text, size: 53, width: CGFloat(width)).last)
      #expect(last.contains { $0.isLetter || $0.isNumber }, "\(width): \(last)")
    }
  }

  /// "…" in the place of a date or a phone number is worse than text that needs more room.
  @available(iOS 18, *)
  @Test(arguments: [
    "Klagefristen er 6 uker fra datoen på dette brevet.",
    "Har du spørsmål, kan du ringe oss på 12.34.56.78.",
  ])
  @MainActor func letterTextIsNeverCut(text: String) throws {
    for height in [10, 25, 60] {
      let lines = try lines(of: text, size: 17, width: 200, height: CGFloat(height))
      #expect(lines.count > 1)
      #expect(lines.joined() == text, "\(height): \(lines)")
    }
  }
}
