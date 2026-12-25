import TestMaterial
import Testing

@testable import Redaction

@Suite("NorwegianIDChecksum")
struct ChecksumTests {
  private func digits(_ s: String) -> [Int] { s.compactMap { $0.wholeNumberValue } }

  @Test func workedExampleIsInvalid() {
    #expect(!NorwegianIDChecksum.isValid(digits("01020312345")))
    #expect(NorwegianIDChecksum.checkDigits([0, 1, 0, 2, 0, 3, 1, 2, 3]) == nil)
  }

  @Test func committedPrefixesNeverValid() {
    var anyValid = false
    for prefix in ["010203123", "450607101", "311299124"] {
      for suffix in 0...99 {
        let s = prefix + (suffix < 10 ? "0\(suffix)" : "\(suffix)")
        if NorwegianIDChecksum.isValid(digits(s)) { anyValid = true }
      }
    }
    #expect(!anyValid)
  }

  @Test func wrongLengthIsInvalid() {
    #expect(!NorwegianIDChecksum.isValid([]))
    #expect(!NorwegianIDChecksum.isValid([Int](repeating: 0, count: 10)))
    #expect(!NorwegianIDChecksum.isValid([Int](repeating: 0, count: 12)))
  }

  @Test func generatedNumbersValidate() {
    var rng = SystemRandomNumberGenerator()
    var failures = 0
    for kind in [GeneratedIDNumbers.Kind.fodselsnummer, .dNumber, .hNumber] {
      for _ in 0..<1000 {
        let n = GeneratedIDNumbers.make(kind, using: &rng)
        if n.count != 11 || !NorwegianIDChecksum.isValid(n) { failures += 1 }
      }
    }
    #expect(failures == 0)
  }

  @Test func alteredCheckDigitIsInvalid() {
    var rng = SystemRandomNumberGenerator()
    var accepted = 0
    for _ in 0..<500 {
      var n = GeneratedIDNumbers.make(.fodselsnummer, using: &rng)
      n[10] = (n[10] + 1) % 10
      if NorwegianIDChecksum.isValid(n) { accepted += 1 }
    }
    #expect(accepted == 0)
  }

  @Test func k1ElevenMapsToZero() {
    let w1 = [3, 7, 6, 1, 8, 9, 4, 5, 2]
    var found = 0
    var wrong = 0
    var rng = SystemRandomNumberGenerator()
    var attempts = 0
    while found < 5 && attempts < 100_000 {
      attempts += 1
      let prefix = (0..<9).map { _ in Int.random(in: 0...9, using: &rng) }
      let sum = zip(prefix, w1).reduce(0) { $0 + $1.0 * $1.1 }
      guard sum % 11 == 0, let (k1, _) = NorwegianIDChecksum.checkDigits(prefix) else { continue }
      found += 1
      if k1 != 0 { wrong += 1 }
    }
    #expect(found == 5)
    #expect(wrong == 0)
  }

  /// The two rows of weights of pipeline 2.3, written out here and not read from the code.
  @Test func bothCheckDigitsAreCheckedWithTheirOwnWeights() {
    let first = [3, 7, 6, 1, 8, 9, 4, 5, 2]
    let second = [5, 4, 3, 2, 7, 6, 5, 4, 3, 2]
    func checkDigit(_ digits: [Int], _ weights: [Int]) -> Int {
      (11 - zip(digits, weights).reduce(0) { $0 + $1.0 * $1.1 } % 11) % 11
    }
    var rng = SystemRandomNumberGenerator()
    var wrong = 0
    var valid = 0
    for _ in 0..<2_000 {
      let nine = (0..<9).map { _ in Int.random(in: 0...9, using: &rng) }
      let ten = nine + [checkDigit(nine, first)]
      for last in 0...9 {
        // A check digit of 10 does not exist.
        let isValid = ten[9] < 10 && checkDigit(ten, second) == last
        if NorwegianIDChecksum.isValid(ten + [last]) != isValid { wrong += 1 }
        if isValid { valid += 1 }
      }
    }
    #expect(wrong == 0)
    #expect(valid > 1_000)
  }

  @Test func noRangeCheck() {
    var rng = SystemRandomNumberGenerator()
    var dOK = true
    var hOK = true
    for _ in 0..<200 {
      let d = GeneratedIDNumbers.make(.dNumber, using: &rng)
      let h = GeneratedIDNumbers.make(.hNumber, using: &rng)
      let day = d[0] * 10 + d[1]
      let month = h[2] * 10 + h[3]
      if !(41...68).contains(day) || !NorwegianIDChecksum.isValid(d) { dOK = false }
      if !(41...52).contains(month) || !NorwegianIDChecksum.isValid(h) { hOK = false }
    }
    #expect(dOK)
    #expect(hOK)
  }
}
