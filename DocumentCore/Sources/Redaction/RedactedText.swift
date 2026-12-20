/// Text that has passed through the redaction engine. The only type the
/// network client accepts; only the engine can create one.
public struct RedactedText: Sendable, Equatable, Hashable {
  public let value: String

  public static let token = "[ID number removed]"

  /// Internal: only the redaction engine mints values.
  init(engineOutput: String) {
    self.value = engineOutput
  }
}
