/// Test-only generator of checksum-valid ID numbers (mode V). Copy of the RedactionTests
/// helper, adapted for public-API-only use: the mod-11 check digits are computed here
/// because `NorwegianIDChecksum` is internal to Redaction. Output lives in memory only:
/// never print it, log it or put it in an assertion message. Callers draw from
/// `SystemRandomNumberGenerator` so no run is replayable from the repository (ruling R14).
enum GeneratedIDNumbers {
  /// 11 digits as a string: DDMMYY + 3 individual digits + 2 check digits (fødselsnummer).
  static func fodselsnummer(using rng: inout some RandomNumberGenerator) -> String {
    while true {
      let day = Int.random(in: 1...28, using: &rng)
      let month = Int.random(in: 1...12, using: &rng)
      let year = Int.random(in: 0...99, using: &rng)
      let individual = Int.random(in: 0...999, using: &rng)
      let first9 = [
        day / 10, day % 10, month / 10, month % 10, year / 10, year % 10,
        individual / 100, (individual / 10) % 10, individual % 10,
      ]
      guard let k1 = checkDigit(first9, weights: [3, 7, 6, 1, 8, 9, 4, 5, 2]),
        let k2 = checkDigit(first9 + [k1], weights: [5, 4, 3, 2, 7, 6, 5, 4, 3, 2])
      else { continue }
      return (first9 + [k1, k2]).map(String.init).joined()
    }
  }

  private static func checkDigit(_ digits: [Int], weights: [Int]) -> Int? {
    let k = 11 - zip(digits, weights).reduce(0) { $0 + $1.0 * $1.1 } % 11
    switch k {
    case 11: return 0
    case 10: return nil
    default: return k
    }
  }
}
