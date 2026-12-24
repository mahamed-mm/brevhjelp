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

  @Test(arguments: [
    ("en\nto\ntre\nfire\nfem", 2, ["en\nto", "tre\nfire", "fem"]),
    // A line that needs three lines counts as three.
    ("Vi har behandlet saken\nto\ntre", 3, ["Vi har behandlet saken", "to\ntre"]),
    // Not at the space that comes first.
    ("en\nto ord\ntre", 2, ["en\nto ord", "tre"]),
    ("Vi har behandlet saken din", 2, ["Vi har behandlet ", "saken din"]),
    ("Beløpet er 1 180 200 kroner nå", 1, ["Beløpet ", "er 1 180 200 ", "kroner nå"]),
    ("en\n\n\nto\n", 2, ["en\n", "\nto\n"]), ("en\nto", 2, ["en\nto"]), ("", 1, [""]),
    (String(repeating: "x", count: 100), 1, [String(repeating: "x", count: 100)]),
  ])
  func aLongTextIsCutAtTheEndOfALine(text: String, limit: Int, blocks: [String]) {
    #expect(LineBreaks.drawnBlocks(of: text, lines: limit) == blocks)
  }

  /// Where it is cut nobody sees it: the same lines at the same places.
  @Test(arguments: [DynamicTypeSize.large, .accessibility5], [2, 3] as [CGFloat])
  @MainActor func theCutIsNotSeen(size: DynamicTypeSize, scale: CGFloat) throws {
    let text = """
      Vi har behandlet søknaden din om dagpenger.
      Beløp: 1 180 kroner fra 01.12.2026
      Kari

      Klagefristen er 6 uker fra dagens dato.
      Du kan klage til NAV.
      Hilsen
      NAV Oslo
      """
    for spacing in [0, 4.3] as [CGFloat] {
      func draw(_ limit: Int) throws -> Drawing {
        try Drawing(width: 322, scale: scale) {
          SensitiveText(text, linesInOneText: limit).font(.body.monospacedDigit())
            .foregroundStyle(.black).lineSpacing(spacing).dynamicTypeSize(size)
        }
      }
      let whole = try draw(.max)
      for limit in [6, 9] {
        let blocks = LineBreaks.drawnBlocks(of: text, lines: limit).count
        #expect(blocks > 1)
        let cut = try draw(limit)
        let (lines, expected) = (cut.rows(.black), whole.rows(.black))
        #expect(lines.count == expected.count)
        // The height of each text is rounded up to a pixel.
        let pixels = CGFloat(blocks - 1) * 2 / scale + 0.01
        #expect(abs(cut.size.height - whole.size.height) <= pixels)
        for (line, other) in zip(lines, expected) {
          #expect(abs(line.minY - other.minY) <= pixels, "\(line) \(other)")
          #expect(line.minX == other.minX && line.maxX == other.maxX)
        }
      }
    }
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

  /// "Dato: 12." and "12.2026" on the next line is read as another date (P190). The widths are
  /// those of a quote on a screen of 375 and of 402 pt.
  @available(iOS 18, *)
  @Test(arguments: LetterDate.samples, DynamicTypeSize.allCases)
  @MainActor func aDateIsSplitOnlyBeforeItsYear(date: LetterDate, size: DynamicTypeSize) throws {
    for date in [date, date.quoted] {
      for width in [275, 302] as [CGFloat] {
        let lines = try lines(of: date.text, size: size, width: width)
        let faults = date.faults(in: lines, width: width) { piece in
          piece.font(.body.monospacedDigit()).dynamicTypeSize(size)
        }
        #expect(faults == [], "\(width): \(lines)")
      }
    }
  }

  @available(iOS 18, *)
  @MainActor private func ownWidth(_ word: String, _ size: DynamicTypeSize) -> CGFloat {
    TextLines(width: 400) {
      Text(verbatim: word).font(.body.monospacedDigit()).fixedSize().dynamicTypeSize(size)
    }.size.width
  }

  /// A comma at the start of a line looks like a mistake in the letter (P196). It is there only
  /// when the line cannot hold the word with its marks.
  @available(iOS 18, *)
  @Test(arguments: [
    "Du er registrert som arbeidsledig (arbeidssøker), og må sende meldekort.",
    "Du får arbeidsavklaringspenger, som du søkte om. Husk oppfølgingssamtalen! Vi ringer deg.",
  ])
  @MainActor func noLineBeginsWithAMark(text: String) throws {
    for size in [DynamicTypeSize.accessibility3, .accessibility5] {
      let marked = text.split(separator: " ").filter { $0.last?.isPunctuation == true }
        .map { (word: String($0), width: ownWidth(String($0), size)) }
      for width in stride(from: 170, through: 350, by: 5) {
        let lines = try lines(of: text, size: size, width: CGFloat(width))
        #expect(!lines.isEmpty)
        for line in lines.dropFirst() where ",.!)".contains(line.first ?? ",") {
          // Within a point it can go both ways.
          #expect(
            marked.contains { word in
              word.width + 1 > CGFloat(width)
                && line.prefix { $0 != " " }.allSatisfy(\.isPunctuation)
                && word.word.hasSuffix(line.prefix { $0 != " " })
            }, "\(width) at \(size): \(lines)")
        }
      }
    }
  }

  /// "(arbeidssøker" and "), og må" is easier to read than "(arbeidssøke" and "r), og må" (P218).
  /// Beside a date that is too wide each word is drawn by itself, and the same holds.
  @available(iOS 18, *)
  @Test(arguments: [
    "Du er registrert som (arbeidssøker), og må sende meldekort.",
    "Du er registrert som (arbeidssøker), og må sende det innen 23. september 2027 til NAV.",
  ])
  @MainActor func aWordIsNotBrokenForTheMarksAfterIt(text: String) throws {
    let size = DynamicTypeSize.accessibility5
    let (word, marked) = (ownWidth("(arbeidssøker", size), ownWidth("(arbeidssøker),", size))
    var narrow = 0
    for width in stride(from: word.rounded(.up) + 1, to: marked + 20, by: 3) {
      let lines = try lines(of: text, size: size, width: width)
      #expect(lines.contains { $0.contains("(arbeidssøker") }, "\(width): \(lines)")
      if width < marked { narrow += 1 }
    }
    #expect(narrow > 3)
  }

  /// The last word keeps its rule: its marks never stand alone on the last line.
  @available(iOS 18, *)
  @Test(arguments: ["Du er (arbeidssøker).", "Du er (arbeidssøker). \n"])
  @MainActor func theLastWordGivesItsMarksALetter(text: String) throws {
    let size = DynamicTypeSize.accessibility5
    let width = ownWidth("(arbeidssøker", size).rounded(.up) + 1
    #expect(
      try lines(of: text, size: size, width: width).filter { !$0.isEmpty }.suffix(2)
        == ["(arbeidssøke", "r)."])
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
