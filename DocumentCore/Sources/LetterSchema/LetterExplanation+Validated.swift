import Schema

extension LetterExplanation: ValidatedPayload {
  public static let knownSchemaVersions: Set<String> = ["1.0"]

  public func isSemanticallyValid() -> Bool {
    if deadline != nil {
      guard deadlineSourceQuote != nil, deadlineBasis != nil else { return false }
    }
    return !ownTexts.contains { Self.containsURL($0) || !Self.containsWord($0) }
  }

  /// Everything the AI wrote itself: the summaries and items, in every language.
  var ownTexts: [String] {
    [summarySo, summaryNbEasy, summaryEn]
      + whatToDo.flatMap { [$0.textSo, $0.textNbEasy, $0.textEn] }
  }

  private static func containsWord(_ text: String) -> Bool {
    text.unicodeScalars.contains {
      switch $0.properties.generalCategory {
      case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter:
        true
      default: false
      }
    }
  }

  private static func containsURL(_ text: String) -> Bool {
    let lower = text.lowercased()
    return ["http://", "https://", "www."].contains { lower.contains($0) }
  }
}
