import Foundation
import Testing

@testable import Schema

private struct TestPayload: ValidatedPayload {
  static let knownSchemaVersions: Set<String> = ["1.0"]
  let schemaVersion: String
  let note: String
  let ok: Bool

  enum CodingKeys: String, CodingKey {
    case schemaVersion = "schema_version"
    case note
    case ok
  }

  func isSemanticallyValid() -> Bool { ok }
}

private func json(version: String = "1.0", note: String = "hello", ok: Bool = true) -> Data {
  Data("{\"schema_version\":\"\(version)\",\"note\":\"\(note)\",\"ok\":\(ok)}".utf8)
}

@Test func validPayloadDecodes() throws {
  let value = try SchemaDecoding.decode(TestPayload.self, from: json())
  #expect(value.note == "hello")
}

@Test func bodyOverLimitIsTooLarge() {
  let big = Data(repeating: 0x20, count: SchemaDecoding.maxBodyBytes + 1)
  #expect(big.count == 65_537)
  #expect(throws: SchemaFailure.tooLarge) {
    try SchemaDecoding.decode(TestPayload.self, from: big)
  }
}

@Test func bodyExactlyAtLimitIsNotTooLarge() throws {
  let base = json(note: "")
  let pad = SchemaDecoding.maxBodyBytes - base.count
  let data = json(note: String(repeating: "a", count: pad))
  #expect(data.count == 65_536)
  let value = try SchemaDecoding.decode(TestPayload.self, from: data)
  #expect(value.note.count == pad)
}

@Test func garbageIsNotDecodable() {
  #expect(throws: SchemaFailure.notDecodable) {
    try SchemaDecoding.decode(TestPayload.self, from: Data("not json at all".utf8))
  }
  #expect(throws: SchemaFailure.notDecodable) {
    try SchemaDecoding.decode(TestPayload.self, from: Data())
  }
}

@Test func unknownVersionIsRejected() {
  #expect(throws: SchemaFailure.unknownVersion) {
    try SchemaDecoding.decode(TestPayload.self, from: json(version: "2.0"))
  }
}

@Test func semanticallyInvalidIsRejected() {
  #expect(throws: SchemaFailure.invalid) {
    try SchemaDecoding.decode(TestPayload.self, from: json(ok: false))
  }
}

@Test func failureCarriesNoText() {
  let secret = "SECRETLETTERTEXT"
  let cases: [Data] = [
    Data("{\"note\":\"\(secret)\"".utf8),
    json(version: "9.9", note: secret),
    json(note: secret, ok: false),
    Data(repeating: 0x41, count: SchemaDecoding.maxBodyBytes + 1),
  ]
  for data in cases {
    do {
      _ = try SchemaDecoding.decode(TestPayload.self, from: data)
      Issue.record("expected failure")
    } catch {
      #expect(!"\(error)".contains(secret))
      #expect(!"\(error)".contains("AAAA"))
      #expect(!String(reflecting: error).contains(secret))
    }
  }
}
