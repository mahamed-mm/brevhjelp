import SwiftUI
import Testing

@testable import Brevhjelp

@MainActor
struct ReviewSnapshots {
  /// The sheet for a letter in work. The system draws its corners and its grabber.
  @Test func fullTextLive() throws {
    let text = FullText(
      redacted: try RunningExample.redacted([RunningExample.letter]),
      photos: [RunningExample.page(1)])
    try snapshot("fulltext.live", .somali) { _ in
      FullTextView(text: text) {}.background(Color(.surfaceElevated))
    }
  }
}
