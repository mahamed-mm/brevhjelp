import OSLog

/// The only logging path in DocumentCore. Messages are `StaticString` and values are `Int`,
/// so a dynamic string (and with it letter content) cannot be logged.
public struct Log: Sendable {
  private let logger: Logger

  public init(category: StaticString) {
    logger = Logger(subsystem: "DocumentCore", category: "\(category)")
  }

  /// Persisted at `.notice` so it can be read back from `OSLogStore`.
  public func event(_ message: StaticString, _ values: Int...) {
    let joined = Self.join(values)
    logger.notice("\(message, privacy: .public)\(joined, privacy: .public)")
  }

  public func failure(_ message: StaticString, _ values: Int...) {
    let joined = Self.join(values)
    logger.error("\(message, privacy: .public)\(joined, privacy: .public)")
  }

  /// Digits and spaces only; leading space when there are values.
  private static func join(_ values: [Int]) -> String {
    values.map { " \($0)" }.joined()
  }
}
