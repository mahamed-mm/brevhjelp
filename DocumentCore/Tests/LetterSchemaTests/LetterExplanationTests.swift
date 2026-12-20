import Foundation
import Schema
import Testing

@testable import LetterSchema

private func l01Text() throws -> String {
  String(decoding: try Fixtures.letterJSON("L01"), as: UTF8.self)
}

private func decode(_ text: String) throws -> LetterExplanation {
  try StrictDecoder.make().decode(LetterExplanation.self, from: Data(text.utf8))
}

@Test func decodesAllTwentyFixtures() throws {
  var decoded = 0
  for id in Fixtures.ids {
    let value = try StrictDecoder.make().decode(
      LetterExplanation.self, from: try Fixtures.letterJSON(id))
    #expect(value.schemaVersion == "1.0", "\(id)")
    decoded += 1
  }
  #expect(decoded == 20)
}

@Test func l01Values() throws {
  let value = try decode(try l01Text())
  #expect(value.senderKey == .nav)
  #expect(value.letterType == .vedtak)
  #expect(value.deadline == nil)
  #expect(value.deadlineBasis == .relativeUnanchored)
  #expect(value.whatToDo.count == 2)
  #expect(value.officialLink.domain == .navNo)
  #expect(value.confidence == .medium)
}

@Test func unknownEnumFails() throws {
  let text = try l01Text().replacingOccurrences(
    of: "\"letter_type\": \"vedtak\"", with: "\"letter_type\": \"brev\"")
  #expect(text.contains("brev"))
  #expect(throws: DecodingError.self) { try decode(text) }
}

@Test func missingRequiredFails() throws {
  let text = try l01Text().replacingOccurrences(
    of: "\"needs_human_help\": false,", with: "")
  #expect(!text.contains("needs_human_help"))
  #expect(throws: DecodingError.self) { try decode(text) }
}

@Test func missingNullableKeyFails() throws {
  // Required-but-nullable keys must be present (as null), never silently defaulted.
  let text = try l01Text().replacingOccurrences(
    of: "\"deadline\": null,", with: "")
  #expect(!text.contains("\"deadline\":"))
  #expect(throws: DecodingError.self) { try decode(text) }
}

@Test func decodesEmptyWhatToDo() throws {
  let json = try JSONSerialization.jsonObject(with: try Fixtures.letterJSON("L01"))
  var object = try #require(json as? [String: Any])
  object["what_to_do"] = [Any]()
  let data = try JSONSerialization.data(withJSONObject: object)
  let value = try StrictDecoder.make().decode(LetterExplanation.self, from: data)
  #expect(value.whatToDo.isEmpty)
}

@Test func roundTripsAllTwentyFixtures() throws {
  for id in Fixtures.ids {
    let decoded = try StrictDecoder.make().decode(
      LetterExplanation.self, from: try Fixtures.letterJSON(id))
    let encoded = try JSONEncoder().encode(decoded)
    let again = try StrictDecoder.make().decode(LetterExplanation.self, from: encoded)
    #expect(again == decoded, "\(id)")
  }
}

@Test func encodesNullsExplicitly() throws {
  let decoded = try decode(try l01Text())
  let data = try JSONEncoder().encode(decoded)
  let dict = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
  #expect(dict["deadline"] is NSNull)
}
