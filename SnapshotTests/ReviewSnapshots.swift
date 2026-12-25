import LetterReview
import SwiftUI
import Testing

@testable import Brevhjelp

@MainActor
struct ReviewSnapshots {
  private static let quote = "Klagefristen er 6 uker fra datoen på dette brevet."

  private struct Review: View {
    var isDateSure = true
    var sentence: Found<String>?

    var body: some View {
      NavigationStack {
        TextReviewPage(
          readBack: ReadBack(
            sender: Found(value: "NAV", isSure: true),
            letterDate: Found(
              value: DateComponents(year: 2026, month: 12, day: 12), isSure: isDateSure),
            dateSentence: sentence),
          isUnsent: true, onOpenText: {}, onYes: {}, onNo: {}, onBack: {})
      }
    }
  }

  @Test func found() throws {
    try snapshot("review.found", .matrix) { _ in
      Review(sentence: Found(value: Self.quote, isSure: true))
    }
  }

  @Test func checkThis() throws {
    try snapshot("review.check_this", .somali) { _ in
      Review(isDateSure: false, sentence: Found(value: Self.quote, isSure: true))
    }
  }

  @Test func notFound() throws {
    try snapshot("review.not_found", .somali) { _ in Review() }
  }

  private struct Preview: View {
    let text: String
    let removedCount: Int

    var body: some View {
      NavigationStack {
        RedactionPreviewPage(
          letter: .init(text: text, removedCount: removedCount, wasTruncated: false),
          canSend: true, onSend: {}, onBack: {})
      }
    }
  }

  @Test func redactFound() throws {
    try snapshot("redact.found", .matrix) { _ in
      Preview(text: RunningExample.letter, removedCount: 1)
    }
  }

  @Test func redactNone() throws {
    try snapshot("redact.none", .somali) { _ in
      Preview(text: RunningExample.letterWithoutID, removedCount: 0)
    }
  }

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
