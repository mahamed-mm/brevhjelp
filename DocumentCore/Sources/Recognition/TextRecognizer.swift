import Capture
import CoreGraphics
import DocumentText
import Vision

public enum RecognitionFailure: Error, Sendable {
  case visionFailed
  case cancelled
}

/// On-device OCR with Vision. Nothing here touches the network.
public struct TextRecognizer: Sendable {
  static let preferredLanguages = ["nb-NO", "nn-NO", "en-US"]

  /// Test hook, called before each page on the thread that does the work.
  let workHook: (@Sendable () -> Void)?

  public init() { self.workHook = nil }

  init(workHook: (@Sendable () -> Void)?) { self.workHook = workHook }

  /// The result's pages keep their `CapturedPage.number`; numbers other than 1, 2, 3 … in
  /// that order throw `.visionFailed`. A cancelled caller always gets `.cancelled`: the page
  /// being read may finish, the next one does not start.
  public func recognize(_ pages: [CapturedPage]) async throws(RecognitionFailure)
    -> RecognizedDocument
  {
    // Before the work exists, so a caller that is already cancelled starts none of it.
    if Task.isCancelled { throw .cancelled }
    // Also before the work: `RecognizedDocument` would refuse these only after Vision ran.
    guard pages.enumerated().allSatisfy({ $0.element.number == $0.offset + 1 }) else {
      throw .visionFailed
    }
    let hook = workHook
    // Detached to keep Vision off the caller's actor. It does not inherit cancellation, so
    // the handler passes it on.
    let work = Task.detached(priority: .userInitiated) {
      () -> Result<[RecognizedPage], RecognitionFailure> in
      var recognised: [RecognizedPage] = []
      for page in pages {
        if Task.isCancelled { return .failure(.cancelled) }
        hook?()
        do {
          let request = Self.makeRequest()
          try VNImageRequestHandler(cgImage: page.image).perform([request])
          let lines = (request.results ?? []).compactMap { observation -> TextLine? in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            return TextLine(
              string: candidate.string, boundingBox: observation.boundingBox,
              confidence: candidate.confidence)
          }
          recognised.append(RecognizedPage(number: page.number, lines: lines))
        } catch {
          return .failure(.visionFailed)
        }
      }
      return .success(recognised)
    }
    let result = await withTaskCancellationHandler {
      await work.value
    } onCancel: {
      work.cancel()
    }
    // Cancelled during the last page: there was no next page to stop at.
    if Task.isCancelled { throw .cancelled }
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
