import Testing

@testable import Redaction

@Test func tokenValue() {
  #expect(RedactedText.token == "[ID number removed]")
}

@Test func internalInit() {
  #expect(RedactedText(engineOutput: "x").value == "x")
}

@Test func descriptionsAreCountOnly() {
  let secret = "Hodan SAK-2026-TEST-01 klagefrist"
  let text = RedactedText(engineOutput: secret)
  let expected = "RedactedText(characters: \(secret.count))"
  #expect("\(text)" == expected)
  #expect(String(describing: text) == expected)
  #expect(String(reflecting: text) == expected)
  #expect(text.description == expected)
  #expect(text.debugDescription == expected)
  var dumped = ""
  dump(text, to: &dumped)
  for rendered in ["\(text)", String(describing: text), String(reflecting: text), dumped] {
    #expect(!rendered.contains("Hodan"))
    #expect(!rendered.contains("SAK-2026"))
    #expect(!rendered.contains("klagefrist"))
  }
}
