// docs/ai-pipeline.md section 8: first matching row wins.

public enum ExplainOutcome: Sendable, CustomStringConvertible {
  case explained(LetterExplanation)
  case schemaInvalid

  public var description: String {
    switch self {
    case .explained: "ExplainOutcome.explained"
    case .schemaInvalid: "ExplainOutcome.schemaInvalid"
    }
  }
}

public enum ResultVariant: Sendable, Equatable {
  case lowConfidenceA
  case lowConfidenceB
  case result
}

public enum ResultRouting {
  /// Takes an already-guarded explanation (quote and allowlist guards applied).
  public static func route(_ outcome: ExplainOutcome) -> ResultVariant {
    guard case .explained(let e) = outcome else { return .lowConfidenceA }  // row 1
    if e.confidence == .low || e.needsHumanHelp { return .lowConfidenceA }  // row 2
    switch e.letterType {  // row 3
    case .vedtak, .varsel, .krav, .innkalling:
      if e.deadline == nil { return .lowConfidenceB }
    case .informasjon, .annet:
      break
    }
    return .result  // rows 4 and 5
  }
}
