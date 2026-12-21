import Capture
import CoreGraphics
import DocumentText
import Vision

public enum RecognitionFailure: Error, Sendable {
  case visionFailed
}

/// On-device OCR with Vision. Nothing here touches the network.
public struct TextRecognizer: Sendable {
  static let preferredLanguages = ["nb-NO", "nn-NO", "en-US"]

  /// Test hook, called on the thread that does the work.
  let workHook: (@Sendable () -> Void)?

  public init() { self.workHook = nil }

  init(workHook: (@Sendable () -> Void)?) { self.workHook = workHook }

  public func recognize(_ pages: [CapturedPage]) async throws(RecognitionFailure)
    -> RecognizedDocument
  {
    let hook = workHook
    let result: Result<[RecognizedPage], RecognitionFailure> = await Task.detached(
      priority: .userInitiated
    ) {
      hook?()
      var recognised: [RecognizedPage] = []
      for (index, page) in pages.enumerated() {
        do {
          let request = Self.makeRequest()
          try VNImageRequestHandler(cgImage: page.image).perform([request])
          let lines = (request.results ?? []).compactMap { observation -> TextLine? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            return TextLine(
              string: candidate.string, boundingBox: observation.boundingBox,
              confidence: candidate.confidence)
          }
          recognised.append(RecognizedPage(number: index + 1, lines: lines))
        } catch {
          return .failure(.visionFailed)
        }
      }
      return .success(recognised)
    }.value
    switch result {
    case .failure(let failure): throw failure
    case .success(let recognised):
      do { return try RecognizedDocument(pages: recognised) } catch { throw .visionFailed }
    }
  }

  static func makeRequest() -> VNRecognizeTextRequest {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    let supported = (try? request.supportedRecognitionLanguages()) ?? []
    request.recognitionLanguages = preferredLanguages.filter { supported.contains($0) }
    return request
  }
}
