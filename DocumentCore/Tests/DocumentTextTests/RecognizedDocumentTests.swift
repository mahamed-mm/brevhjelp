import CoreGraphics
import Testing

@testable import DocumentText

func page(_ number: Int, _ strings: String...) -> RecognizedPage {
  RecognizedPage(
    number: number,
    lines: strings.map { TextLine(string: $0, boundingBox: .zero, confidence: 1) })
}

@Test func joinedTextFormat() throws {
  let doc = try RecognizedDocument(pages: [page(1, "A"), page(2, "B")])
  #expect(doc.joinedText == "A\n\u{2014} Page 2 \u{2014}\nB")
}

@Test func joinedTextIsNFC() throws {
  let doc = try RecognizedDocument(pages: [page(1, "a\u{030A}")])
  #expect(doc.joinedText.contains("\u{00E5}"))
  #expect(!doc.joinedText.unicodeScalars.contains("\u{030A}"))
}

@Test func pagesMustBeNumberedFromOne() throws {
  #expect(throws: DocumentTextFailure.invalidPageNumbers) {
    try RecognizedDocument(pages: [page(1, "A"), page(3, "B")])
  }
  #expect(throws: DocumentTextFailure.invalidPageNumbers) {
    try RecognizedDocument(pages: [])
  }
  #expect(throws: Never.self) {
    try RecognizedDocument(pages: [page(1, "A"), page(2, "B")])
  }
}

@Test func descriptionHasCountsOnly() throws {
  let doc = try RecognizedDocument(pages: [page(1, "Hemmelig linje")])
  #expect("\(doc)" == "RecognizedDocument(pages: 1, characters: 14)")
  #expect(!"\(doc)".contains("Hemmelig"))
  #expect(!String(reflecting: doc).contains("Hemmelig"))
}

private func allDescriptions(_ value: some Any) -> String {
  var dumped = ""
  dump(value, to: &dumped)
  return "\(value)|\(String(describing: value))|\(String(reflecting: value))|\(dumped)"
}

@Test func textLineDescriptionHasCountsOnly() {
  let line = TextLine(string: "Hemmelig linje", boundingBox: .zero, confidence: 1)
  #expect(!allDescriptions(line).contains("Hemmelig"))
  #expect("\(line)" == "TextLine(characters: 14)")
}

@Test func pageDescriptionHasCountsOnly() {
  let p = page(1, "Hemmelig linje", "Annen")
  #expect(!allDescriptions(p).contains("Hemmelig"))
  #expect(!allDescriptions(p).contains("Annen"))
  #expect("\(p)" == "RecognizedPage(number: 1, lines: 2, characters: 20)")
}

@Test func documentDumpHasCountsOnly() throws {
  let doc = try RecognizedDocument(pages: [page(1, "Hemmelig linje")])
  #expect(!allDescriptions(doc).contains("Hemmelig"))
}
