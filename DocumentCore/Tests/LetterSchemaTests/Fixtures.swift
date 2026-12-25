import Foundation
import TestMaterial

/// The made-up letters with their expected answers.
enum Fixtures {
  static let ids = LetterFile.ids

  static func letterJSON(_ id: String) throws -> Data { try LetterFile(id).expected }

  static func letterAndJSON(_ id: String) throws -> (text: String, json: Data) {
    let letter = try LetterFile(id)
    return (letter.text, letter.expected)
  }
}
