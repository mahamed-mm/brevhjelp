import CoreGraphics

/// One captured letter page, held in memory only. Never written to disk.
/// Holds letter content: not Codable, and its description gives counts only.
public struct CapturedPage: @unchecked Sendable {
  public let number: Int
  public let image: CGImage

  public init(number: Int, image: CGImage) {
    self.number = number
    self.image = image
  }
}

extension CapturedPage: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String {
    "CapturedPage(number: \(number), width: \(image.width), height: \(image.height))"
  }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
