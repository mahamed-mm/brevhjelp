/// The "too little text" check (pipeline 3.2).
public enum Readability {
  private static let vowels: Set<Character> = ["a", "e", "i", "o", "u", "y", "æ", "ø", "å"]

  public static func isTooLittleText(_ text: String) -> Bool {
    let alphanumeric = text.reduce(0) { $0 + ($1.isLetter || $1.isNumber ? 1 : 0) }
    if alphanumeric < 80 { return true }

    let tokens = text.split(whereSeparator: \.isWhitespace)
    let wordLike = tokens.filter { $0.filter(\.isLetter).count >= 2 }.count
    if wordLike < 12 { return true }

    let vowelless = tokens.filter { token in
      !token.contains { $0.isNumber || vowels.contains(Character($0.lowercased())) }
    }.count
    return Double(vowelless) / Double(tokens.count) > 0.35
  }
}
