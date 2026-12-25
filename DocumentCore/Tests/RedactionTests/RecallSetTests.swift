import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// One row of the recall set, evals/README.md 6.2. Tests are named by `id` only.
struct RecallCase: Sendable, CustomTestStringConvertible {
  let id: String
  /// The string exactly as committed (⏎ = "\n", ⍽ = U+00A0, ⇥ = "\t").
  let text: String
  let labelled: Bool
  /// The expected output when the number(s) are caught.
  let redacted: String
  let numbers: Int
  /// Digit-like characters per number in the template (10 for R24, else 11).
  var digitLength: Int { id == "R24" ? 10 : 11 }

  var testDescription: String { id }
}

private let t = RedactedText.token

/// The 30 strings of evals/README.md 6.2, verbatim. Every digit string is an invalid test number.
let recallSet: [RecallCase] = [
  .init(
    id: "R01", text: "Fødselsnummer: 01020312345", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R02", text: "Fødselsnummer: 010203 12345", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R03", text: "Fødselsnr: 010203-12345", labelled: true,
    redacted: "Fødselsnr: \(t)", numbers: 1),
  .init(
    id: "R04", text: "Fødselsnr. 010203.12345", labelled: true,
    redacted: "Fødselsnr. \(t)", numbers: 1),
  .init(
    id: "R05", text: "F.nr. 010203 12345", labelled: true,
    redacted: "F.nr. \(t)", numbers: 1),
  .init(
    id: "R06", text: "f.nr 01020312345", labelled: true,
    redacted: "f.nr \(t)", numbers: 1),
  .init(
    id: "R07", text: "fnr 010203 12345", labelled: true,
    redacted: "fnr \(t)", numbers: 1),
  .init(
    id: "R08", text: "Fnr: 01 02 03 12345", labelled: true,
    redacted: "Fnr: \(t)", numbers: 1),
  .init(
    id: "R09", text: "Personnummer: 010203 12345", labelled: true,
    redacted: "Personnummer: \(t)", numbers: 1),
  .init(
    id: "R10", text: "D-nummer: 450607 10100", labelled: true,
    redacted: "D-nummer: \(t)", numbers: 1),
  .init(
    id: "R11", text: "Fødselsnummer/D-nummer: 450607 10100", labelled: true,
    redacted: "Fødselsnummer/D-nummer: \(t)", numbers: 1),
  .init(
    id: "R12", text: "FØDSELSNUMMER 31129912499", labelled: true,
    redacted: "FØDSELSNUMMER \(t)", numbers: 1),
  .init(
    id: "R13", text: "Fødselsnummer:\n010203 12345", labelled: true,
    redacted: "Fødselsnummer:\n\(t)", numbers: 1),
  .init(
    id: "R14", text: "Fødselsnummer: 010203\n12345", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R15", text: "Fodselsnummer: 010203 12345", labelled: true,
    redacted: "Fodselsnummer: \(t)", numbers: 1),
  .init(
    id: "R16", text: "F0dselsnummer: 010203 12345", labelled: true,
    redacted: "F0dselsnummer: \(t)", numbers: 1),
  .init(
    id: "R17", text: "Fødselsnummer: O1O2O3 12345", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R18", text: "Fødselsnummer: 0l0203 1234S", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R19", text: "Fødselsnummer: 010203 12345. Navn: Amina", labelled: true,
    redacted: "Fødselsnummer: \(t). Navn: Amina", numbers: 1),
  .init(
    id: "R20", text: "Fødselsnummer:010203 12345", labelled: true,
    redacted: "Fødselsnummer:\(t)", numbers: 1),
  .init(
    id: "R21", text: "Fødselsnummer: 010203\u{00A0}12345", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R22", text: "Fødselsnummer:\t010203 12345", labelled: true,
    redacted: "Fødselsnummer:\t\(t)", numbers: 1),
  .init(
    id: "R23", text: "Ditt fødselsnummer er 010203 12345", labelled: true,
    redacted: "Ditt fødselsnummer er \(t)", numbers: 1),
  .init(
    id: "R24", text: "Fødselsnummer: 0102031234", labelled: true,
    redacted: "Fødselsnummer: \(t)", numbers: 1),
  .init(
    id: "R25", text: "Fødselsnummer: 010203 12345 og 311299 12499", labelled: true,
    redacted: "Fødselsnummer: \(t) og \(t)", numbers: 2),
  .init(id: "R26", text: "01020312345", labelled: false, redacted: t, numbers: 1),
  .init(id: "R27", text: "010203 12345", labelled: false, redacted: t, numbers: 1),
  .init(id: "R28", text: "010203-12345", labelled: false, redacted: t, numbers: 1),
  .init(id: "R29", text: "01 02 03 12 34 5", labelled: false, redacted: t, numbers: 1),
  .init(
    id: "R30", text: "Kundenr 010203 12345", labelled: false,
    redacted: "Kundenr \(t)", numbers: 1),
]

