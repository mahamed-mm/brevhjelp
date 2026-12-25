import Foundation
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp

/// Compares every picture of the state `id` with the saved one, or saves it when recording.
///
/// `id` is a row of design/snapshot-coverage.md and `tier` is that row's tier. The pictures are
/// `References/<id>/<so|nb|en>-<light|dark>-<default|ax5>.png`.
///
/// The pictures are committed and attached to test results. `content` may show the running
/// example (`RunningExample`) and the app's own copy, nothing else. A generated ID number must
/// never be in a picture.
///
/// A screen that is too high and does not scroll fails, and so does a matrix whose pictures are
/// the same in two languages. tools/check_snapshots.py reads the calls: write `id` and `tier` out
/// here, directly in a `@Test` function. Ids that start with `test.` are for the helper's own tests.
///
/// The system draws the glass of a bar button in one of two ways, and now and then picks the other
/// one. So a picture that is no further off than that (`Picture.glassDifference`) is drawn again,
/// twice at most, and each time leaves a warning in the result bundle. Anything larger fails at
/// once. A view that is always drawn the same gains nothing from this: a small change to it fails
/// three times. A view that varies this little by itself can pass, so look into a state that keeps
/// giving warnings.
///
/// SwiftUI animations are shown at their end and Core Animation at its first frame. Nothing
/// waits for work on the main queue, so give the view its final state, and never the clock.
@MainActor func snapshot(
  _ id: String, _ tier: Tier, in references: SnapshotReferences = .repository,
  sourceLocation: SourceLocation = #_sourceLocation,
  @ViewBuilder content: (LocalizationController) -> some View
) throws {
  try references.checkSystem()
  let pictures = try tier.cases.map { ($0, try picture($0, of: id, content: content)) }
  let untranslated = untranslated(pictures)
  for problem in untranslated {
    Issue.record("\(id): \(problem)", sourceLocation: sourceLocation)
  }
  if references.isRecording && !untranslated.isEmpty { return }
  var recorded: [String] = []
  for (snapshotCase, actual) in pictures {
    let path = "\(id)/\(snapshotCase.fileName)"
    if references.isRecording {
      let again = try picture(snapshotCase, of: id, content: content)
      if let mismatch = again.mismatch(with: actual) {
        Issue.record(
          """
          \(path) was not saved: the view was drawn again and looked different (\(mismatch)). \
          Record it again. If this comes back, the view varies by itself.
          """, sourceLocation: sourceLocation)
      } else if let change = try references.record(actual, at: path) {
        recorded.append(change)
      }
    } else {
      var actual = actual
      for _ in 0..<2 {
        guard let pixels = references.glassDifference(of: actual, from: path) else { break }
        Issue.record(
          "\(path) is drawn again: \(pixels) pixels are as far off as the glass of a bar button.",
          severity: .warning, sourceLocation: sourceLocation)
        actual = try picture(snapshotCase, of: id, content: content)
      }
      references.compare(actual, with: path, sourceLocation)
    }
  }
  if references.isRecording {
    let new = recorded.count { $0 == "new" }
    Issue.record(
      """
      Recorded \(id): \(new) new, \(recorded.count - new) changed. Look at the pictures, then \
      run again without RECORD_SNAPSHOTS.
      """, sourceLocation: sourceLocation)
  }
}

/// The pictures that look the same in an earlier language: their content ignores the language.
private func untranslated(_ pictures: [(SnapshotCase, Picture)]) -> [Comment] {
  pictures.enumerated().compactMap { index, current in
    let twin = pictures[..<index].first { earlier in
      var translated = earlier.0
      translated.language = current.0.language
      return translated == current.0 && current.1.mismatch(with: earlier.1) == nil
    }
    return twin.map {
      """
      \(current.0.fileName) is the same as \($0.0.fileName). The content does not use the \
      language it is given.
      """
    }
  }
}

enum SnapshotError: Error, Equatable, CustomStringConvertible {
  case wrongSystem(actual: String, recorded: String)
  case cut(by: Int)
  case doesNotScroll(by: Int)
  case noImage

  var description: String {
    switch self {
    case .wrongSystem(let actual, let recorded):
      """
      The pictures were recorded on \(recorded) and this is \(actual), which draws text \
      differently. Run tools/app-tests.sh snapshots. To move to a new system, change \
      SnapshotTests/References/ENVIRONMENT and record every picture again.
      """
    case .cut(let points):
      """
      \(points) pt of the content stay out of sight however high the window is. Something in \
      it scrolls inside a fixed height.
      """
    case .doesNotScroll(let points):
      """
      The content that does not scroll is \(points) pt too high for the screen, so a phone \
      squeezes or cuts it. Put it in the ScrollView.
      """
    case .noImage:
      "The view could not be drawn."
    }
  }
}

/// The saved pictures, and what this run does with them.
struct SnapshotReferences {
  static let recordCommand = "TEST_RUNNER_RECORD_SNAPSHOTS=1 tools/app-tests.sh snapshots"

  @MainActor static let repository: SnapshotReferences = {
    let environment = ProcessInfo.processInfo.environment
    return SnapshotReferences(
      folder: URL(filePath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appending(path: "References"),
      isRecording: environment["RECORD_SNAPSHOTS"] == "1",
      system: """
        \(environment["SIMULATOR_DEVICE_NAME"] ?? UIDevice.current.model) · \
        iOS \(UIDevice.current.systemVersion)
        """)
  }()

  var folder: URL
  var isRecording: Bool
  /// The device and system of this run.
  var system: String

  func checkSystem() throws {
    let file = folder.appending(path: "ENVIRONMENT")
    let recorded = try String(contentsOf: file, encoding: .utf8)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard recorded == system else {
      throw SnapshotError.wrongSystem(actual: system, recorded: recorded)
    }
  }

  /// "new" or "changed" when a file was written. A picture that still matches is left as it is.
  func record(_ actual: Picture, at path: String) throws -> String? {
    let file = folder.appending(path: path)
    let saved = try? Data(contentsOf: file)
    if let expected = saved.flatMap(Picture.init(png:)), actual.mismatch(with: expected) == nil {
      return nil
    }
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try actual.png().write(to: file)
    return saved == nil ? "new" : "changed"
  }

  /// See `Picture.glassDifference`. Nil when there is no saved picture.
  func glassDifference(of actual: Picture, from path: String) -> Int? {
    let saved = try? Data(contentsOf: folder.appending(path: path))
    return saved.flatMap(Picture.init(png:)).flatMap(actual.glassDifference)
  }

  func compare(_ actual: Picture, with path: String, _ sourceLocation: SourceLocation) {
    func attach(_ picture: Picture, _ role: String) {
      guard let png = try? picture.png() else { return }
      let name = path.replacing("/", with: "-").replacing(".png", with: "-\(role).png")
      Attachment.record(png, named: name, sourceLocation: sourceLocation)
    }
    guard let saved = try? Data(contentsOf: folder.appending(path: path)) else {
      attach(actual, "actual")
      Issue.record(
        """
        SnapshotTests/References/\(path) does not exist. If this state is new, record it: \
        \(Self.recordCommand)
        """, sourceLocation: sourceLocation)
      return
    }
    guard let expected = Picture(png: saved) else {
      Issue.record(
        "SnapshotTests/References/\(path) is not a picture.", sourceLocation: sourceLocation)
      return
    }
    guard let mismatch = actual.mismatch(with: expected) else { return }
    attach(expected, "expected")
    attach(actual, "actual")
    attach(actual.difference(from: expected), "difference")
    Issue.record(
      "\(path) does not match the saved picture: \(mismatch).", sourceLocation: sourceLocation)
  }
}
