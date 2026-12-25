import Foundation

/// One of the made-up letters of `evals/letters`, from the copies in `Letters/` that
/// `tools/sync_fixtures.py` keeps in step. The package's tests get it through the target
/// TestMaterial; the app's tests compile this file and have the same folder in their bundles.
public struct LetterFile: Sendable {
  public enum LoadError: Error {
    case notFound(String)
    case malformed(String)
  }

  public static let ids = (1...20).map { "L" + String(format: "%02d", $0) }

  /// The text as recognised, with the blank lines around it.
  public let text: String
  /// The expected answer, as JSON.
  public let expected: Data

  public init(_ id: String) throws {
    let files = Self.bundle.urls(forResourcesWithExtension: "md", subdirectory: "Letters") ?? []
    guard let url = files.first(where: { $0.lastPathComponent.hasPrefix(id + "-") }) else {
      throw LoadError.notFound(id)
    }
    let file = try String(contentsOf: url, encoding: .utf8)
    guard let start = file.range(of: "## Letter text (as recognised)\n"),
      let end = file.range(of: "\n## Expected output", range: start.upperBound..<file.endIndex),
      let open = file.range(of: "```json\n", range: end.upperBound..<file.endIndex),
      let close = file.range(of: "\n```", range: open.upperBound..<file.endIndex)
    else { throw LoadError.malformed(id) }
    text = String(file[start.upperBound..<end.lowerBound])
    expected = Data(file[open.upperBound..<close.lowerBound].utf8)
  }

  #if SWIFT_PACKAGE
    private static let bundle = Bundle.module
  #else
    private static let bundle = Bundle(for: BundleToken.self)
    /// Its class lives in the test bundle, which is how the bundle is found.
    private final class BundleToken {}
  #endif
}
