import DocumentText
import Testing

@testable import Redaction

@Suite("CandidateScanner")
struct CandidateScannerTests {
  private func found(_ text: String, _ counts: ClosedRange<Int> = 11...11) -> [Candidate] {
    CandidateScanner.candidates(in: text, digitCounts: counts)
  }

  @Test(
    "printed forms yield one 11-digit candidate",
    arguments: [
      "01020312345", "010203 12345", "010203-12345", "010203.12345", "01 02 03 12345",
      "010203\n   12345", "O1O2O3 12345", "0l0203 1234S",
    ])
  func printedForms(_ text: String) {
    let result = found("ref: " + text + " til")
    #expect(result.count == 1)
    #expect(result.first?.digits.count == 11)
    if let c = result.first {
      #expect(String("ref: " + text + " til")[c.range] == text)
    }
  }

  @Test("digits are mapped")
  func mapping() {
    let c = found("0l0203 1234S").first
    #expect(c?.digits == [0, 1, 0, 2, 0, 3, 1, 2, 3, 4, 5])
    #expect(c?.trueDigitCount == 9)
  }

  /// Review T5c: every row of the pipeline 2.2 confusable table, one at a time, in the
  /// 10th position of a committed never-valid number (prefix 010203 123 kept), so it sits
  /// between digits (the `D` rule) and away from a window edge (the `|`/`!` trim).
  @Test(
    "each confusable maps to its digit",
    arguments: [
      ("O", 0), ("o", 0), ("Q", 0), ("D", 0), ("I", 1), ("l", 1), ("|", 1), ("!", 1),
      ("í", 1), ("ì", 1), ("S", 5), ("s", 5), ("B", 8), ("Z", 2), ("z", 2), ("G", 6),
    ] as [(Character, Int)])
  func confusableMapping(_ seen: Character, _ value: Int) {
    let text = "ref: 010203 123" + String(seen) + "5 til"
    let expected = [0, 1, 0, 2, 0, 3, 1, 2, 3, value, 5]
    let run = found(text).first
    #expect(found(text).count == 1)
    #expect(run?.digits == expected)
    #expect(run?.trueDigitCount == 10)
    let windows = CandidateScanner.windows(in: text, length: 11)
    #expect(windows.map(\.digits) == [expected])
  }

  @Test(
    "each separator works alone",
    arguments: ["\u{00A0}", "\u{202F}", "\t", "\u{2013}", "/", ":"])
  func separatorsAllowed(_ sep: String) {
    #expect(found("010203" + sep + "12345").count == 1)
  }

  @Test func twoNonWhitespaceSeparatorsRejected() {
    #expect(found("01..0203 12345").isEmpty)
    #expect(found("01.02.03.12345").count == 1)
  }

  @Test func sevenSeparatorsRejected() {
    #expect(found("0 1 0 2 0 3 1 2 3 4 5").isEmpty)
    #expect(found("01 02 03 12 34 5").count == 1)
  }

  /// P201: a blank beside a sign is part of it, a line break is not.
  @Test(arguments: [
    "01. 02. 03 - 12345", "01 . 02 . 03 12345", "01 . 02 . 03 - 12345",
    "01  .  02  .  03  -  12345",
    "01. 02. 03 -\n12345", "01 / 02 / 03 \u{2014} 12345", "01 . 02 . 03 123 45",
  ])
  func blanksBesideASignArePartOfIt(_ text: String) {
    #expect(found(text).count == 1)
    #expect(CandidateScanner.windows(in: text, length: 11).count == 1)
  }

  @Test(arguments: [
    "01.\n02.\n03.\n12.\n34.\n5", "01 . . . . . . . 0203 12345", "01    02    03 . 12345",
    "01. - 02. - 03. - 12. - 345", "01 .. 0203 12345",
    "0 1 . 02 . 03 - 12345", "01 . 02 . 03 - 1234 5", "0 2 2 0 2 7 - 12345",
  ])
  func otherSeparatorsStillCount(_ text: String) {
    #expect(found(text).isEmpty)
    #expect(CandidateScanner.windows(in: text, length: 11).isEmpty)
  }

