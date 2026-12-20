import OSLog
import Testing

@testable import DiagnosticLog

@Suite struct LogTests {
  private func entries(category: String, since: Date) throws -> [String] {
    let store = try OSLogStore(scope: .currentProcessIdentifier)
    let position = store.position(date: since)
    return try store.getEntries(at: position)
      .compactMap { $0 as? OSLogEntryLog }
      .filter { $0.subsystem == "DocumentCore" && $0.category == category }
      .map(\.composedMessage)
  }

  @Test func eventReachesOSLogStore() throws {
    let start = Date().addingTimeInterval(-1)
    Log(category: "test-event").event("decode failed", 3)
    let found = try entries(category: "test-event", since: start)
    #expect(found.count == 1)
    #expect(found.first?.contains("decode failed") == true)
    #expect(found.first?.contains("3") == true)
  }

  @Test func failureReachesOSLogStoreAtErrorLevel() throws {
    let start = Date().addingTimeInterval(-1)
    Log(category: "test-failure").failure("store write failed", 7, 42)
    let store = try OSLogStore(scope: .currentProcessIdentifier)
    let matches = try store.getEntries(at: store.position(date: start))
      .compactMap { $0 as? OSLogEntryLog }
      .filter { $0.category == "test-failure" }
    #expect(matches.count == 1)
    #expect(matches.first?.level == .error)
    #expect(matches.first?.composedMessage.contains("store write failed 7 42") == true)
  }
}