/// Kinds used for each case in mode V: all three across the set. The D-number
/// rows use D-numbers; R17's `O` in the first day and month digit needs a
/// fødselsnummer (a D-number day starts 4–7, an H-number month 4–5).
func modeVKinds(_ c: RecallCase) -> [GeneratedIDNumbers.Kind] {
  switch c.id {
  case "R10", "R11": return [.dNumber]
  case "R17": return [.fodselsnummer]
  case "R25": return [.fodselsnummer, .dNumber]
  default:
    let all = GeneratedIDNumbers.Kind.allCases
    let n = Int(c.id.dropFirst())!
    return [all[n % all.count]]
  }
}

@Suite("Recall set (evals 6.2, founder target 30 of 30)")
struct RecallSetTests {
  /// Mode V trials per string; each draws fresh numbers.
  private static let trials = 25

  @Test func setIsComplete() {
    #expect(recallSet.map(\.id) == (1...30).map { $0 < 10 ? "R0\($0)" : "R\($0)" })
    #expect(recallSet.filter(\.labelled).count == 25)
    #expect(recallSet.filter { !$0.labelled }.map(\.id) == ["R26", "R27", "R28", "R29", "R30"])
    let all = recallSet.flatMap(modeVKinds)
    #expect(Set(all) == Set(GeneratedIDNumbers.Kind.allCases))
  }

  @Test(arguments: recallSet)
  func recallModeI(_ c: RecallCase) throws {
    let result = try Redact.text(c.text)
    let expected = c.labelled ? c.redacted : c.text
    let outputMatches = result.text.value == expected
    let countMatches = result.report.count == (c.labelled ? c.numbers : 0)
    #expect(outputMatches, "\(c.id)")
    #expect(countMatches, "\(c.id)")
    #expect(Redact.spansAreTokens(result), "\(c.id)")
  }

  @Test(arguments: recallSet)
  func recallModeV(_ c: RecallCase) throws {
    var rng = SystemRandomNumberGenerator()
    var generated: [[Int]] = []
    var substituted = 0
    var caught = 0
    var regionsMatch = true
    for _ in 0..<Self.trials {
      guard let s = ModeV.substitute(c.text, kinds: modeVKinds(c), using: &rng) else { continue }
      substituted += 1
      generated += s.numbers
      if s.regionLengths != Array(repeating: c.digitLength, count: c.numbers) {
        regionsMatch = false
      }
      let allValid = s.numbers.allSatisfy(NorwegianIDChecksum.isValid)
      let result = try Redact.text(s.text)
      if allValid, result.text.value == c.redacted, result.report.count == c.numbers,
        Redact.spansAreTokens(result), Redact.noValidRun(in: result.text.value)
      {
        caught += 1
      }
    }
    #expect(substituted == Self.trials, "\(c.id)")
    #expect(regionsMatch, "\(c.id)")
    #expect(caught == Self.trials, "\(c.id)")
    let committed = RepositoryDigits.containsAny(generated)
    #expect(!committed, "\(c.id)")
  }

