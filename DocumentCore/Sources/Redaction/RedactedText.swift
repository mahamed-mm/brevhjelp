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

/// Counts only (architecture 3.3, C-9): interpolation, `String(describing:)`,
/// `String(reflecting:)` and `dump` never contain the letter text.
extension RedactedText: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String { "RedactedText(characters: \(value.count))" }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
