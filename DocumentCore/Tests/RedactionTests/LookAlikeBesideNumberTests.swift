import DocumentText
import TestMaterial
import Testing

@testable import Redaction

/// A table border or a letter read as a digit can stand between an ID number and another
/// digit, as in `7|<number>`. The number must go all the same.
/// Privacy: generated numbers stay in memory. Booleans and counts only.
@Suite("ID number behind a look-alike letter and a digit (ruling P81)")
struct LookAlikeBesideNumberTests {
  private let token = RedactedText.token
  /// 1, 2 and 4 true digits on the far side of the look-alike.
  private let outside = ["7", "12", "2024"]
  private static let seen = SlowSearch.lookAlikes.map(\.seen)

  /// As printed: `ddmmyynnnnn` and `ddmmyy nnnnn`.
  private func forms(_ number: String) -> [String] {
    [number, "\(number.prefix(6)) \(number.suffix(5))"]
  }

  /// The text that `write` makes of `count` fresh numbers. Numbers that make another part of the
  /// text valid by chance are drawn again, so that what must remain is known exactly.
  private func text(
    numbers count: Int = 1, _ write: ([String]) -> String
  ) -> String {
    var rng = SystemRandomNumberGenerator()
    while true {
      let numbers = (0..<count).map { _ in
        ModeV.digitString(
          GeneratedIDNumbers.make(GeneratedIDNumbers.Kind.allCases.randomElement()!, using: &rng))
      }
      let text = write(numbers)
      if SlowSearch.validNumbers(in: text).count == count { return text }
    }
  }

  private func becomes(_ expected: String, _ text: String, count: Int = 1) throws -> Bool {
    let result = try Redact.text(text)
    return result.text.value == expected && result.report.count == count
      && Redact.spansAreTokens(result)
  }

  @Test(arguments: seen)
  func numberBesideALookAlikeAndDigitsIsRemoved(_ seen: Character) throws {
    var missed = 0
    for digits in outside {
      for form in 0...1 {
        for (before, after) in [
          ("\(digits)\(seen)", ""), ("", "\(seen)\(digits)"),
          ("\(digits)\(seen)", "\(seen)\(digits)"),
        ] {
          for _ in 0..<5 {
            let text = text { "Se \(before)\(forms($0[0])[form])\(after) i dag" }
            if try !becomes("Se \(before)\(token)\(after) i dag", text) { missed += 1 }
          }
        }
      }
    }
    #expect(missed == 0)
  }

  @Test(arguments: seen)
  func twoLookAlikesInARowAreLeftOutToo(_ first: Character) throws {
    var missed = 0
    for second in Self.seen {
      for form in 0...1 {
        for (before, after) in [("7\(first)\(second)", ""), ("", "\(first)\(second)7")] {
          let text = text { "Se \(before)\(forms($0[0])[form])\(after) i dag" }
          if try !becomes("Se \(before)\(token)\(after) i dag", text) { missed += 1 }
        }
      }
    }
    #expect(missed == 0)
  }

  @Test(arguments: seen)
  func twoNumbersWithALookAlikeBetweenThemAreRemoved(_ seen: Character) throws {
    var missed = 0
    for first in 0...1 {
      for second in 0...1 {
        for _ in 0..<5 {
          let text = text(numbers: 2) {
            "Se \(forms($0[0])[first])\(seen)\(forms($0[1])[second]) i dag"
          }
          if try !becomes("Se \(token)\(seen)\(token) i dag", text, count: 2) { missed += 1 }
        }
      }
    }
    #expect(missed == 0)
  }

