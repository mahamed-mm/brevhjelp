@testable import Redaction

/// Test-only generator of checksum-valid ID numbers. Output lives in memory only:
/// never print it, log it or put it in an assertion message. Callers draw from
/// `SystemRandomNumberGenerator` so no run is replayable from the repository (ruling R14).
enum GeneratedIDNumbers {
  enum Kind: CaseIterable {
    case fodselsnummer
    case dNumber
    case hNumber
  }

  /// Returns 11 digits: DDMMYY + 3 individual digits + 2 check digits.
  static func make(_ kind: Kind, using rng: inout some RandomNumberGenerator) -> [Int] {
    while true {
      var day = Int.random(in: 1...28, using: &rng)
      var month = Int.random(in: 1...12, using: &rng)
      let year = Int.random(in: 0...99, using: &rng)
      let individual = Int.random(in: 0...999, using: &rng)
      switch kind {
      case .fodselsnummer: break
      case .dNumber: day += 40
      case .hNumber: month += 40
      }
      let first9 = [
        day / 10, day % 10, month / 10, month % 10, year / 10, year % 10,
        individual / 100, (individual / 10) % 10, individual % 10,
      ]
      if let (k1, k2) = NorwegianIDChecksum.checkDigits(first9) {
        return first9 + [k1, k2]
      }
    }
  }

  /// A number whose digit at each key of `required` equals its value, or nil when none was
  /// found. Used to keep a template's confusable letters (e.g. `O` = 0) valid in mode V.
  static func make(
    _ kind: Kind, matching required: [Int: Int], using rng: inout some RandomNumberGenerator
  ) -> [Int]? {
    for _ in 0..<200_000 {
      let number = make(kind, using: &rng)
      if required.allSatisfy({ number[$0.key] == $0.value }) { return number }
    }
    return nil
  }
}
