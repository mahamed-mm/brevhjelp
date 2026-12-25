/// Reasons a check sets, on the proxy or on this device. The same set as `PROXY_REASONS` in the
/// proxy's verify.py, `noContact` included: pipeline 7.2 sets it when a contact fails.
private let setByCheck: Set<ConfidenceReason> = [
  .quoteNotFound, .noContact, .linkDropped, .digitsBlanked, .advicePatternDetected,
  .schemaInvalid,
]

extension [ConfidenceReason] {
  /// Adds `reason` once. Schema 4.1 allows 8 reasons, so in a full list the last reason that
  /// only the model sets makes room: those inform, the ones a check sets are safety signals.
  mutating func add(_ reason: ConfidenceReason) {
    guard !contains(reason) else { return }
    append(reason)
    while count > 8, let last = lastIndex(where: { !setByCheck.contains($0) }) {
      remove(at: last)
    }
  }
}
