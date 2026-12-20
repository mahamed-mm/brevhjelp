/// The frozen marker that joins OCR pages in the text sent to the AI.
/// Only the exact form (U+2014 EM DASH on both sides) is a marker.
public enum PageMarker {
  /// `page` must be 1 or greater; a smaller value is a programmer error and traps.
  public static func literal(page: Int) -> String {
    precondition(page >= 1, "page numbers start at 1")
    return "\u{2014} Page \(page) \u{2014}"
  }

  /// Page numbers of exact markers, in order of appearance.
  public static func pages(in text: String) -> [Int] {
    let marker = /\u{2014} Page ([0-9]+) \u{2014}/
    return text.matches(of: marker).compactMap { Int($0.output.1) }
  }
}
