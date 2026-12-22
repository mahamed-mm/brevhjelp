import Foundation

/// Loads the synthetic eval letters that `tools/sync_fixtures.py` copies into the test bundle.
/// Compiled into every app test bundle.
enum LetterFixtures {
  struct Letter {
    /// The text as recognised, without the blank lines around it: exactly what the mock
    /// proxy's fixture provider matches (it strips both sides).
    let text: String
    /// The expected-output JSON.
    let json: Data
  }

  enum LoadError: Error {
    case notFound(String)
    case malformed(String)
  }

  static let ids = (1...20).map { "L" + String(format: "%02d", $0) }

  static func load(_ id: String) throws -> Letter {
    let files =
      Bundle(for: BundleToken.self).urls(forResourcesWithExtension: "md", subdirectory: "Letters")
      ?? []
    guard let url = files.first(where: { $0.lastPathComponent.hasPrefix(id + "-") }) else {
      throw LoadError.notFound(id)
    }
    let file = try String(contentsOf: url, encoding: .utf8)
    guard let start = file.range(of: "## Letter text (as recognised)\n"),
      let end = file.range(of: "\n## Expected output", range: start.upperBound..<file.endIndex),
      let open = file.range(of: "```json\n", range: end.upperBound..<file.endIndex),
      let close = file.range(of: "\n```", range: open.upperBound..<file.endIndex)
    else { throw LoadError.malformed(id) }
    return Letter(
      text: file[start.upperBound..<end.lowerBound]
        .trimmingCharacters(in: .whitespacesAndNewlines),
      json: Data(file[open.upperBound..<close.lowerBound].utf8))
  }

  /// Its class lives in the test bundle, which is how the bundle is found.
  private final class BundleToken {}
}
