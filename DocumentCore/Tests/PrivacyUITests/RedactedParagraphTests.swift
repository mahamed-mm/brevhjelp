import SwiftUI
import Testing

@testable import PrivacyUI

/// Where the pieces of a paragraph end up. The chip of these tests is a red box, so that it can
/// be found among the black words.
@MainActor
@Suite struct RedactedParagraphTests {
  private func draw(
    _ segments: [RedactedSegment], width: CGFloat, chipWidth: CGFloat = 80
  ) throws -> Drawing {
    try Drawing(width: width) { paragraph(segments, chipWidth: chipWidth) }
  }

  private func paragraph(_ segments: [RedactedSegment], chipWidth: CGFloat) -> some View {
    RedactedParagraph(segments, language: nil, chipLabel: "removed", chipLanguage: nil) {
      // As words do, it gets higher when it has to be narrower.
      ViewThatFits(in: .horizontal) {
        Color.red.frame(width: chipWidth, height: 20)
        Color.red.frame(height: 40)
      }
    }
    .font(.system(size: 17))
    .foregroundStyle(.black)
  }

  @Test func chipsFlowInlineWithTheText() throws {
    let drawing = try draw([.text("Nummer "), .chip, .text(" i dag")], width: 300)
    let chip = try #require(drawing.box(.red))
    let text = try #require(drawing.box(.black))
    #expect(drawing.size.height < 40)
    #expect(text.minX < chip.minX && text.maxX > chip.maxX)
    #expect(text.minY >= chip.minY - 5 && text.maxY <= chip.maxY + 5)
    // A space on both sides, as in the letter.
    let before = try #require(
      drawing.box(.black, in: CGRect(x: 0, y: 0, width: chip.minX, height: drawing.size.height)))
    #expect((2...8).contains(chip.minX - before.maxX))
  }

  @Test func aChipThatDoesNotFitMovesToItsOwnLineAsOneUnit() throws {
    let drawing = try draw([.text("Nummer "), .chip, .text(" i dag")], width: 120)
    let chip = try #require(drawing.box(.red))
    #expect(chip.size == CGSize(width: 80, height: 20))
    #expect(chip.minX == 0)
    let first = try #require(drawing.rows(.black).first)
    #expect(first.maxY <= chip.minY)
  }

  @Test func aChipIsNeverWiderThanTheParagraph() throws {
    let drawing = try draw([.text("Nr. "), .chip, .text(" i dag")], width: 100, chipWidth: 250)
    let chip = try #require(drawing.box(.red))
    #expect(chip == CGRect(x: 0, y: chip.minY, width: 100, height: 40))
    // Nothing shares the lines of a chip that has more than one.
    #expect(drawing.rows(.black).allSatisfy { $0.maxY <= chip.minY || $0.minY >= chip.maxY })
  }

  /// A comma alone at the start of a line looks like a mistake in the letter.
  @Test func punctuationStaysWithTheChip() throws {
    let drawing = try draw([.text("Nr. ("), .chip, .text("), i dag")], width: 100, chipWidth: 250)
    let chip = try #require(drawing.box(.red))
    let beside = CGRect(x: 0, y: chip.minY, width: 100, height: chip.height)
    let marks = try #require(drawing.box(.black, in: beside))
    #expect(marks.minX < chip.minX && marks.maxX > chip.maxX)
    #expect(chip.width > 70)
  }

  @Test func theLinesOfTheLetterAreKept() throws {
    let drawing = try draw([.text("Kari\n"), .chip, .text("\nOslo")], width: 300)
    let chip = try #require(drawing.box(.red))
    #expect(chip.minX == 0)
    let rows = drawing.rows(.black)
    #expect(rows.count == 2)
    #expect(rows.first.map { $0.maxY <= chip.minY + 2 } == true)
    #expect(rows.last.map { $0.minY >= chip.maxY } == true)
    // One empty line stays one empty line.
    let apart = try draw([.text("Kari\n\n"), .chip, .text("\nOslo")], width: 300)
    #expect((15...30).contains(apart.size.height - drawing.size.height))
  }

  @Test func twoChipsAreTwo() throws {
    let drawing = try draw([.chip, .chip], width: 300)
    #expect(drawing.box(.red)?.width == 160)
    let apart = try draw([.chip, .text(" "), .chip], width: 300)
    #expect(try #require(apart.box(.red)).width > 162)
  }

  /// Beside a chip a number is kept whole as it is elsewhere.
  @Test func numbersBesideAChipStayWhole() throws {
    let segments: [RedactedSegment] = [.chip, .text(" Det er 1 180 kr")]
    let number = try draw([.text("1 180")], width: 300)
    let width = try #require(number.box(.black)).width + 6
    let rows = try draw(segments, width: width, chipWidth: 20).rows(.black)
    #expect(rows.count == 4)
    #expect(try #require(rows.dropFirst(2).first).width > width - 8)
  }

  /// One that is wider than the line breaks between its digit groups, and fills the lines.
  @available(iOS 18, *)
  @Test func aNumberThatIsTooWideBesideAChipBreaksBetweenItsGroups() throws {
    let text = " Ring 12 34 56 78 90 12 før 23.01.2027 kl. 10"
    func lines(_ width: CGFloat) throws -> [String] {
      try drawnLines(of: text, width: width) { paragraph([.chip, .text(text)], chipWidth: 20) }
    }
    // The date takes 84 pt.
    #expect(
      try lines(80) == ["Ring", "12 34 56", "78 90 12", "før", "23.01.", "2027 kl.", "10"])
    #expect(try lines(90) == ["Ring 12", "34 56 78", "90 12 før", "23.01.2027", "kl. 10"])
    let groups = text.split { !$0.isNumber }
    for width in stride(from: 45, through: 200, by: 5) {
      let lines = try lines(CGFloat(width))
      #expect(lines.flatMap { $0.split { !$0.isNumber } } == groups, "\(width): \(lines)")
    }
  }

  /// 72 pt of the screen are not for the text of a letter, and 100 not for that of a quote.
  private static let measured: [(inset: CGFloat, segments: [RedactedSegment])] = [
    (
      72,
      [
        .text("Saken gjelder "), .chip,
        .text(". Du kan ringe oss på 12 34 56 78 mellom kl. 09.00 og 15.00."),
      ]
    ),
    (72, [.text("Dato: 12.12.2026\nSaksnummer: SAK-2026-TEST-01\nFødselsnummer: "), .chip]),
    (72, [.text("Fødselsnummer: "), .chip, .text("\nVi skrev til deg 12.12.2026 om saken din.")]),
    (
      72,
      [
        .text("Vedtaket gjelder deg, fødselsnummer "), .chip,
        .text(". Du får 1 180 kroner per dag fra 01.12.2026."),
      ]
    ),
    (72, [.text("Krav om tilbakebetaling av dagpenger")]),
    (100, [.text("«Ring +47 12 34 56 78.»")]),
    (
      100,
      [
        .text(
          "«Du får 1 180 kroner per dag fra 01.12.2026 til 23.01.2027, se SAK-2026-TEST-01.»")
      ]
    ),
    (
      100,
      [
        .text("«Kravet på 12 500 kroner må betales til konto 1234 56 78901 innen 23.01.2027.»")
      ]
    ),
    (100, [.text("«Beløpet 12.500,00 må betales med KID 123 456 789 012 345 678.»")]),
    (100, [.text("«Klagen må være hos oss innen 23.01.2027, se www.skatteetaten.no/klage.»")]),
    (100, [.text("«Fra 12. 12. 2026, senest 23. januar 2027 (arbeidssøker), må du sende det.»")]),
    (
      72,
      [.text("Nr. "), .chip, .text(" gjelder 12. 12. 2026–23. januar 2027, og Janaayo 23, 2027.")]
    ),
  ]

  @available(iOS 18, *)
  private func lines(
    of segments: [RedactedSegment], width: CGFloat, size: DynamicTypeSize, scale: CGFloat
  ) -> TextLines {
    TextLines(width: width, scale: scale) {
      RedactedParagraph(
        segments, language: "nb", chipLabel: "removed", chipLanguage: nil, chipLineSpacing: 2
      ) {
        Text(verbatim: "Nummer fjernet").font(.headline).padding(4)
      }
      .font(.body.monospacedDigit()).lineSpacing(3).dynamicTypeSize(size)
    }
  }

  /// A line that was not measured is printed over the next paragraph.
  @available(iOS 18, *)
  @Test(arguments: [3, 2] as [CGFloat])
  func theLastLineIsInsideTheParagraph(scale: CGFloat) {
    var faults: [String] = []
    for (number, (inset, segments)) in Self.measured.enumerated() {
      for screen in Letter.screens {
        for size in DynamicTypeSize.allCases {
          let lines = lines(of: segments, width: screen - inset, size: size, scale: scale)
          // Below a chip there are the 4 pt of its edge.
          if !(-5...1).contains(lines.overhang) || !lines.overprints.isEmpty {
            faults.append("\(number) on \(screen) at \(size): \(lines.overhang)")
          }
        }
      }
    }
    #expect(faults == [])
  }

  /// It is measured in the room there is, and may be placed in less than a pixel more or less, or
  /// in the size it said, give or take the same.
  @available(iOS 18, *)
  @Test(arguments: [3, 2] as [CGFloat])
  func aPixelMakesNoOtherLines(scale: CGFloat) {
    var faults: [String] = []
    for (number, (inset, segments)) in Self.measured.enumerated() {
      for screen in [375, 390, 402] as [CGFloat] {
        for size in DynamicTypeSize.allCases {
          let measured = lines(of: segments, width: screen - inset, size: size, scale: scale)
          let pixel = 0.98 / scale
          for width in [
            screen - inset - pixel, screen - inset + pixel, measured.size.width,
            measured.size.width - pixel, measured.size.width + pixel,
          ] {
            let placed = lines(of: segments, width: width, size: size, scale: scale)
            if placed.boxes.count != measured.boxes.count
              || abs(placed.size.height - measured.size.height) > 0.1
            {
              faults.append(
                """
                \(number) at \(size), \(measured.size) in \(screen - inset), is \(placed.size) \
                in \(width)
                """)
            }
          }
        }
      }
    }
    #expect(faults.isEmpty, "\(faults.count), as \(faults.prefix(6))")
  }

  /// Without a chip it is drawn as the system draws a paragraph.
  @Test func withoutAChipItIsOrdinaryText() throws {
    let words = "Klagefristen er 6 uker fra datoen på dette brevet."
    let ours = try draw([.text(words)], width: 200)
    let plain = try Drawing(width: 200) {
      SensitiveText(words).font(.system(size: 17)).foregroundStyle(.black)
    }
    #expect(ours.rows(.black).count > 1)
    #expect(ours.rows(.black) == plain.rows(.black))
  }

  /// SpikeLab's view is the same paragraph.
  @Test func redactionChipTextFlows() throws {
    let text = try makeRedacted("Nr. [ID number removed] i dag")
    let drawing = try Drawing(width: 390) {
      RedactionChipText(text, chipLabel: "removed").font(.system(size: 17))
    }
    #expect(drawing.size.height < 40)
  }
}
