import Testing

@testable import DocumentText

@Test func markerOne() {
  #expect(PageMarker.literal(page: 1) == "\u{2014} Page 1 \u{2014}")
}

@Test func markerTwoDigit() {
  #expect(PageMarker.literal(page: 10) == "\u{2014} Page 10 \u{2014}")
}

@Test func pagesFound() {
  #expect(
    PageMarker.pages(in: "a\n\u{2014} Page 1 \u{2014}\nb\n\u{2014} Page 2 \u{2014}") == [1, 2])
}

@Test func lookalikeDashIsNotMarker() {
  #expect(PageMarker.pages(in: "\u{2013} Page 3 \u{2013}\n- Page 4 -") == [])
}

@Test func pagesTwoDigit() {
  #expect(PageMarker.pages(in: PageMarker.literal(page: 12)) == [12])
  #expect(
    PageMarker.pages(in: "\u{2014} Page 9 \u{2014}\nx\n\u{2014} Page 10 \u{2014}") == [9, 10])
}

@Test func nonASCIIDigitsRejected() {
  #expect(PageMarker.pages(in: "\u{2014} Page \u{0663} \u{2014}") == [])
}
