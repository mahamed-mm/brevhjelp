import CoreGraphics
import CoreImage
import Testing

@testable import Capture

@Suite struct QualityCheckTests {
  @Test func sharpTextPageIsSharp() {
    #expect(QualityCheck.verdict(for: CaptureRenderedPages.page()) == .sharp)
  }

  @Test func blurredPageIsBlurry() throws {
    let source = CIImage(cgImage: CaptureRenderedPages.page())
    let blurred = source.clampedToExtent().applyingGaussianBlur(sigma: 8).cropped(
      to: source.extent)
    let context = CIContext(options: [.useSoftwareRenderer: true])
    let cg = try #require(context.createCGImage(blurred, from: source.extent))
    #expect(QualityCheck.verdict(for: cg) == .blurry)
  }

  @Test func blankPageIsTooLittleContent() throws {
    let context = try #require(
      CGContext(
        data: nil, width: 800, height: 1000, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    context.setFillColor(CGColor(gray: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 800, height: 1000))
    let image = try #require(context.makeImage())
    #expect(QualityCheck.verdict(for: image) == .tooLittleContent)
  }

  @Test func thresholdsAreProvisionalConstants() {
    #expect(QualityCheck.blurVarianceThreshold == 100)
    #expect(QualityCheck.minEdgeFraction == 0.005)
  }

  @Test func capturedPageDescriptionGivesCountsOnly() {
    let page = CapturedPage(number: 2, image: CaptureRenderedPages.page())
    #expect(page.description == "CapturedPage(number: 2, width: 1240, height: 1754)")
    #expect(Mirror(reflecting: page).children.isEmpty)
  }
}