  /// One digit of the number is misread as well: its first, its last or one inside.
  @Test(arguments: SlowSearch.lookAlikes)
  func aMisreadDigitInsideTheNumberChangesNothing(_ lookAlike: (seen: Character, digit: Int))
    throws
  {
    var rng = SystemRandomNumberGenerator()
    var missed = 0
    var cases = 0
    for position in [0, 3, 8, 10] {
      // No ID number starts with 8; one that starts with 5 or 6 is a D-number.
      if position == 0, lookAlike.digit == 8 { continue }
      let kind: GeneratedIDNumbers.Kind =
        position == 0 && lookAlike.digit > 3 ? .dNumber : .fodselsnummer
      for form in 0...1 {
        for border in ["|", "S"] {
          var text = ""
          repeat {
            let number = try #require(
              GeneratedIDNumbers.make(kind, matching: [position: lookAlike.digit], using: &rng))
            var read = number.map { Character(String($0)) }
            read[position] = lookAlike.seen
            text = "Se 7\(border)\(forms(String(read))[form])\(border)3 i dag"
          } while SlowSearch.validNumbers(in: text).count != 1
          cases += 1
          if try !becomes("Se 7\(border)\(token)\(border)3 i dag", text) { missed += 1 }
        }
      }
    }
    #expect(missed == 0)
    #expect(cases == (lookAlike.digit == 8 ? 12 : 16))
  }

  @Test(arguments: ["\n", "\r\n", "\n   ", "\r\n\t", " \n"])
  func aNumberOverTwoLinesIsRemoved(_ lineBreak: String) throws {
    var missed = 0
    for seen in Self.seen {
      for (before, after) in [("7\(seen)", ""), ("", "\(seen)7"), ("12\(seen)", "\(seen)2024")] {
        let text = text {
          "Se\n\(before)\($0[0].prefix(6))\(lineBreak)\($0[0].suffix(5))\(after)\ni dag"
        }
        if try !becomes("Se\n\(before)\(token)\(after)\ni dag", text) { missed += 1 }
      }
    }
    #expect(missed == 0)
  }

  /// Pipeline 2.2: 12 or more true digits in a row are not split.
  @Test func aTrueDigitGluedToTheNumberKeepsIt() throws {
    var changed = 0
    for _ in 0..<25 {
      for write: (String) -> String in [
        { "Se 7\($0) i dag" }, { "Se \($0)7 i dag" }, { "Se |7\($0) i dag" },
        { "Se 3|7\($0)|3 i dag" },
      ] {
        let text = text(numbers: 0) { _ in
          write(self.text { $0[0] })
        }
        if try !becomes(text, text, count: 0) { changed += 1 }
      }
    }
    #expect(changed == 0)
  }

  /// The checksum decides here as everywhere: these never pass it.
  @Test(arguments: [
    "KID: 7|01020312345", "KID-nummer: 010203 12345S2024", "Konto 12l45060710100B3",
    "Sak 2026I311299 12499|1", "Beløp 01020312345|1 250,00 kr",
  ])
  func otherNumbersStay(_ text: String) throws {
    #expect(try becomes(text, text, count: 0))
  }

  /// Random texts of digits, look-alikes, separators, words and numbers.
  @Test func randomTexts() throws {
    var rng = SystemRandomNumberGenerator()
    var lostWindows = 0
    var otherWindows = 0
    var leftValid = 0
    var newlyFound = 0
    var glued = 0
    for _ in 0..<2_000 {
      let text = Self.randomText(using: &rng)
      let offsets = Dictionary(
        uniqueKeysWithValues: zip(Array(text.indices) + [text.endIndex], 0...))
      func range(_ range: Range<String.Index>) -> Range<Int> {
        offsets[range.lowerBound]!..<offsets[range.upperBound]!
      }

      let found = CandidateScanner.windows(in: text, length: 11).map { range($0.range) }
      let all = SlowSearch.windows(in: text)
      if !Set(all.filter(\.isWholeGroups).map(\.range)).isSubset(of: found) { lostWindows += 1 }
      if all.filter({ !$0.isGlued }).map(\.range) != found { otherWindows += 1 }

      let removed = NorwegianIDRule().ranges(in: text).map(range)
      for number in all where NorwegianIDChecksum.isValid(number.digits) {
        if number.isGlued {
          glued += 1
        } else {
          if !number.isWholeGroups { newlyFound += 1 }
          if !removed.contains(where: { $0.contains(number.range) }) { leftValid += 1 }
        }
      }
    }
    #expect(lostWindows == 0)
    #expect(otherWindows == 0)
    #expect(leftValid == 0)
    #expect(newlyFound > 100)
    #expect(glued > 100)
  }

  private static func randomText(using rng: inout SystemRandomNumberGenerator) -> String {
    let separators =
      [" ", " ", " ", "\u{00A0}", "\u{202F}", "\t", "\n", "\r\n", ".", "-", "\u{2013}", "/", ":"]
      + SlowSearch.dashes.map(String.init)
    var text = ""
    for _ in 0..<Int.random(in: 2...9, using: &rng) {
      switch Int.random(in: 0...9, using: &rng) {
      case 0...1:
        for _ in 0..<Int.random(in: 1...6, using: &rng) {
          text += String(Int.random(in: 0...9, using: &rng))
        }
      case 2...4:
        for _ in 0..<Int.random(in: 1...2, using: &rng) {
          text.append(seen.randomElement(using: &rng)!)
        }
      case 5...6:
        for _ in 0..<Int.random(in: 1...2, using: &rng) {
          text += separators.randomElement(using: &rng)!
        }
      case 7:
        text += ["og", " kr ", "x", "SOSIAL", ",", "[", "D", PageMarker.literal(page: 2)]
          .randomElement(using: &rng)!
      default:
        let kind = GeneratedIDNumbers.Kind.allCases.randomElement(using: &rng)!
        let number = GeneratedIDNumbers.make(kind, using: &rng)
        for (position, digit) in number.enumerated() {
          let letter = SlowSearch.lookAlikes.filter { $0.digit == digit }
            .randomElement(using: &rng)?.seen
          let isMisread = Int.random(in: 0...19, using: &rng) == 0
          text.append(isMisread ? letter ?? Character("\(digit)") : Character("\(digit)"))
          if position == 5, Bool.random(using: &rng) {
            text += separators.randomElement(using: &rng)!
          } else if position == 5, Bool.random(using: &rng) {
            text += (["|", " | ", " I\n", "l "] + SlowSearch.middleSigns.map { " \($0) " })
              .randomElement(using: &rng)!
          }
        }
      }
    }
    return text
  }

  /// The longest row of look-alikes that a page can hold, with a digit in it. The time must not
  /// grow with the square of its length: that took over a minute here, this takes seconds.
  @Test func aLongRowOfLookAlikesIsQuick() {
    let half = String(repeating: "|", count: PageLimits.maxCharacters / 2)
    let time = ContinuousClock().measure {
      #expect(CandidateScanner.windows(in: half + "7" + half, length: 11).isEmpty)
    }
    #expect(time < .seconds(20))
  }
}
