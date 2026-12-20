/// Mod-11 checksum for Norwegian national ID numbers (fødselsnummer, D-number, H-number).
/// Deliberately does no date or range validation: D- and H-numbers shift day/month.
enum NorwegianIDChecksum {
  private static let w1 = [3, 7, 6, 1, 8, 9, 4, 5, 2]
  private static let w2 = [5, 4, 3, 2, 7, 6, 5, 4, 3, 2]

  /// True when `digits` is 11 digits (each 0...9) whose d10 and d11 equal the computed check digits.
  static func isValid(_ digits: [Int]) -> Bool {
    guard digits.count == 11, digits.allSatisfy({ (0...9).contains($0) }),
      let (k1, k2) = checkDigits(Array(digits[0..<9]))
    else { return false }
    return digits[9] == k1 && digits[10] == k2
  }

  /// Check digits for the first nine digits. Nil when either computes to 10 (no valid number).
  static func checkDigits(_ first9: [Int]) -> (Int, Int)? {
    guard first9.count == 9, first9.allSatisfy({ (0...9).contains($0) }) else { return nil }
    guard let k1 = checkDigit(first9, weights: w1) else { return nil }
    guard let k2 = checkDigit(first9 + [k1], weights: w2) else { return nil }
    return (k1, k2)
  }

  private static func checkDigit(_ digits: [Int], weights: [Int]) -> Int? {
    let sum = zip(digits, weights).reduce(0) { $0 + $1.0 * $1.1 }
    let k = 11 - sum % 11
    switch k {
    case 11: return 0
    case 10: return nil
    default: return k
    }
  }
}
