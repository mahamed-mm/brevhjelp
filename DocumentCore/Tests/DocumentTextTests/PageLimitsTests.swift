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