  @Test func labelMatchesAfterNFC() throws {
    let document = try RecognizedDocument(pages: [
      Redact.page(1, ["Fo\u{0308}dselsnummer: 010203 12345"])
    ])
    let result = Redact.engine.redact(document)
    #expect(result.text.value == "F\u{00F6}dselsnummer: \(t)")
    #expect(result.report.count == 1)
  }

  @Test func numberAtPageEdgesCaught() throws {
    var rng = SystemRandomNumberGenerator()
    var caught = 0
    for _ in 0..<Self.trials {
      let first = GeneratedIDNumbers.make(.fodselsnummer, using: &rng)
      let second = GeneratedIDNumbers.make(.dNumber, using: &rng)
      let a = ModeV.digitString(first)
      let b = ModeV.digitString(second)
      let document = try RecognizedDocument(pages: [
        Redact.page(1, ["Vi viser til brevet.", "Referanse \(a.prefix(6)) \(a.suffix(5))"]),
        Redact.page(2, ["\(b) gjelder deg."]),
      ])
      let result = Redact.engine.redact(document)
      let expected =
        "Vi viser til brevet.\nReferanse \(t)\n\(PageMarker.literal(page: 2))\n\(t) gjelder deg."
      if result.text.value == expected, result.report.count == 2, Redact.spansAreTokens(result) {
        caught += 1
      }
    }
    #expect(caught == Self.trials)
  }

  // MARK: Ruling R16: an ID glued to neighbouring digit groups or to `|`/`!`.

  /// Redacts `expected` with fresh generated numbers filled in by `make`; true
  /// when every output equals `expected` with exactly one token. `accept`
  /// redraws numbers that would make a second, overlapping window valid, so the
  /// expected text stays exact.
  private func allCaught(
    expected: String, accept: ([Int]) -> Bool = { _ in true }, _ make: (String) -> String
  ) throws -> Bool {
    var rng = SystemRandomNumberGenerator()
    var ok = true
    var generated: [[Int]] = []
    for trial in 0..<Self.trials {
      let kind = GeneratedIDNumbers.Kind.allCases[trial % 3]
      var number = GeneratedIDNumbers.make(kind, using: &rng)
      while !accept(number) { number = GeneratedIDNumbers.make(kind, using: &rng) }
      generated.append(number)
      let digits = ModeV.digitString(number)
      let result = try Redact.text(make(digits))
      if result.text.value != expected || result.report.count != 1
        || !Redact.spansAreTokens(result)
      {
        ok = false
      }
    }
    return ok && !RepositoryDigits.containsAny(generated)
  }

  private func spaced(_ digits: String) -> String { "\(digits.prefix(6)) \(digits.suffix(5))" }

  @Test func dateGroupBeforeIDCaught() throws {
    let ok = try allCaught(expected: "Dato 01.02.2026 \(t) gjelder") {
      "Dato 01.02.2026 \(spaced($0)) gjelder"
    }
    #expect(ok)
  }

  @Test func yearGroupBeforeIDCaught() throws {
    let spacedOK = try allCaught(expected: "2024 \(t)") { "2024 \(spaced($0))" }
    let gluedOK = try allCaught(expected: "Fra 2024 \(t) til") { "Fra 2024 \($0) til" }
    #expect(spacedOK)
    #expect(gluedOK)
  }

  @Test func pipeGluedIDCaught() throws {
    let trailing = try allCaught(expected: "Ref \(t)| side") { "Ref \($0)| side" }
    let leading = try allCaught(expected: "|\(t) side") { "|\(spaced($0)) side" }
    let both = try allCaught(expected: "!\(t)|") { "!\($0)|" }
    #expect(trailing)
    #expect(leading)
    #expect(both)
  }

  // MARK: Ruling R18: windows, not maximal runs, carry the 2.2 limits.

