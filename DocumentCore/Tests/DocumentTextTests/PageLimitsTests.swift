import Testing

@testable import DocumentText

private func pages(_ count: Int, characters: Int) throws -> RecognizedDocument {
  try RecognizedDocument(
    pages: (1...count).map { page($0, String(repeating: "x", count: characters)) })
}

@Test func softCap() throws {
  #expect(PageLimits.exceedsSoftCap(try pages(7, characters: 10)))
  #expect(!PageLimits.exceedsSoftCap(try pages(6, characters: 10)))
}

@Test func hardCapKeepsWholeFirstPages() throws {
  let result = PageLimits.apply(try pages(11, characters: 3_900))
  #expect(result.document.pageCount == 10)
  #expect(result.truncated)
  #expect(result.document.joinedText.count <= PageLimits.maxCharacters)
  #expect(result.document.pages.map(\.number) == Array(1...10))
}

@Test func withinLimitsIsUntouched() throws {
  let doc = try pages(3, characters: 100)
  let result = PageLimits.apply(doc)
  #expect(!result.truncated)
  #expect(result.document == doc)
}

@Test func singleHugePageIsCut() throws {
  let result = PageLimits.apply(try pages(1, characters: 41_000))
  #expect(result.document.joinedText.count == 40_000)
  #expect(result.truncated)
}

/// The proxy counts code points, so a letter with combining characters is longer to it than to
/// Swift. The cut never splits a character.
@Test func limitCountsUnicodeScalars() throws {
  let result = PageLimits.apply(
    try RecognizedDocument(pages: [page(1, "y" + String(repeating: "x\u{0301}", count: 25_000))]))
  #expect(result.truncated)
  let text = result.document.joinedText
  #expect(text.unicodeScalars.count == 39_999)
  #expect(text.last == "x\u{0301}")
}

@Test func smallerBudgetIsRespected() throws {
  let doc = try pages(3, characters: 100)
  let two = PageLimits.apply(doc, budget: 250)
  #expect(two.truncated)
  #expect(two.document.pageCount == 2)
  let cut = PageLimits.apply(doc, budget: 40)
  #expect(cut.document.joinedText.count == 40)
  for budget in [0, -5] {
    #expect(PageLimits.apply(doc, budget: budget).document.joinedText.isEmpty)
  }
}

// Review M1: the cut runs before redaction, so it must not keep part of a number. A kept
// 10-digit prefix of an ID number escapes both the checksum path (needs 11) and, without a
// label, the label rule, and 10 digits of a fødselsnummer determine the 11th.
// The fake number uses a committed never-valid prefix (010203 123).

@Test(arguments: 0...13)
func cutNeverKeepsPartOfANumber(offset: Int) throws {
  // The number starts `offset` characters before the limit: cut inside it, or ending at it.
  for number in ["010203 12345", "01020312345", "010203-12345"] where offset <= number.count {
    let filler = String(repeating: "x", count: PageLimits.maxCharacters - offset - 1)
    let doc = try RecognizedDocument(pages: [page(1, filler + " " + number + " slutt")])
    let result = PageLimits.apply(doc)
    #expect(result.truncated)
    #expect(result.document.joinedText.count <= PageLimits.maxCharacters)
    #expect(!hasDigit(result.document.joinedText))
    #expect(result.document.joinedText.hasSuffix("x"))
  }
}

@Test func cutRemovesANumberSplitAcrossLines() throws {
  let filler = String(repeating: "x", count: PageLimits.maxCharacters - 8)
  let doc = try RecognizedDocument(pages: [page(1, filler, "010203", "12345 slutt")])
  let result = PageLimits.apply(doc)
  #expect(result.truncated)
  #expect(!hasDigit(result.document.joinedText))
  #expect(result.document.pages[0].lines.count == 1)
  #expect(result.document.joinedText.hasSuffix("x"))
}

@Test func cutKeepsTheLabelButNotItsNumber() throws {
  let filler = String(repeating: "x", count: PageLimits.maxCharacters - 25)
  let doc = try RecognizedDocument(pages: [page(1, filler + " Fødselsnr: 010203 12345 slutt")])
  let text = PageLimits.apply(doc).document.joinedText
  #expect(text.hasSuffix(" Fødselsnr:"))
}

private func hasDigit(_ text: String) -> Bool { text.contains(where: \.isNumber) }

// R45: a trailing token made only of OCR confusables (`lO`, `S`, `|!`) is digits misread as
// letters. It stopped the old loop, so the true digits before it survived the cut. The same
// holds with a `D`, which was a 0 while a digit followed it, and with separators (`-S`).
// The fake number uses a committed never-valid prefix (010203 123).

@Test(arguments: ["S", "lO", "OI", "Z", "|!", "SD", "lDS", "-S", "-lD", "S."])
func cutDropsTrailingConfusableToken(tail: String) throws {
  let number = "010203 123 "
  let filler = String(
    repeating: "x", count: PageLimits.maxCharacters - 1 - number.count - tail.count)
  let doc = try RecognizedDocument(pages: [page(1, filler + " " + number + tail + " slutt")])
  let text = PageLimits.apply(doc).document.joinedText
  #expect(text.count <= PageLimits.maxCharacters)
  let lastToken = text.split(whereSeparator: \.isWhitespace).last ?? ""
  #expect(!lastToken.allSatisfy { OCRConfusables.digitValue($0) != nil })
  #expect(!text.contains("010203"))
  #expect(longestDigitRun(text) < 9)
}

@Test func cutKeepsAWordThatOnlyBeginsWithConfusables() throws {
  let words = " 2026 Sola"
  let filler = String(repeating: "x", count: PageLimits.maxCharacters - words.count)
  let doc = try RecognizedDocument(pages: [page(1, filler + words + " slutt")])
  #expect(PageLimits.apply(doc).document.joinedText.hasSuffix(words))
}

private func longestDigitRun(_ text: String) -> Int {
  var best = 0
  var run = 0
  for c in text {
    run = c.isNumber ? run + 1 : 0
    best = max(best, run)
  }
  return best
}
