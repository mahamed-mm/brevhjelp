import Capture
import CoreGraphics
import DocumentText
import Redaction

/// What the viewer shows of a letter: the text of each page, and while the letter is in work the
/// photos. There is no way to give a saved letter a photo. Its description gives counts only.
struct FullText {
  private enum Source {
    case read(RecognizedDocument)
    case redacted(String)
  }

  private let source: Source
  private let photos: [CapturedPage]

  /// For a letter in work: what is sent, as soon as there is such a text. Before that, on Text
  /// Review, what was read. nil when there is no letter any more.
  @MainActor init?(of session: ScanSession) {
    if let letter = session.letter {
      self.init(redacted: letter.text, photos: session.pages)
    } else if let document = session.document {
      self.init(read: document, photos: session.pages)
    } else {
      return nil
    }
  }

  /// The pages as they were read. Nothing has been removed from them yet, so an ID number is still
  /// there. Private, so that no screen shows this text when it has a redacted one.
  private init(read document: RecognizedDocument, photos: [CapturedPage]) {
    source = .read(document)
    self.photos = photos
  }

  /// For a result: what was sent. A letter that was cut has fewer pages than photos.
  init(redacted text: RedactedText, photos: [CapturedPage]) {
    source = .redacted(text.value)
    self.photos = photos
  }

  /// For a saved letter: its redacted text, with the page markers.
  init(saved text: String) {
    source = .redacted(text)
    photos = []
  }

  /// The text of each page, in order. There is always at least one.
  var pages: [String] {
    switch source {
    case .read(let document): document.pages.map(Self.text)
    case .redacted(let text): Self.pages(of: text)
    }
  }

  func photo(ofPage number: Int) -> CGImage? {
    photos.first { $0.number == number }?.image
  }

  /// With an empty line between the paragraphs, as the redacted text has them.
  private static func text(of page: RecognizedPage) -> String {
    let starts = Set(ParagraphGaps.lineIndices(in: page))
    return page.lines.enumerated()
      .map { starts.contains($0.offset) ? "\n" + $0.element.string : $0.element.string }
      .joined(separator: "\n")
  }

  /// Only the next page's marker, alone on its line, starts a page, as in `LetterText`.
  private static func pages(of text: String) -> [String] {
    var pages: [[Substring]] = [[]]
    for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
      if line == PageMarker.literal(page: pages.count + 1) {
        pages.append([])
      } else {
        pages[pages.count - 1].append(line)
      }
    }
    return pages.map { $0.joined(separator: "\n") }
  }
}

extension FullText: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  var description: String { "FullText(pages: \(pages.count), photos: \(photos.count))" }
  var debugDescription: String { description }
  var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
