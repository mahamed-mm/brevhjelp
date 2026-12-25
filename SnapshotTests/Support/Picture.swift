import Testing
import UIKit

/// An opaque bitmap: 8-bit sRGB, four bytes for each pixel.
struct Picture: Equatable {
  let width: Int
  let height: Int
  let pixels: [UInt8]

  init(_ image: CGImage) {
    let (width, height) = (image.width, image.height)
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    pixels.withUnsafeMutableBytes { bytes in
      Self.context(bytes, width, height)
        .draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    }
    self.init(width: width, height: height, pixels: pixels)
  }

  init?(png: Data) {
    guard let image = UIImage(data: png)?.cgImage else { return nil }
    self.init(image)
  }

  private init(width: Int, height: Int, pixels: [UInt8]) {
    self.width = width
    self.height = height
    self.pixels = pixels
  }

  func png() throws -> Data {
    var copy = pixels
    let image = copy.withUnsafeMutableBytes { Self.context($0, width, height).makeImage() }
    guard let data = image.flatMap({ UIImage(cgImage: $0).pngData() }) else {
      throw SnapshotError.noImage
    }
    return data
  }

  private static func context(
    _ bytes: UnsafeMutableRawBufferPointer, _ width: Int, _ height: Int
  ) -> CGContext {
    CGContext(
      data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8,
      bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  }
}

// MARK: - Comparison

extension Picture {
  /// A pixel differs when a channel is further off than this.
  static let channelTolerance = 2
  /// How many pixels may differ. Measured on iPhone 17 · iOS 27.2 with Body text: a view drawn
  /// again differs in 0 pixels, in the same run and in another run. A lost full stop is at least
  /// 8 pixels, a lost ring over an å 18 and a changed digit 47. 0.1 % of the smallest picture
  /// would be 351.
  static let maxDifferingPixels = 4

  /// The two ways the system draws the glass of a bar button were up to 125 pixels and 9 per
  /// channel apart, on the same device and system.
  static let maxGlassPixels = 200
  static let glassChannelTolerance = 12

  /// How many pixels differ, when that can be the glass of a bar button: the picture does not
  /// match `expected`, but has its size, and the difference is small and faint. Otherwise nil.
  func glassDifference(from expected: Picture) -> Int? {
    guard mismatch(with: expected) != nil, width == expected.width, height == expected.height
    else { return nil }
    let count = differingPixels(from: expected).count
    guard count <= Self.maxGlassPixels,
      differingPixels(from: expected, by: Self.glassChannelTolerance).isEmpty
    else { return nil }
    return count
  }

  /// What is wrong with this picture, or nil when it matches `expected`.
  func mismatch(with expected: Picture) -> String? {
    guard width == expected.width, height == expected.height else {
      return "it is \(width) × \(height), not \(expected.width) × \(expected.height)"
    }
    let count = differingPixels(from: expected).count
    guard count > Self.maxDifferingPixels else { return nil }
    return "\(count) pixels differ, at most \(Self.maxDifferingPixels) may"
  }

  /// White where this picture matches `expected`, red where it does not.
  func difference(from expected: Picture) -> Picture {
    let width = max(width, expected.width)
    let height = max(height, expected.height)
    var marked = [UInt8](repeating: 255, count: width * height * 4)
    func mark(_ x: Int, _ y: Int) {
      marked[(y * width + x) * 4 + 1] = 0
      marked[(y * width + x) * 4 + 2] = 0
    }
    for (x, y) in differingPixels(from: expected) { mark(x, y) }
    for y in 0..<height {
      let common = y < min(self.height, expected.height) ? min(self.width, expected.width) : 0
      for x in common..<width { mark(x, y) }
    }
    return Picture(width: width, height: height, pixels: marked)
  }

  /// The pixels that differ by more than `tolerance` in the part both pictures have.
  private func differingPixels(
    from other: Picture, by tolerance: Int = channelTolerance
  ) -> [(x: Int, y: Int)] {
    var found: [(x: Int, y: Int)] = []
    pixels.withUnsafeBytes { mine in
      other.pixels.withUnsafeBytes { theirs in
        for y in 0..<min(height, other.height) {
          let row = mine.baseAddress! + y * width * 4
          let otherRow = theirs.baseAddress! + y * other.width * 4
          let columns = min(width, other.width)
          if memcmp(row, otherRow, columns * 4) == 0 { continue }
          for x in 0..<columns {
            let differs = (x * 4..<x * 4 + 4).contains { byte in
              abs(
                Int(row.load(fromByteOffset: byte, as: UInt8.self))
                  - Int(otherRow.load(fromByteOffset: byte, as: UInt8.self)))
                > tolerance
            }
            if differs { found.append((x, y)) }
          }
        }
      }
    }
    return found
  }
}

extension Picture: CustomTestStringConvertible {
  /// A failed expectation prints this instead of every pixel.
  var testDescription: String { "\(width) × \(height) picture" }
}
