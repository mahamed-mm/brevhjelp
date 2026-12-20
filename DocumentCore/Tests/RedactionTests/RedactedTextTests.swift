import Testing

@testable import Redaction

@Test func tokenValue() {
  #expect(RedactedText.token == "[ID number removed]")
}

@Test func internalInit() {
  #expect(RedactedText(engineOutput: "x").value == "x")
}
