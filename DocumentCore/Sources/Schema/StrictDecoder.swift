import Foundation

/// The one JSON decoder for contract types.
///
/// No key-decoding strategy: every contract type spells its keys out in
/// explicit `CodingKeys`, so a renamed key can never be mapped by accident.
public enum StrictDecoder {
  public static func make() -> JSONDecoder {
    JSONDecoder()
  }
}
