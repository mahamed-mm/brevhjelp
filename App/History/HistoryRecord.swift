import Foundation
import LetterPipeline
import LetterSchema
import SecureStore

/// A saved letter: the redacted text and the explanation, and when it was saved. Never the photo,
/// and never the text with ID numbers: it is made from a `PreparedLetter`, which has neither.
struct HistoryRecord: StorableRecord, Identifiable {
  static let currentVersion = 1

  let recordVersion: Int
  let id: UUID
  let savedAt: Date
  /// With the page markers.
  let letterText: String
  /// nil when the answer failed the schema.
  let explanation: LetterExplanation?

  init(id: UUID, savedAt: Date, letter: PreparedLetter, result: LetterResult) {
    recordVersion = Self.currentVersion
    self.id = id
    self.savedAt = savedAt
    letterText = letter.text.value
    explanation = result.explanation
  }

  /// What the saved letter is shown with. It was checked before it was saved.
  var result: LetterResult { LetterResult(alreadyGuarded: explanation) }

  /// Fails for a version this app does not know, and when anything is missing.
  init(from decoder: any Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    recordVersion = try values.decode(Int.self, forKey: .recordVersion)
    guard recordVersion == Self.currentVersion else {
      throw DecodingError.dataCorruptedError(
        forKey: .recordVersion, in: values, debugDescription: "unknown version")
    }
    id = try values.decode(UUID.self, forKey: .id)
    savedAt = try values.decode(Date.self, forKey: .savedAt)
    letterText = try values.decode(String.self, forKey: .letterText)
    explanation = try values.decode(LetterExplanation?.self, forKey: .explanation)
  }

  func encode(to encoder: any Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(recordVersion, forKey: .recordVersion)
    try values.encode(id, forKey: .id)
    try values.encode(savedAt, forKey: .savedAt)
    try values.encode(letterText, forKey: .letterText)
    // Also when it is nil: a missing one is a damaged record.
    try values.encode(explanation, forKey: .explanation)
  }

  private enum CodingKeys: String, CodingKey {
    case recordVersion, id, savedAt, letterText, explanation
  }

  /// The sender and the type only when a sentence of the letter proves them: without one they are
  /// free words of the AI, and the list has no room to say so (P157).
  var indexRow: HistoryRow {
    let isSenderProven = explanation?.senderSourceQuote?.hasWords == true
    let isTypeProven = explanation?.letterTypeSourceQuote?.hasWords == true
    return HistoryRow(
      id: id, sender: isSenderProven ? explanation?.sender : nil,
      letterType: isTypeProven ? explanation?.letterType : nil,
      letterDate: explanation?.letterDate, savedAt: savedAt,
      isNotSure: result.variant != .result)
  }

  /// The user sees that there is something, and can delete it.
  static func unreadableRow(id: UUID, modified: Date) -> HistoryRow? {
    HistoryRow(
      id: id, sender: nil, letterType: nil, letterDate: nil, savedAt: modified, isNotSure: true)
  }
}

/// What the list of saved letters shows of one, and all that the index holds.
struct HistoryRow: Codable, Sendable, Equatable, Identifiable {
  let id: UUID
  let sender: String?
  let letterType: LetterType?
  /// ISO `YYYY-MM-DD`.
  let letterDate: String?
  let savedAt: Date
  /// The letter is shown on Result Low Confidence, or cannot be read any more.
  let isNotSure: Bool
}

/// Nothing about the letter: not in text, not in a dump.
extension HistoryRecord: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  var description: String { "HistoryRecord(characters: \(letterText.count))" }
  var debugDescription: String { description }
  var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension HistoryRow: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  var description: String { "HistoryRow(isNotSure: \(isNotSure))" }
  var debugDescription: String { description }
  var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
