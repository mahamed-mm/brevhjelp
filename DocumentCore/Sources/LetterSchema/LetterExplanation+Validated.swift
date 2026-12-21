import Schema

extension LetterExplanation: ValidatedPayload {
  public static let knownSchemaVersions: Set<String> = ["1.0"]

  public func isSemanticallyValid() -> Bool {
    if deadline != nil {
      guard deadlineSourceQuote != nil, deadlineBasis != nil else { return false }
    }
    var texts = [summarySo, summaryNbEasy, summaryEn]
    for item in whatToDo { texts += [item.textSo, item.textNbEasy, item.textEn] }
    return !texts.contains(where: Self.containsURL)
  }

  private static func containsURL(_ text: String) -> Bool {
    let lower = text.lowercased()
    return ["http://", "https://", "www."].contains { lower.contains($0) }
  }
}
