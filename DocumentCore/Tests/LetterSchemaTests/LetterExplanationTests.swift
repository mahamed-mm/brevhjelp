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

// MARK: Counts-only descriptions (review M4, ruling R11)

private func allDescriptions(_ value: some Any) -> String {
  var dumped = ""
  dump(value, to: &dumped)
  return "\(value)|\(String(describing: value))|\(String(reflecting: value))|\(dumped)"
}

/// Every string value in the fixture's JSON of at least 4 characters: the quotes,
/// summaries, what-to-do texts, sender, phone, email and dates.
private func strings(in json: Data) throws -> [String] {
  var found: [String] = []
  func walk(_ node: Any) {
    if let s = node as? String, s.count >= 4 { found.append(s) }
    if let a = node as? [Any] { a.forEach(walk) }
    if let d = node as? [String: Any] { d.values.forEach(walk) }
  }
  walk(try JSONSerialization.jsonObject(with: json))
  return found
}

@Test func descriptionsHoldNoLetterContent() throws {
  /// A wrapper like `ExplainResponse.valid(_:)`, printed the default way.
  enum Wrapper { case valid(LetterExplanation) }
  var checked = 0
  for id in Fixtures.ids {
    let json = try Fixtures.letterJSON(id)
    let value = try StrictDecoder.make().decode(LetterExplanation.self, from: json)
    let shown =
      allDescriptions(value) + allDescriptions(Wrapper.valid(value))
      + allDescriptions(value.contact) + value.whatToDo.map(allDescriptions).joined()
    let leaked = try strings(in: json).filter { shown.contains($0) }.count
    #expect(leaked == 0, "\(id)")
    checked += 1
  }
  #expect(checked == 20)
}

@Test func descriptionsAreCounts() throws {
  let value = try decode(try l01Text())
  #expect(
    "\(value)"
      == "LetterExplanation(whatToDo: 2, deadline: false, confidenceReasons: "
      + "\(value.confidenceReasons.count))")
  #expect(String(reflecting: value) == "\(value)")
  #expect(Mirror(reflecting: value).children.isEmpty)

  let item = WhatToDo(
    textSo: "Akhri", textNbEasy: "Les brevet", textEn: "Read", sourceQuote: "Les vedtaket.",
    uncertain: true)
  #expect("\(item)" == "WhatToDo(quoteCharacters: 13, uncertain: true)")
  #expect(String(reflecting: item) == "\(item)")
  #expect(Mirror(reflecting: item).children.isEmpty)

  let contact = Contact(phone: "55 55 33 33", email: nil, sourceQuote: "Ring 55 55 33 33.")
  #expect("\(contact)" == "Contact(phone: true, email: false, sourceQuote: true)")
  #expect(String(reflecting: contact) == "\(contact)")
  #expect(Mirror(reflecting: contact).children.isEmpty)
}