  /// Seven separators end the run, or it would go on into the next figure and be too long.
  @Test func aFigureBehindASignHidesNoRun() {
    let text = "010203  12345  -  12"
    #expect(found(text, 10...12).map { String(text[$0.range]) } == ["010203  12345"])
  }

  @Test func confusablesNeedEightTrueDigits() {
    #expect(found("SOSIALHJELP").isEmpty)
    #expect(found("O1O2O3 12345").count == 1)
    #expect(found("OlOZO3 12345").isEmpty)
  }

  @Test func dOnlyInsideDigits() {
    #expect(found("D10203 12345").isEmpty)
    #expect(found("0102D3 12345").count == 1)
  }

  @Test func twelveDigitRunIsNotTwoCandidates() {
    #expect(found("010203123456").isEmpty)
    let wide = found("010203123456", 10...12)
    #expect(wide.count == 1)
    #expect(wide.first?.digits.count == 12)
  }

  @Test func candidateNeverCrossesMarker() {
    let text = "010203\n\(PageMarker.literal(page: 2))\n12345"
    #expect(found(text).isEmpty)
  }

  @Test func boundariesNotDigitLike() {
    #expect(found("X01020312345Y").count == 1)
    #expect(found("701020312345").isEmpty)
  }

  @Test func crlfLineBreak() {
    #expect(found("010203\r\n  12345").count == 1)
  }

  @Test func trailingWordNotAbsorbed() {
    let text = "010203 12345 og"
    let result = found(text)
    #expect(result.count == 1)
    if let c = result.first { #expect(text[c.range].last == "5") }
  }

  @Test func leadingWordNotAbsorbed() {
    let text = "som 01020312345"
    let result = found(text)
    #expect(result.count == 1)
    if let c = result.first { #expect(text[c.range].first == "0") }
  }

  @Test func confusableWordsAround() {
    #expect(found("so 010203 12345 so").count == 1)
  }

  @Test func allConfusableTokenNotDigitLike() {
    #expect(found("OOOOOO 12345").isEmpty)
  }
}

@Suite("CandidateScanner windows (ruling R18)")
struct CandidateWindowTests {
  private func windows(_ text: String) -> [String] {
    CandidateScanner.windows(in: text, length: 11).map { String(text[$0.range]) }
  }

  @Test func wholeRunIsAWindow() {
    #expect(windows("ref 010203 12345 til") == ["010203 12345"])
  }

  @Test func windowsOfWholeGroupsInsideLongerStretch() {
    #expect(Set(windows("01.02.2026 010203 12345")) == ["010203 12345"])
    #expect(Set(windows("1 2 3 4 5 6 010203 12345")) == ["2 3 4 5 6 010203", "010203 12345"])
  }

  @Test func separatorLimitIsPerWindow() {
    #expect(windows("0 1 0 2 0 3 1 2 3 4 5").isEmpty)
    #expect(windows("01 02 03 12 34 5") == ["01 02 03 12 34 5"])
  }

  @Test func twoNonWhitespaceSeparatorsBlockOnlyWindowsCrossingThem() {
    #expect(windows("01..0203 12345").isEmpty)
    #expect(windows("99..010203 12345") == ["010203 12345"])
  }

  @Test func trueDigitThresholdIsPerWindow() {
    #expect(windows("OOO1O 010203 12345") == ["010203 12345"])
    #expect(windows("OlOZO3 12345").isEmpty)
  }

  @Test func pipesTrimmedAtWindowEdges() {
    #expect(windows("01020312345|") == ["01020312345"])
    #expect(windows("|010203 12345") == ["010203 12345"])
    #expect(windows("!01020312345|") == ["01020312345"])
  }

  @Test func neverCrossesPageMarker() {
    #expect(windows("010203\n\(PageMarker.literal(page: 2))\n12345").isEmpty)
  }

  @Test func wordsEndAStretch() {
    #expect(windows("010203 og 12345").isEmpty)
  }
}

extension CandidateWindowTests {
  @Test func confusablesTrimmedAtWindowEdges() {
    #expect(windows("01020312345l") == ["01020312345"])
    #expect(windows("I010203 12345") == ["010203 12345"])
    #expect(windows("lI01020312345") == ["01020312345"])
    #expect(windows("lO1020312345").contains("O1020312345"))
  }
}
