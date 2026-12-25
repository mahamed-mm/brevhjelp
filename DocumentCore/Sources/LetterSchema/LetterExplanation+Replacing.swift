/// What happens to one field of a copied explanation. Not a double optional: there a literal
/// `nil` would mean "keep", and a deadline that failed its check could stay in place.
enum FieldChange<Value> {
  case keep
  case set(Value)

  fileprivate func applied(to current: Value) -> Value {
    switch self {
    case .keep: current
    case .set(let value): value
    }
  }
}

extension LetterExplanation {
  /// A copy with the given fields set. Only the fields a guard may change are offered; all
  /// others are carried over.
  func replacing(
    senderSourceQuote: FieldChange<String?> = .keep,
    letterTypeSourceQuote: FieldChange<String?> = .keep,
    letterDate: FieldChange<String?> = .keep,
    letterDateSourceQuote: FieldChange<String?> = .keep,
    deadline: FieldChange<String?> = .keep,
    deadlineSourceQuote: FieldChange<String?> = .keep,
    deadlineBasis: FieldChange<DeadlineBasis?> = .keep,
    whatToDo: FieldChange<[WhatToDo]> = .keep,
    contact: FieldChange<Contact> = .keep,
    officialLink: FieldChange<OfficialLink> = .keep,
    confidence: FieldChange<Confidence> = .keep,
    confidenceReasons: FieldChange<[ConfidenceReason]> = .keep,
    uncertainFields: FieldChange<[UncertainField]> = .keep,
    needsHumanHelp: FieldChange<Bool> = .keep
  ) -> LetterExplanation {
    LetterExplanation(
      schemaVersion: schemaVersion,
      sender: sender,
      senderKey: senderKey,
      senderSourceQuote: senderSourceQuote.applied(to: self.senderSourceQuote),
      letterType: letterType,
      letterTypeSourceQuote: letterTypeSourceQuote.applied(to: self.letterTypeSourceQuote),
      letterDate: letterDate.applied(to: self.letterDate),
      letterDateSourceQuote: letterDateSourceQuote.applied(to: self.letterDateSourceQuote),
      summarySo: summarySo,
      summaryNbEasy: summaryNbEasy,
      summaryEn: summaryEn,
      deadline: deadline.applied(to: self.deadline),
      deadlineSourceQuote: deadlineSourceQuote.applied(to: self.deadlineSourceQuote),
      deadlineBasis: deadlineBasis.applied(to: self.deadlineBasis),
      whatToDo: whatToDo.applied(to: self.whatToDo),
      contact: contact.applied(to: self.contact),
      officialLink: officialLink.applied(to: self.officialLink),
      confidence: confidence.applied(to: self.confidence),
      confidenceReasons: confidenceReasons.applied(to: self.confidenceReasons),
      uncertainFields: uncertainFields.applied(to: self.uncertainFields),
      needsHumanHelp: needsHumanHelp.applied(to: self.needsHumanHelp),
      originalLanguageDetected: originalLanguageDetected)
  }

  /// A copy that shows none of the AI's own texts, because one of them says something that the
  /// letter does not prove.
  func withUnprovenText() -> LetterExplanation {
    var reasons = confidenceReasons
    reasons.add(.quoteNotFound)
    // Schema 4.1: low confidence implies that help is needed.
    return replacing(
      confidence: .set(.low), confidenceReasons: .set(reasons), needsHumanHelp: .set(true))
  }
}
