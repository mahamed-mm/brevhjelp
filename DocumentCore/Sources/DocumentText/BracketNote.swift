/// A short note in brackets beside a heading or a label on a form, such as "(5 siffer)" or
/// "(siste 5 siffer)" (docs/ai-pipeline.md 2.2, ruling P113). Its digits say how many digits
/// belong in the box, so a rule that looks for the parts of a number passes over it.
public enum BracketNote {
  /// Characters between the brackets.
  private static let maxLength = 20

  /// Offsets of every note in `text`, brackets included. None holds a bracket or a line break.
  public static func ranges(in text: [Character]) -> [Range<Int>] {
    var ranges: [Range<Int>] = []
    var start: Int?
    for (i, c) in text.enumerated() {
      if c == "(" {
        start = i
      } else if c == ")" {
        if let start, i - start - 1 <= maxLength { ranges.append(start..<i + 1) }
        start = nil
      } else if c.isNewline {
        start = nil
      }
    }
    return ranges
  }

  /// True when `text` has a digit `0`-`9` that stands in no note.
  public static func hasDigitOutside(in text: [Character]) -> Bool {
    let inNotes = Set(ranges(in: text).joined())
    return text.indices.contains {
      text[$0].isASCII && text[$0].isNumber && !inNotes.contains($0)
    }
  }
}
