import ExplainClient
import Foundation
import OSLog
import Testing

/// Architecture 9.7: no letter content reaches the process's unified log.
extension Pipeline {
  @Suite struct NoContentInLogsTests {
    static let canary = "CANARY-7Q4Z-NOT-LETTER"

    @Test func noContentInLogs() async throws {
      let start = Date().addingTimeInterval(-1)
      var rng = SystemRandomNumberGenerator()
      let number = GeneratedIDNumbers.fodselsnummer(using: &rng)
      let pages = try L01.pages(idNumber: GeneratedIDNumbers.fodselsnummer(using: &rng))
      let lines = ["Referanse: \(Self.canary)", "Fødselsnummer: \(number)"]

      // Success, then a service error: the failure path is where logging happens.
      let ok = try await LocalStub(mode: .respond(status: 200, body: L01.response()))
      defer { ok.stop() }
      let explained = try await Chain.run(pages, endpoint: ok.endpoint, extraLines: lines)
      let failing = try await LocalStub(mode: .respond(status: 500, body: Data("{}".utf8)))
      defer { failing.stop() }
      let failed = try await Chain.run(pages, endpoint: failing.endpoint, extraLines: lines)

      // The canary really travelled the whole chain, and the number was removed from it.
      for run in [explained, failed] {
        let body = String(decoding: run.request.body, as: UTF8.self)
        let carriesCanary = body.contains(Self.canary)
        let leaksNumber = body.contains(number)
        #expect(carriesCanary)
        #expect(!leaksNumber)
      }
      #expect((try? explained.result.get()) != nil)
      guard case .failure(.service) = failed.result else {
        Issue.record("HTTP 500 must end as a service failure")
        return
      }

      let messages = try OSLogStore(scope: .currentProcessIdentifier)
        .getEntries(at: OSLogStore(scope: .currentProcessIdentifier).position(date: start))
        .map(\.composedMessage)
      // Positive control: the store is readable and holds this run's facade entry.
      #expect(messages.contains { $0.contains("explain http status 500") })

      let spaced = number.prefix(6) + " " + number.dropFirst(6)
      // Counts only, so a failure prints neither the canary's context nor the number.
      let canaryEntries = messages.filter { $0.contains(Self.canary) }.count
      let numberEntries = messages.filter { $0.contains(number) || $0.contains(spaced) }.count
      #expect(canaryEntries == 0)
      #expect(numberEntries == 0)
    }
  }
}
