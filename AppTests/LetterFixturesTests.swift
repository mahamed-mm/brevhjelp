import Foundation
import Testing

struct LetterFixturesTests {
  @Test func all20LettersHaveTextAndJSON() throws {
    #expect(LetterFixtures.ids.count == 20)
    for id in LetterFixtures.ids {
      let letter = try LetterFixtures.load(id)
      #expect(!letter.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(id)")
      let object = try JSONSerialization.jsonObject(with: letter.json) as? [String: Any]
      #expect(object?["schema_version"] as? String == "1.0", "\(id)")
    }
  }

  @Test func textHasNoBlankLinesAroundIt() throws {
    for id in LetterFixtures.ids {
      let text = try LetterFixtures.load(id).text
      #expect(text == text.trimmingCharacters(in: .whitespacesAndNewlines), "\(id)")
    }
    let lines = try LetterFixtures.load("L01").text.split(separator: "\n")
    #expect(lines.first == "NAV Arbeid og ytelser")
    #expect(lines.last == "NAV Arbeid og ytelser")
  }
}
