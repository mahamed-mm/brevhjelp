/// Makes ID numbers whose check digits are right (mode V), for tests only. They live in memory
/// only: never print one, log it or put it in an assertion message. Callers draw from
/// `SystemRandomNumberGenerator`, so no run can be repeated from the repository (ruling R14).
///
/// The check digits are computed here and not by `NorwegianIDChecksum`, which these numbers test.
public enum GeneratedIDNumbers {
  public enum Kind: CaseIterable, Sendable {
    case fodselsnummer
    case dNumber
    case hNumber
  }

  /// 11 digits: DDMMYY, 3 individual digits and 2 check digits.
  public static func make(_ kind: Kind, using rng: inout some RandomNumberGenerator) -> [Int] {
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
      guard let k1 = checkDigit(first9, weights: [3, 7, 6, 1, 8, 9, 4, 5, 2]),
        let k2 = checkDigit(first9 + [k1], weights: [5, 4, 3, 2, 7, 6, 5, 4, 3, 2])
      else { continue }
      return first9 + [k1, k2]
    }
  }

  /// A number whose digit at each key of `required` equals its value, or nil when none was
  /// found. Used to keep a template's confusable letters (e.g. `O` = 0) valid in mode V.
  public static func make(
    _ kind: Kind, matching required: [Int: Int], using rng: inout some RandomNumberGenerator
  ) -> [Int]? {
    for _ in 0..<200_000 {
      let number = make(kind, using: &rng)
      if required.allSatisfy({ number[$0.key] == $0.value }) { return number }
    }
    return nil
  }

  /// A fødselsnummer as text.
  public static func fodselsnummer(using rng: inout some RandomNumberGenerator) -> String {
    make(.fodselsnummer, using: &rng).map(String.init).joined()
  }

  private static func checkDigit(_ digits: [Int], weights: [Int]) -> Int? {
    let k = 11 - zip(digits, weights).reduce(0) { $0 + $1.0 * $1.1 } % 11
    return k == 11 ? 0 : k == 10 ? nil : k
  }
}
