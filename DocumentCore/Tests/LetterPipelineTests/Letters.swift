import CoreGraphics
import DocumentText
import Foundation
import LetterSchema
import Schema

/// The synthetic eval letters that `tools/sync_fixtures.py` copies into the test bundle.
struct Letter {
  enum LoadError: Error {
    case notFound(String)
    case malformed(String)
  }

  static let ids = (1...20).map { "L" + String(format: "%02d", $0) }

  let document: RecognizedDocument
  private let expected: [String: Any]

  init(_ id: String) throws {
    let files = Bundle.module.urls(forResourcesWithExtension: "md", subdirectory: "Letters") ?? []
    guard let url = files.first(where: { $0.lastPathComponent.hasPrefix(id + "-") }) else {
      throw LoadError.notFound(id)
    }
    let file = try String(contentsOf: url, encoding: .utf8)
    guard let start = file.range(of: "## Letter text (as recognised)\n"),
      let end = file.range(of: "\n## Expected output", range: start.upperBound..<file.endIndex),
      let open = file.range(of: "```json\n", range: end.upperBound..<file.endIndex),
      let close = file.range(of: "\n```", range: open.upperBound..<file.endIndex),
      let json = try JSONSerialization.jsonObject(
        with: Data(file[open.upperBound..<close.lowerBound].utf8)) as? [String: Any]
    else { throw LoadError.malformed(id) }
    expected = json
    document = try Self.document(pages: Self.pages(of: file[start.upperBound..<end.lowerBound]))
  }

  /// One recognised page per string, one line of text per line.
  static func document(pages: [String]) throws -> RecognizedDocument {
    try RecognizedDocument(
      pages: pages.enumerated().map { index, text in
        RecognizedPage(
          number: index + 1,
          lines: text.split(separator: "\n").map {
            TextLine(string: String($0), boundingBox: .zero, confidence: 1)
          })
      })
  }

  /// The same text with every line a paragraph of its own: each stands higher on the page than
  /// the line before it.
  static func everyLineApart(_ document: RecognizedDocument) throws -> RecognizedDocument {
    try RecognizedDocument(
      pages: document.pages.map { page in
        let step = 1 / Double(page.lines.count)
        return RecognizedPage(
          number: page.number,
          lines: page.lines.enumerated().map { index, line in
            TextLine(
              string: line.string,
              boundingBox: CGRect(x: 0.1, y: step * Double(index), width: 0.8, height: step / 2),
              confidence: line.confidence)
          })
      })
  }

  /// The letter's expected answer as the proxy sends it, with the link's URL filled in, after
  /// `changes` to its top-level keys (`NSNull` for null).
  func answer(changing changes: [String: Any] = [:]) throws -> LetterExplanation {
    var object = expected
    if let link = object["official_link"] as? [String: Any],
      let domain = (link["domain"] as? String).flatMap(DomainKey.init(rawValue:))
    {
      object["official_link"] = [
        "domain": domain.rawValue, "url": Allowlist.canonicalURL(for: domain).absoluteString,
      ]
    }
    object.merge(changes) { $1 }
    return try SchemaDecoding.decode(
      LetterExplanation.self, from: JSONSerialization.data(withJSONObject: object))
  }

  private static func pages(of text: Substring) -> [String] {
    var pages = [""]
    for line in text.split(separator: "\n") {
      if line == PageMarker.literal(page: pages.count + 1) {
        pages.append("")
      } else {
        pages[pages.count - 1] += line + "\n"
      }
    }
    return pages
  }
}
