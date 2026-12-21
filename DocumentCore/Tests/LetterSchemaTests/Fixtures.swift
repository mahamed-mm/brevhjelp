import Foundation

enum FixtureError: Error {
  case notFound(String)
  case noJSONBlock(String)
}

/// Loads the eval letters synced into the test bundle by `tools/sync_fixtures.py`.
enum Fixtures {
  static let ids = (1...20).map { "L" + String(format: "%02d", $0) }

  static func letterJSON(_ id: String) throws -> Data {
    let dir = try lettersDirectory()
    let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
    guard let name = names.first(where: { $0.hasPrefix(id + "-") && $0.hasSuffix(".md") }) else {
      throw FixtureError.notFound(id)
    }
    let text = try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
    guard let heading = text.range(of: "## Expected output"),
      let open = text.range(of: "```json\n", range: heading.upperBound..<text.endIndex),
      let close = text.range(of: "\n```", range: open.upperBound..<text.endIndex)
    else { throw FixtureError.noJSONBlock(id) }
    return Data(text[open.upperBound..<close.lowerBound].utf8)
  }
}

extension Fixtures {
  /// The recognised letter text and the expected-response JSON of one fixture.
  static func letterAndJSON(_ id: String) throws -> (text: String, json: Data) {
    let dir = try lettersDirectory()
    let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
    guard let name = names.first(where: { $0.hasPrefix(id + "-") && $0.hasSuffix(".md") }) else {
      throw FixtureError.notFound(id)
    }
    let file = try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
    guard let start = file.range(of: "## Letter text (as recognised)\n"),
      let end = file.range(of: "\n## Expected output", range: start.upperBound..<file.endIndex)
    else { throw FixtureError.noJSONBlock(id) }
    return (String(file[start.upperBound..<end.lowerBound]), try letterJSON(id))
  }

  fileprivate static func lettersDirectory() throws -> URL {
    guard let url = Bundle.module.resourceURL?.appendingPathComponent("Letters") else {
      throw FixtureError.notFound("Letters")
    }
    return url
  }
}
