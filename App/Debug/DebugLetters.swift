#if DEBUG
  import Capture
  import DocumentText
  import Recognition
  import Redaction

  /// A made-up letter, with `RedactedText.token` where a real one would have an ID number. That is
  /// how the letters in `evals/` are written.
  struct DebugLetter: Sendable {
    /// The text of each page, without our marks between them.
    let pages: [String]

    init(_ text: String) {
      var pages: [[Substring]] = [[]]
      for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
        if line == PageMarker.literal(page: pages.count + 1) {
          pages.append([])
        } else {
          pages[pages.count - 1].append(line)
        }
      }
      self.pages = pages.map { $0.joined(separator: "\n") }
    }

    /// The pages with an ID number for each token, so that the app has something to remove. The
    /// numbers are new each time and valid, so they may belong to someone: they are only in what
    /// this returns, and never in a log, a picture or the message of a test.
    func pagesWithIDNumbers() -> [String] {
      var random = SystemRandomNumberGenerator()
      return pages.map { page in
        let parts = page.split(separator: RedactedText.token, omittingEmptySubsequences: false)
        return parts.dropFirst().reduce(String(parts[0])) { text, part in
          text + Self.idNumber(using: &random) + part
        }
      }
    }

    /// The day, month and year of birth, three digits, and the two that check the rest.
    private static func idNumber(using random: inout some RandomNumberGenerator) -> String {
      while true {
        let birth = [
          Int.random(in: 1...28, using: &random), Int.random(in: 1...12, using: &random),
          Int.random(in: 0...99, using: &random),
        ]
        let digits =
          birth.flatMap { [$0 / 10, $0 % 10] }
          + (0..<3).map { _ in Int.random(in: 0...9, using: &random) }
        guard let first = checkDigit(digits, weights: [3, 7, 6, 1, 8, 9, 4, 5, 2]),
          let second = checkDigit(digits + [first], weights: [5, 4, 3, 2, 7, 6, 5, 4, 3, 2])
        else { continue }
        return (digits + [first, second]).map(String.init).joined()
      }
    }

    private static func checkDigit(_ digits: [Int], weights: [Int]) -> Int? {
      let rest = zip(digits, weights).reduce(0) { $0 + $1.0 * $1.1 } % 11
      return rest == 0 ? 0 : rest == 1 ? nil : 11 - rest
    }
  }

  /// Nothing of the letter, as with every other type that holds one.
  extension DebugLetter: CustomStringConvertible, CustomReflectable {
    var description: String { "DebugLetter(pages: \(pages.count))" }
    var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
  }

  /// Reads the letter instead of the photos. A photo has the text of the page with its place, so a
  /// page that is taken again has the same text again. More photos than pages have none.
  struct DebugRecognizer: LetterRecognizing {
    let letter: DebugLetter
    /// False: no text is found in any photo.
    let isReadable: Bool

    func recognize(
      _ pages: [CapturedPage]
    ) async throws(RecognitionFailure) -> RecognizedDocument {
      let texts = isReadable ? letter.pagesWithIDNumbers() : []
      let read = pages.indices.map { index in
        RecognizedPage(
          number: index + 1, lines: texts.indices.contains(index) ? Self.lines(texts[index]) : [])
      }
      do { return try RecognizedDocument(pages: read) } catch { throw .visionFailed }
    }

    /// Nobody knows where on the photo they are, so the boxes are empty. An empty line stays: the
    /// letter comes back as it was given.
    private static func lines(_ text: String) -> [TextLine] {
      text.split(separator: "\n", omittingEmptySubsequences: false).map {
        TextLine(string: String($0), boundingBox: .zero, confidence: 1)
      }
    }
  }
#endif
