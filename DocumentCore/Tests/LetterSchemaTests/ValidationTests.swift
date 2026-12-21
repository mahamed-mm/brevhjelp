import Foundation
import Schema
import Testing

@testable import LetterSchema

private func l01Text() throws -> String {
  String(decoding: try Fixtures.letterJSON("L01"), as: UTF8.self)
}

private func decodeValidated(_ text: String) throws(SchemaFailure) -> LetterExplanation {
  try SchemaDecoding.decode(LetterExplanation.self, from: Data(text.utf8))
}

@Test func unknownEnumFailsClosed() throws {
  let text = try l01Text().replacingOccurrences(
    of: "\"letter_type\": \"vedtak\"", with: "\"letter_type\": \"brev\"")
  #expect(text.contains("brev"))
  #expect(throws: SchemaFailure.notDecodable) { try decodeValidated(text) }
}

@Test func oldVersionUnknown() throws {
  let text = try l01Text().replacingOccurrences(
    of: "\"schema_version\": \"1.0\"", with: "\"schema_version\": \"0.9\"")
  #expect(text.contains("\"0.9\""))
  #expect(throws: SchemaFailure.unknownVersion) { try decodeValidated(text) }
}

@Test func deadlineWithoutQuoteInvalid() throws {
  let base = try l01Text()
  #expect(base.contains("\"deadline\": null,"))
  let noQuote = base.replacingOccurrences(
    of: "\"deadline\": null,", with: "\"deadline\": \"2027-01-15\","
  )
  .replacingOccurrences(
    of: "\"deadline_source_quote\": \"Klagefristen er 6 uker fra du mottok vedtaket.\"",
    with: "\"deadline_source_quote\": null")
  #expect(noQuote.contains("\"deadline_source_quote\": null"))
  #expect(throws: SchemaFailure.invalid) { try decodeValidated(noQuote) }

  let noBasis = base.replacingOccurrences(
    of: "\"deadline\": null,", with: "\"deadline\": \"2027-01-15\","
  )
  .replacingOccurrences(
    of: "\"deadline_basis\": \"relative_unanchored\"", with: "\"deadline_basis\": null")
  #expect(noBasis.contains("\"deadline_basis\": null"))
  #expect(throws: SchemaFailure.invalid) { try decodeValidated(noBasis) }
}

@Test func urlInSummaryInvalid() throws {
  for needle in ["http://", "https://", "www."] {
    let text = try l01Text().replacingOccurrences(
      of: "Dette brevet er fra NAV.", with: "Se \(needle)eksempel.test her.")
    #expect(text.contains(needle))
    #expect(throws: SchemaFailure.invalid, "\(needle)") { try decodeValidated(text) }
  }
}

@Test func urlInWhatToDoInvalid() throws {
  let value = try decodeValidated(try l01Text())
  let first = try #require(value.whatToDo.first)
  let text = try l01Text().replacingOccurrences(
    of: first.textEn, with: "Visit https://eksempel.test now.")
  #expect(text.contains("https://eksempel.test"))
  #expect(throws: SchemaFailure.invalid) { try decodeValidated(text) }
}

@Test func allTwentyFixturesDecodeValid() throws {
  var count = 0
  for id in Fixtures.ids {
    let value = try SchemaDecoding.decode(
      LetterExplanation.self, from: try Fixtures.letterJSON(id))
    #expect(value.schemaVersion == "1.0", "\(id)")
    count += 1
  }
  #expect(count == 20)
}

@Test func failureCarriesNoFixtureText() throws {
  let base = try l01Text()
  let summary = try decodeValidated(base).summaryNbEasy
  let broken = base.replacingOccurrences(
    of: "\"letter_type\": \"vedtak\"", with: "\"letter_type\": \"brev\"")
  let oldVersion = base.replacingOccurrences(
    of: "\"schema_version\": \"1.0\"", with: "\"schema_version\": \"0.9\"")
  let withURL = base.replacingOccurrences(
    of: "Dette brevet er fra NAV.", with: "Se https://eksempel.test her.")
  for text in [broken, oldVersion, withURL, "{" + base] {
    do {
      _ = try decodeValidated(text)
      Issue.record("expected failure")
    } catch {
      let shown = "\(error)" + String(reflecting: error)
      #expect(!shown.contains(summary))
      #expect(!shown.contains("NAV"))
      #expect(!shown.contains("dagpenger"))
    }
  }
}
