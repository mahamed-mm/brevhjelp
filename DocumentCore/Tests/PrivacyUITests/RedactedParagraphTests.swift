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
    try Drawing(width: width) {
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

  /// Beside a chip a number is kept whole as it is elsewhere, and breaks between its groups when
  /// the line cannot hold it.
  @Test func numbersBesideAChipStayWhole() throws {
    let segments: [RedactedSegment] = [.chip, .text(" Det er 1 180 kr")]
    let number = try draw([.text("1 180")], width: 300)
    let width = try #require(number.box(.black)).width + 6
    let rows = try draw(segments, width: width, chipWidth: 20).rows(.black)
    #expect(rows.count == 4)
    #expect(try #require(rows.dropFirst(2).first).width > width - 8)
    let narrow = try draw(segments, width: width - 12, chipWidth: 20).rows(.black)
    #expect(narrow.count == 5)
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
