import Accelerate
import CoreGraphics

public enum QualityVerdict: Sendable, Equatable {
  case sharp
  case blurry
  case tooLittleContent
}

/// Cheap on-device sharpness and content check. Thresholds are provisional
/// (docs/decisions.md, 2026-12-21 rulings) and are calibrated on device photos in Phase 12.
public enum QualityCheck {
  /// Laplacian variance below this is blurry.
  public static let blurVarianceThreshold: Float = 100
  /// Fraction of pixels that must have an absolute Laplacian above `edgeMagnitude`.
  public static let minEdgeFraction: Float = 0.005
  public static let edgeMagnitude: Float = 30
  public static let longEdge = 1024
  /// Minimum spread between darkest and lightest grey level for a page to count as having content.
  public static let minTonalRange: UInt8 = 16

  public static func verdict(for image: CGImage) -> QualityVerdict {
    guard let stats = laplacianStats(image) else { return .tooLittleContent }
    // A fully blurred page has almost no strong edges, so tone is checked first: a page
    // with real tonal contrast but no edges is blurry, a flat page has too little content.
    if stats.tonalRange < minTonalRange { return .tooLittleContent }
    if stats.variance < blurVarianceThreshold { return .blurry }
    if stats.edgeFraction < minEdgeFraction { return .tooLittleContent }
    return .sharp
  }

  struct Stats {
    let variance: Float
    let edgeFraction: Float
    let tonalRange: UInt8
  }

  static func laplacianStats(_ image: CGImage) -> Stats? {
    let longest = max(image.width, image.height)
    guard longest > 0 else { return nil }
    let scale = Double(longEdge) / Double(longest)
    let width = max(3, Int((Double(image.width) * scale).rounded()))
    let height = max(3, Int((Double(image.height) * scale).rounded()))

    var gray = [UInt8](repeating: 0, count: width * height)
    let drawn = gray.withUnsafeMutableBytes { buffer -> Bool in
      guard
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
          bitmapInfo: CGImageAlphaInfo.none.rawValue)
      else { return false }
      context.interpolationQuality = .high
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      return true
    }
    guard drawn else { return nil }

    var source = [Float](repeating: 0, count: width * height)
    gray.withUnsafeBufferPointer { src in
      source.withUnsafeMutableBufferPointer { dst in
        var s = vImage_Buffer(
          data: UnsafeMutableRawPointer(mutating: src.baseAddress),
          height: vImagePixelCount(height),
          width: vImagePixelCount(width), rowBytes: width)
        var d = vImage_Buffer(
          data: dst.baseAddress, height: vImagePixelCount(height),
          width: vImagePixelCount(width), rowBytes: width * MemoryLayout<Float>.size)
        vImageConvert_Planar8toPlanarF(&s, &d, 255, 0, vImage_Flags(kvImageNoFlags))
      }
    }

    let kernel: [Float] = [0, 1, 0, 1, -4, 1, 0, 1, 0]
    var output = [Float](repeating: 0, count: width * height)
    let status = source.withUnsafeMutableBufferPointer { src in
      output.withUnsafeMutableBufferPointer { dst -> vImage_Error in
        var s = vImage_Buffer(
          data: src.baseAddress, height: vImagePixelCount(height),
          width: vImagePixelCount(width), rowBytes: width * MemoryLayout<Float>.size)
        var d = vImage_Buffer(
          data: dst.baseAddress, height: vImagePixelCount(height),
          width: vImagePixelCount(width), rowBytes: width * MemoryLayout<Float>.size)
        return vImageConvolve_PlanarF(
          &s, &d, nil, 0, 0, kernel, 3, 3, 0, vImage_Flags(kvImageEdgeExtend))
      }
    }
    guard status == kvImageNoError else { return nil }

    var sum: Double = 0
    var sumSquares: Double = 0
    var edges = 0
    for value in output {
      sum += Double(value)
      sumSquares += Double(value) * Double(value)
      if abs(value) > edgeMagnitude { edges += 1 }
    }
    let count = Double(output.count)
    let mean = sum / count
    let variance = Float(max(0, sumSquares / count - mean * mean))
    let tonalRange = (gray.max() ?? 0) - (gray.min() ?? 0)
    return Stats(
      variance: variance, edgeFraction: Float(edges) / Float(output.count), tonalRange: tonalRange)
  }
}
