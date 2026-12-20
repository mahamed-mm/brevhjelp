@testable import Redaction

/// Test-only generator of checksum-valid ID numbers. Output lives in memory only:
/// never print it, log it or put it in an assertion message.
enum GeneratedIDNumbers {
  enum Kind {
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
}

/// Deterministic generator so test runs are reproducible.
struct SplitMix64: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}
