/// Letters and marks that OCR commonly reads in place of a digit (pipeline 2.2).
/// Shared by the page cut and the ID number scanner so the two cannot drift apart.
/// The context-dependent `D` is not here: it reads as 0 only between digit-like
/// characters, which only the scanner can judge.
public enum OCRConfusables {
  /// The digit a character is confused with, or nil. ASCII digits are not included.
  public static func digitValue(_ c: Character) -> Int? {
    switch c {
    case "O", "o", "Q": return 0
    case "I", "l", "|", "!", "í", "ì": return 1
    case "S", "s": return 5
    case "B": return 8
    case "Z", "z": return 2
    case "G": return 6
    default: return nil
    }
  }

  /// What a printed line, such as the edge of a box, is read as (P84). The accented letters are
  /// misread digits, never lines.
  public static func isLine(_ c: Character) -> Bool {
    c == "|" || c == "I" || c == "l" || c == "!"
  }
}
