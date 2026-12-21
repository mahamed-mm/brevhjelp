import Foundation

/// A decodable contract payload that knows which schema versions it accepts
/// and whether its own fields are consistent.
public protocol ValidatedPayload: Decodable, Sendable {
  static var knownSchemaVersions: Set<String> { get }
  var schemaVersion: String { get }
  func isSemanticallyValid() -> Bool
}

/// Why a payload was refused. Cases carry no message and no content.
public enum SchemaFailure: Error, Sendable, Equatable {
  case tooLarge
  case notDecodable
  case unknownVersion
  case invalid
}

public enum SchemaDecoding {
  public static let maxBodyBytes = 65_536

  /// Checks, in order: size, decode, schema version, semantic validity.
  public static func decode<P: ValidatedPayload>(
    _ type: P.Type, from data: Data
  ) throws(SchemaFailure) -> P {
    guard data.count <= maxBodyBytes else { throw .tooLarge }
    let value: P
    do {
      value = try StrictDecoder.make().decode(P.self, from: data)
    } catch {
      throw .notDecodable
    }
    guard P.knownSchemaVersions.contains(value.schemaVersion) else { throw .unknownVersion }
    guard value.isSemanticallyValid() else { throw .invalid }
    return value
  }
}