  /// The old scanner capped a run at 6 separators: here the 7th (after the
  /// date part) cut the ID into "1 … 6 DDMMYY" and "NNNNN", so neither path saw it.
  @Test func idAfterSpacedDigitsCaught() throws {
    // "2 3 4 5 6 DDMMYY" is also an 11-digit window (5 separators, 11 true
    // digits); numbers that make it valid are redrawn so the expected text is exact.
    let ok = try allCaught(expected: "1 2 3 4 5 6 \(t)", accept: Self.leadingWindowInvalid) {
      "1 2 3 4 5 6 \(spaced($0))"
    }
    #expect(ok)
  }

  private static func leadingWindowInvalid(_ number: [Int]) -> Bool {
    !NorwegianIDChecksum.isValid([2, 3, 4, 5, 6] + number.prefix(6))
  }

  /// "OOO1O" is digit-like (its token holds the true digit 1), so the old
  /// maximal run "OOO1O DDMMYY NNNNN" had 16 digit-like characters with only
  /// 12 true digits, below the run-level threshold 16 − 3 = 13, and was dropped
  /// whole. Per window, "DDMMYY NNNNN" has 11 true digits and is caught; the
  /// other 11-window "OOO1O DDMMYY" has 7 true digits and is not a candidate.
  @Test func idInsideLongConfusableRunCaught() throws {
    let ok = try allCaught(expected: "Skjema OOO1O \(t)") { "Skjema OOO1O \(spaced($0))" }
    #expect(ok)
  }

  // MARK: Ruling R21: a confusable letter glued at a group edge (a table border read as l or I).

  @Test func trailingConfusableGluedCaught() throws {
    let l = try allCaught(expected: "Ref \(t)l side") { "Ref \($0)l side" }
    let spacedI = try allCaught(expected: "Ref \(t)I") { "Ref \(spaced($0))I" }
    #expect(l)
    #expect(spacedI)
  }

  @Test func leadingConfusableGluedCaught() throws {
    let i = try allCaught(expected: "Ref I\(t) side") { "Ref I\($0) side" }
    let spacedL = try allCaught(expected: "l\(t) side") { "l\(spaced($0)) side" }
    #expect(i)
    #expect(spacedL)
  }

  @Test func idSplitByPageMarkerNotJoined() throws {
    var rng = SystemRandomNumberGenerator()
    var joined = false
    for _ in 0..<Self.trials {
      let digits = ModeV.digitString(GeneratedIDNumbers.make(.fodselsnummer, using: &rng))
      let document = try RecognizedDocument(pages: [
        Redact.page(1, ["Ref \(digits.prefix(6))"]), Redact.page(2, ["\(digits.suffix(5)) slutt"]),
      ])
      if Redact.engine.redact(document).report.count != 0 { joined = true }
    }
    #expect(!joined)
  }

  @Test func accountNumberWithNeighbourGroupsUntouched() throws {
    for text in ["Kontonummer: 1234 56 78903", "Kontonummer: 1234 56 78903 2026"] {
      let result = try Redact.text(text)
      #expect(result.text.value == text)
      #expect(result.report.count == 0)
    }
  }

  // MARK: Repository check (evals 6.3, last paragraph)

  @Test func generatedNumbersNeverCommitted() {
    let index = RepositoryDigits.index
    // Non-vacuous: the tree was read and its committed invalid test numbers were indexed.
    #expect(index.textFiles > 100)
    #expect(index.windows.contains("01020312345"))
    #expect(index.windows.contains("45060710100"))
    var rng = SystemRandomNumberGenerator()
    var generated: [[Int]] = []
    for kind in GeneratedIDNumbers.Kind.allCases {
      for _ in 0..<2000 { generated.append(GeneratedIDNumbers.make(kind, using: &rng)) }
    }
    let committed = RepositoryDigits.containsAny(generated)
    #expect(!committed)
  }
}
