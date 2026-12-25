import DocumentText
import ExplainClient
import Foundation
import LetterPipeline
import LetterReview
import Network
import Redaction
import SwiftUI
import Testing
import UIKit
import os

@testable import Brevhjelp
@testable import PrivacyUI

/// "Did we read this right?" (screens.md 2.6), in the app.
@MainActor @Suite(.timeLimit(.minutes(2)))
struct TextReviewTests {
  /// The first sentence that has a date or a period is the one with the time limit.
  private static let clear = """
    NAV
    Vedtak.
    Klagefristen er 6 uker fra datoen på dette brevet.
    Vi har behandlet søknaden din om dagpenger. Du kan ringe oss hvis du har spørsmål om vedtaket.

    """

  @Test func theReadBackIsReadBeforeTheWayToTheText() async throws {
    let letter = try await LetterOnScreen([Self.clear + "Vi skrev dette 12.12.2026."])
    try await letter.show()
    let shown = try letter.elements
    #expect(
      try letter.labels == [
        "Weli waxba lama dirin.", "Si sax ah ma u akhrinnay?", "Ka yimid: NAV",
        "Taariikhda warqadda: Diseembar 12, 2026. Hubi tan",
        "Jumlad taariikh leh. Warqadda waxaa ku qoran: "
          + "Klagefristen er 6 uker fra datoen på dette brevet.",
        "Qoraalka warqadda", "Haa, tani waa sax", "Maya, mar kale sawir",
      ])
    // Seen, the way to the text stands above the question.
    let pill = try #require(shown.first { $0.identifier == "original.pill" })
    let heading = try #require(shown.first { $0.identifier == "review.heading" })
    let status = try #require(shown.first { $0.identifier == "review.status" })
    #expect(status.frame.maxY < pill.frame.minY && pill.frame.maxY < heading.frame.minY)
    #expect(heading.traits.contains(.header))
    #expect(shown.filter { $0.traits.contains(.button) }.map(\.identifier).contains("review.yes"))
    #expect(shown.contains { $0.identifier == "review.no" })
  }

  /// What was read is Norwegian, whatever the app's language is.
  @Test func theLettersWordsAreSpokenAsNorwegian() async throws {
    let letter = try await LetterOnScreen([Self.clear])
    try await letter.show()
    func languages(_ label: String) throws -> [String] {
      let row = try #require(try letter.elements.first { $0.label.hasPrefix(label) })
      return row.spokenLanguages.map { String($0.prefix(2)) }
    }
    #expect(try languages("Ka yimid") == ["so", "nb"])
    #expect(try languages("Jumlad taariikh leh") == ["so", "nb"])
    #expect(try languages("Si sax ah") == ["so"])
  }

  @Test func unsureFieldShowsCheckThis() async throws {
    let letter = try await LetterOnScreen([
      """
      Oslo kommune
      12.12.2026
      Du får plass i barnehagen fra 01.12.2026.
      Vi har behandlet søknaden din om plass. Du kan ringe oss hvis du har spørsmål om vedtaket.
      """
    ])
    #expect(try letter.session.readBack?.sender?.isSure == false)
    try await letter.show()
    let rows = try letter.labels.filter { $0.hasSuffix("Hubi tan") }
    #expect(rows.count == 3, "\(rows)")
    #expect(rows.first == "Ka yimid: Oslo kommune. Hubi tan")
  }

  /// Not found is not a mistake, so it has no badge, and the reader can go on.
  @Test func missingFieldShowsNotFound() async throws {
    let letter = try await LetterOnScreen([
      """
      Vedtak om dagpenger
      Vi har behandlet søknaden din om dagpenger. Du kan ringe oss hvis du har spørsmål om vedtaket.
      """
    ])
    try await letter.show()
    #expect(
      try letter.labels.dropFirst(2).prefix(3) == [
        "Ka yimid: Lama helin", "Taariikhda warqadda: Lama helin",
        "Jumlad taariikh leh: Lama helin",
      ])
    #expect(try !letter.labels.contains { $0.contains("Hubi tan") })
    try await letter.tap(.reviewYes)
    try await letter.wait(for: .redaction)
  }

  /// The date is not checked yet, so nothing calls the sentence a deadline (G3).
  @Test(arguments: AppLanguage.allCases)
  func dateSentenceIsNeverCalledDeadline(language: AppLanguage) async throws {
    let letter = try await LetterOnScreen([Self.clear], language: language)
    try await letter.show()
    let row = try #require(try letter.labels.first { $0.contains("Klagefristen") })
    #expect(row.hasPrefix(letter.text(.reviewLabelDateSentence)))
    let own = row.replacing("Klagefristen er 6 uker fra datoen på dette brevet.", with: "")
    for word in ["frist", "deadline", letter.text(.deadlineLabel)] {
      #expect(!own.localizedCaseInsensitiveContains(word), "\(own)")
      #expect(try !letter.labels.contains(word))
    }
  }

  /// A day that is not in the calendar was misread, and is not shown as a date.
  @Test func anImpossibleDateIsNotFound() async throws {
    let day = Found(value: DateComponents(year: 2026, month: 2, day: 31), isSure: true)
    let content = try await HostedView {
      TextReviewContent(
        readBack: ReadBack(sender: nil, letterDate: day, dateSentence: nil), isUnsent: true
      ) {}
    }
    #expect(content.elements.contains { $0.label == "Taariikhda warqadda: Lama helin" })
  }

  /// P73: after a send that was stopped or failed nobody can say that nothing has been sent.
  @Test func theStatusLineGoesWithTheFirstSend() async throws {
    let letter = try await LetterOnScreen()
    try letter.session.confirmText()
    let sending = Task { await letter.model.send() }
    let call = try await letter.calls.next()
    try letter.session.stop()
    call.answer(.failure(.cancelled))
    await sending.value
    letter.model.back(from: .redaction)
    #expect(try letter.session.step == .review)
    try await letter.show()
    #expect(try !letter.isShown(.reviewStatus))
    #expect(try letter.labels.first == "Si sax ah ma u akhrinnay?")
  }

  // MARK: Ways on and back

  @Test func yesLeadsToThePreview() async throws {
    let letter = try await LetterOnScreen()
    try await letter.show()
    let yes = try await letter.element(.reviewYes)
    yes.activate()
    yes.activate()
    try await letter.settled()
    #expect(letter.model.path == [.review, .redaction])
    #expect(letter.calls.count == 0)
  }

  /// Nothing of the old letter is left when the scanner opens.
  @Test func noOpensTheScannerWithoutPages() async throws {
    let letter = try await LetterOnScreen()
    try await letter.show()
    let no = try await letter.element(.reviewNo)
    no.activate()
    no.activate()
    #expect(try letter.session.step == .scanning)
    #expect(try letter.session.pages.isEmpty)
    #expect(try letter.session.document == nil)
    #expect(letter.model.counters.total(.retakes) == 1)
    #expect(letter.model.showsScanner)
  }

  /// P82: by the button and by VoiceOver's scrub, and every page is kept.
  @Test(arguments: [true, false])
  func backLeadsToThePages(isScrub: Bool) async throws {
    let letter = try await LetterOnScreen([Self.clear, "Side to"])
    try await letter.show()
    if isScrub {
      try await letter.scrub(.reviewHeading)
    } else {
      #expect(try letter.backAtTheTop.activate())
    }
    #expect(try letter.session.step == .pages)
    #expect(try letter.session.pages.count == 2)
    #expect(letter.model.counters.total(.retakes) == 0)
  }

  /// All pages with their photos, and it is not counted here (P94).
  @Test func theTextIsOneTapAway() async throws {
    let letter = try await LetterOnScreen([Self.clear, "Vedlegg\nSide to"])
    try await letter.show()
    try await letter.tap(.originalPill)
    try await HostedView.wait(for: "the text") {
      (try? letter.labels.contains("Qoraalka warqadda, bogga 1 ee 2")) == true
        && (try? letter.host.sheet?.isBeingPresented) == false
    }
    #expect(try letter.labels.contains("Sawirka bogga 1"))
    try letter.host.element("Bogga 2").activate()
    try await HostedView.wait(for: "page 2") {
      (try? letter.labels.contains("Vedlegg\nSide to")) == true
    }
    try await letter.tap(.fulltextClose)
    try await HostedView.wait(for: "it to close") { (try? letter.host.sheet) == nil }
    #expect(try letter.session.step == .review)
    #expect(letter.model.counters.total(.letterTextViewed) == 0)
  }

  @Test(arguments: [false, true])
  func nothingStaysWhenTheLetterEnds(isTextOpen: Bool) async throws {
    let letter = try await LetterOnScreen([Self.clear])
    try await letter.show()
    if isTextOpen {
      try await letter.tap(.originalPill)
      try await HostedView.wait(for: "the text") {
        (try? letter.host.sheet?.isBeingPresented) == false
      }
    }
    let host = try letter.host
    func isLetterRead() -> Bool {
      host.elements.contains { $0.label.contains("NAV") || $0.label.contains("Klage") }
    }
    #expect(isLetterRead())
    letter.model.endSession()
    try await Task.sleep(for: .milliseconds(1))
    var samples: [Bool] = []
    try await HostedView.wait(for: "the start screen") {
      samples.append(isLetterRead())
      return host.sheet == nil && host.navigation?.viewControllers.count == 1
        && host.navigation?.transitionCoordinator == nil
    }
    #expect(!samples.contains(true))
  }

  // MARK: Every size

  nonisolated static let readBack = ReadBack(
    sender: Found(value: "Nordre Follo kommune, NAV Nordre Follo", isSure: false),
    letterDate: Found(value: DateComponents(year: 2026, month: 12, day: 12), isSure: false),
    dateSentence: Found(
      value: "Klagefristen er 6 uker fra datoen på dette brevet.", isSure: false))

  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func everyLineHasItsPlace(size: DynamicTypeSize, language: AppLanguage) {
    checkEveryLine(size: size, language: language) {
      TextReviewContent(readBack: Self.readBack, isUnsent: true) {}
    }
  }

  /// On a small phone with the largest text, all of it in one scroll and inside the margins.
  @Test func theLargestTextOnASmallPhone() async throws {
    let letter = try await LetterOnScreen()
    try await letter.show(textSize: .accessibilityExtraExtraExtraLarge, on: .small)
    try expectOneAboveTheOther(letter, width: 375)
  }
}

extension HostedView.Screen {
  static let small = Self(size: CGSize(width: 375, height: 667), top: 20, bottom: 0)
}

/// The page is one column: nothing over something else, nothing outside the margins.
@MainActor func expectOneAboveTheOther(
  _ letter: LetterOnScreen, width: CGFloat, sourceLocation: SourceLocation = #_sourceLocation
) throws {
  let page = try letter.elements.filter { $0.label != letter.text(.navBack) || $0.frame.minY > 200 }
  #expect(page.count > 2, sourceLocation: sourceLocation)
  for element in page {
    let frame = element.frame
    #expect(
      frame.minX >= 19.5 && frame.maxX <= width - 19.5, "\(element.label): \(frame)",
      sourceLocation: sourceLocation)
  }
  let column = page.map(\.frame).sorted { $0.minY < $1.minY }
  for (upper, lower) in zip(column, column.dropFirst()) {
    #expect(upper.maxY <= lower.minY + 1, "\(upper) \(lower)", sourceLocation: sourceLocation)
  }
}

/// Nothing is cut, printed over something else or outside the margins, at 375 to 440 pt.
@available(iOS 18, *)
@MainActor func checkEveryLine(
  size: DynamicTypeSize, language: AppLanguage, sourceLocation: SourceLocation = #_sourceLocation,
  @ViewBuilder _ content: () -> some View
) {
  let content = content().dynamicTypeSize(size)
    .localized(by: LocalizationController(language: language))
  for screen in Letter.screens {
    let place: Comment = "\(screen) at \(size)"
    let lines = TextLines(width: screen - 40) { content }
    #expect(lines.boxes.count > 2, place, sourceLocation: sourceLocation)
    #expect(lines.overprints == [], place, sourceLocation: sourceLocation)
    #expect(
      lines.boxes.allSatisfy { $0.minX >= -1 && $0.maxX <= screen - 39 }, place,
      sourceLocation: sourceLocation)
    let cut = cutTexts(width: screen - 40) { content }
    #expect(!cut.isEmpty && !cut.contains(true), place, sourceLocation: sourceLocation)
  }
}

@available(iOS 18, *)
@MainActor private final class CutTexts { var cut: [Bool] = [] }

@available(iOS 18, *)
@MainActor func cutTexts(width: CGFloat, @ViewBuilder _ content: () -> some View) -> [Bool] {
  let texts = CutTexts()
  let renderer = ImageRenderer(
    content: content().frame(width: width)
      .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
        let _ = { texts.cut = layouts.map(\.layout.isTruncated) }()
        Color.clear
      })
  renderer.scale = 3
  renderer.render(rasterizationScale: 3) { _, _ in }
  return texts.cut
}

/// "This is what will be sent" (screens.md 2.7), in the app. What is shown is compared with the
/// body of the request that is sent, never with a value of the app's own.
@MainActor @Suite(.timeLimit(.minutes(2)))
struct RedactionPreviewTests {
  private static let chip = "Lambarka aqoonsiga waa la saaray"
  private static let panel = "Qoraalka warqadda, sidii aan u akhrinnay"
  /// Fails the checksum: it is removed because of its label.
  private nonisolated static let withID = RunningExample.letterWithoutID.replacing(
    "\n\nVedtak om dagpenger", with: "\nFødselsnummer: 010203 12345\n\nVedtak om dagpenger")

  /// At the preview, on the screen.
  private func preview(
    _ pages: [String] = [RunningExample.letterWithoutID], language: AppLanguage = .so,
    explainer: (any LetterExplaining)? = nil, textSize: UIContentSizeCategory = .large,
    on screen: HostedView.Screen = .iPhone17
  ) async throws -> LetterOnScreen {
    let letter = try await LetterOnScreen(pages, language: language, explainer: explainer)
    try letter.session.confirmText()
    try #require(try letter.session.step == .redaction)
    try await letter.show(textSize: textSize, on: screen)
    return letter
  }

  /// The lines the reader sees in the panel, from top to bottom.
  private func shownLines(_ letter: LetterOnScreen) throws -> [String] {
    let labels = try letter.labels
    let start = try #require(labels.firstIndex(of: letter.text(.originalHeading)))
    let end = try #require(labels.firstIndex(of: letter.text(.redactCta)))
    return labels[(start + 1)..<end].flatMap { $0.components(separatedBy: "\n") }
  }

  /// The lines of a body as the panel must have them: each that is not empty, the removal mark as
  /// the chip, and the marker of the next page as "Bogga 2". Any other marker is the letter's own.
  private func expectedLines(_ body: Data) throws -> [String] {
    var page = 1
    return try sentText(body).components(separatedBy: "\n")
      .filter { !$0.allSatisfy(\.isWhitespace) }
      .map { line in
        if line == "\u{2014} Page \(page + 1) \u{2014}" {
          page += 1
          return "Bogga \(page)"
        }
        return line.replacing("[ID number removed]", with: Self.chip)
      }
  }

  private func scalars(_ lines: [String]) -> [[UInt32]] {
    lines.map { $0.unicodeScalars.map(\.value) }
  }

  // MARK: Exactly what is sent

  private nonisolated static let oddLetter = """
    NAV «Dagpenger» "sitat" \\ skråstrek / <b>fet</b> &amp;
    A\u{30A} og Å, e\u{301} og é, «æøå» – tankestrek\u{2026}
    Beløp:\u{A0}1\u{202F}180 kr \u{1F600} 100 %
      Innrykk  med   mellomrom
    \u{2014} Page 9 \u{2014}
    """

  @Test(arguments: [
    [RunningExample.letterWithoutID], [withID], [withID, "Vedlegg til vedtaket", withID],
    [oddLetter + "\n\nVi har behandlet søknaden din om dagpenger."],
  ])
  func previewShowsExactlyWhatIsSent(pages: [String]) async throws {
    let letter = try await preview(pages)
    let shown = try shownLines(letter)
    #expect(letter.calls.count == 0)
    try await letter.tap(.redactCta)
    let body = try await letter.calls.next().input.letter.request.body
    #expect(try scalars(shown) == scalars(expectedLines(body)))
    #expect(!shown.isEmpty)
    #expect(letter.calls.count == 1)
    letter.end()
  }

  @Test(arguments: LetterFixtures.ids)
  func everyTestLetterIsShownAsItIsSent(id: String) async throws {
    let pages = try LetterFixtures.load(id).text
      .split(separator: /\n*— Page [0-9]+ —\n*/).map(String.init)
    let letter = try await preview(pages)
    let shown = try shownLines(letter)
    try await letter.tap(.redactCta)
    let body = try await letter.calls.next().input.letter.request.body
    #expect(try scalars(shown) == scalars(expectedLines(body)))
    letter.end()
  }

  /// Over a real connection, on this machine: the bytes that arrive are the text that was shown,
  /// and two presses are one request.
  @Test func theBytesThatArriveAreTheTextThatWasShown() async throws {
    let answer = try JSONEncoder().encode(RunningExample.explanation)
    let server = try await Loopback(answer: answer)
    let letter = try await preview([Self.withID], explainer: LiveExplainer(endpoint: server.url))
    let shown = try shownLines(letter)
    #expect(server.received == [])
    let send = try await letter.element(.redactCta)
    send.activate()
    send.activate()
    try await letter.wait(for: .finished)
    #expect(server.received.count == 1)
    let body = try #require(server.received.first)
    #expect(try scalars(shown) == scalars(expectedLines(body)))
    #expect(shown.contains("Fødselsnummer: \(Self.chip)"))
    #expect(!String(decoding: body, as: UTF8.self).contains("010203"))
    // No more comes later.
    try await Task.sleep(for: .milliseconds(300))
    #expect(server.received.count == 1)
  }

  private nonisolated static let sentence =
    "Vi har behandlet søknaden din om dagpenger og sender deg vedtaket i dette brevet."

  /// The system draws nothing of a text that is too high, and Send works all the same (P128). So
  /// each part of the letter is looked at, on the screen.
  @Test(
    .timeLimit(.minutes(5)),
    arguments: [
      Array(repeating: sentence, count: 480).joined(separator: "\n"),
      Array(repeating: sentence, count: 480).joined(separator: " "),
      Array(repeating: "Sak 7", count: 3_000).joined(separator: "\n"),
      "Fødselsnummer: 010203 12345\n"
        + Array(repeating: sentence, count: 300).joined(separator: "\n"),
    ])
  func allOfAVeryLongParagraphIsDrawn(page: String) async throws {
    let letter = try await preview([page], textSize: .accessibilityExtraExtraExtraLarge)
    let host = try letter.host
    // One element, whatever number of texts it is drawn in.
    let labels = try letter.labels
    let start = try #require(labels.firstIndex(of: Self.panel))
    #expect(labels[start + 2] == letter.text(.redactCta))
    #expect(
      scalars([labels[start + 1]]) == scalars([page.replacing("010203 12345", with: Self.chip)]))
    let text = try #require(try letter.elements.first { $0.label == labels[start + 1] }).frame
    #expect(text.height > 87_000)

    let scroll = try #require(host.page)
    let room = HostedView.Screen.iPhone17.room
    let top = scroll.contentOffset.y + text.minY - room.minY
    var gap = 0
    var widest = (rows: 0, at: 0)
    for step in 0..<Int(text.height / room.height) {
      scroll.contentOffset.y = top + CGFloat(step) * room.height
      for isInked in host.inkedRows(in: room.insetBy(dx: 40, dy: 0)) {
        gap = isInked ? 0 : gap + 1
        if gap > widest.rows { widest = (gap, step) }
      }
    }
    // Between two lines at this size there are fewer.
    #expect(widest.rows < 80, "\(widest) of \(text.height)")
    letter.end()
  }

  /// P23: the reader is told, right above the letter, and sees where it ends.
  @Test(arguments: [
    (1...11).map { "Side nummer \($0) i vedtaket om dagpenger til deg" },
    [String(repeating: "Vi har behandlet søknaden din om dagpenger.\n", count: 1000)],
  ])
  func truncatedLetterPreviewEndsWhereTheRequestEnds(pages: [String]) async throws {
    let letter = try await preview(pages)
    let labels = try letter.labels
    let note = try #require(labels.firstIndex(of: letter.text(.multipageSoftcap)))
    #expect(labels[note - 1] == letter.text(.redactReminderNone))
    #expect(labels[note + 1] == Self.panel)
    let shown = try shownLines(letter)
    try await letter.tap(.redactCta)
    let body = try await letter.calls.next().input.letter.request.body
    let sent = try expectedLines(body)
    #expect(scalars(shown) == scalars(sent))
    #expect(sent.count < pages.joined(separator: "\n").components(separatedBy: "\n").count + 10)
    #expect(try !sentText(body).contains("Side nummer 11"))
    letter.end()
  }

  /// Also for many pages: they are all sent.
  @Test func aLetterThatIsNotCutHasNoSuchNote() async throws {
    let letter = try await preview((1...7).map { "Side nummer \($0) i vedtaket om dagpenger" })
    #expect(try !letter.isShown(.multipageSoftcap))
    #expect(try shownLines(letter).last == "Side nummer 7 i vedtaket om dagpenger")
  }

  @Test func theTextIsReadFromTheBody() throws {
    let document = try RunningExample.document([Self.withID, Self.oddLetter])
    let request = LetterPipeline.prepare(document).request
    let text = try #require(request.sentText)
    #expect(try scalars([text]) == scalars([sentText(request.body)]))
    #expect(text.contains("[ID number removed]"))
  }

  // MARK: The order

  /// heading, count, Jump, what stays and what goes, reminder, letter, Send, Back (2.7).
  @Test func reminderInBothVariants() async throws {
    for (page, count) in [
      (Self.withID, "Waxaan saarnay 1 lambar aqoonsi."),
      (RunningExample.letterWithoutID, "Warqaddan kuma aannaan helin lambar aqoonsi."),
    ] {
      let letter = try await preview([page])
      let labels = try letter.labels
      #expect(
        labels.prefix(7) == [
          "Tan ayaa la diri doonaa.", count, "U bood badhanka Dir",
          "Taleefankaaga ku hadhaya: sawirka.", "La dirayo: qoraalka hoose.",
          "Magacyada, cinwaannada iyo lacagaha weli qoraalka ayay ku jiraan. "
            + "Akhri ka hor intaadan dirin.",
          Self.panel,
        ])
      #expect(labels.suffix(2) == ["U dir si loo sharxo", "Dib u noqo"])
      // From top to bottom, as it is read.
      let tops = try letter.elements.filter { labels.contains($0.label) }.map(\.frame.minY)
      #expect(tops.dropLast() == tops.dropLast().sorted()[...])
      let heading = try await letter.element(.redactHeading)
      #expect(heading.traits.contains(.header))
    }
  }

  @Test(arguments: AppLanguage.allCases)
  func theCountIsTheNumberOfChips(language: AppLanguage) async throws {
    let two = Self.withID.replacing(
      "Vedtak om dagpenger\n",
      with: "Vedtak om dagpenger\n\nGjelder også fødselsnummer 450607 10123.\n")
    for (page, count) in [(Self.withID, 1), (two, 2)] {
      let letter = try await preview([page], language: language)
      let line = try #require(try letter.labels.dropFirst().first)
      #expect(line == letter.text(.redactCountSome, count))
      let chips =
        try shownLines(letter).joined(separator: "\n")
        .components(separatedBy: letter.text(.redactChip)).count - 1
      #expect(chips == count)
    }
  }

  @Test func theSendButtonSaysWhatItDoes() async throws {
    let letter = try await preview()
    let send = try await letter.element(.redactCta)
    #expect(send.hint == "Wuxuu dirayaa qoraalka kore si loo sharxo")
    #expect(send.identifier == "redact.cta")
    #expect(send.traits.contains(.button))
  }

  // MARK: Jump

  @Test(arguments: [UIContentSizeCategory.large, .accessibilityExtraExtraExtraLarge])
  func jumpBringsSendOntoTheScreen(textSize: UIContentSizeCategory) async throws {
    let letter = try await preview([Self.withID, Self.withID], textSize: textSize)
    let room = HostedView.Screen.iPhone17.room
    #expect(try await letter.element(.redactCta).frame.minY > room.maxY)
    try await letter.tap(.redactJump)
    try await HostedView.wait(for: "Send on the screen") {
      guard let send = try? letter.elements.first(where: { $0.identifier == "redact.cta" }) else {
        return false
      }
      return room.contains(send.frame)
    }
    #expect(try letter.session.step == .redaction)
    #expect(letter.calls.count == 0)
    // Not past the end of the page.
    try await Task.sleep(for: .milliseconds(500))
    let back = try await letter.element(.redactBack)
    let send = try await letter.element(.redactCta)
    #expect(room.contains(send.frame))
    #expect(back.frame.maxY > room.maxY - 120)
  }

  @MainActor private final class Moves { var count = 0 }

  /// VoiceOver goes there too, or it would read on from Jump.
  @Test func jumpTakesVoiceOverToSend() async throws {
    let letter = try await LetterOnScreen()
    try letter.session.confirmText()
    let moves = Moves()
    try await letter.show {
      RootView(model: $0).environment(\.moveVoiceOver) { [moves] _ in moves.count += 1 }
    }
    #expect(moves.count == 0)
    try await letter.tap(.redactJump)
    #expect(moves.count == 1)
    #expect(letter.calls.count == 0)
  }

  /// P33, with the sizes iOS itself has at AX5.
  @Test(arguments: AppLanguage.allCases)
  func jumpIsOnTheFirstScreenAtTheLargestSize(language: AppLanguage) async throws {
    for pages in [[Self.withID], [RunningExample.letterWithoutID]] {
      let letter = try await preview(
        pages, language: language, textSize: .accessibilityExtraExtraExtraLarge)
      let top = try await letter.element(.redactJump).frame.minY
      #expect(top < 700, "\(top)")
    }
  }

  // MARK: One press, one send

  @Test func twoPressesAreOneSend() async throws {
    let letter = try await preview()
    let send = try await letter.element(.redactCta)
    send.activate()
    send.activate()
    let call = try await letter.calls.next()
    // A press that comes late, on the button that is still there behind Processing.
    send.activate()
    try await letter.settled()
    #expect(letter.model.path == [.review, .redaction, .processing])
    #expect(letter.calls.count == 1)
    call.answer(.failure(.service))
    try await letter.wait(for: .failed)
    send.activate()
    try await Task.sleep(for: .milliseconds(100))
    #expect(letter.calls.count == 1)
    letter.end()
  }

  /// Send is grey while the letter is anywhere else than here, as VoiceOver says too.
  @Test func sendIsOnlyThereForALetterThatWaits() async throws {
    let letter = try await LetterOnScreen()
    try letter.session.confirmText()
    // Without the other screens, so that nothing slides over it.
    let preview = try await HostedView { RedactionPreviewView(model: letter.model) }
    func isEnabled() -> Bool? {
      preview.elements.first { $0.identifier == "redact.cta" }
        .map { !$0.traits.contains(.notEnabled) }
    }
    #expect(isEnabled() == true)
    try preview.element(letter.text(.redactCta)).activate()
    let call = try await letter.calls.next()
    try await HostedView.wait(for: "a grey button") { isEnabled() == false }
    call.answer(.failure(.service))
    try await letter.wait(for: .failed)
    try await Task.sleep(for: .milliseconds(100))
    #expect(isEnabled() == false)
    try letter.session.backToLetter()
    try await HostedView.wait(for: "the button") { isEnabled() == true }
  }

  /// The failure is there before anything is drawn, and `send()` would take a second call for
  /// "Try again".
  @Test func twoPressesAreOneSendAlsoWhenItFailsAtOnce() async throws {
    let explainer = FailingAtOnce()
    let letter = try await preview(explainer: explainer)
    let send = try await letter.element(.redactCta)
    send.activate()
    send.activate()
    try await letter.wait(for: .failed)
    for _ in 0..<3 {
      send.activate()
      try await Task.sleep(for: .milliseconds(20))
    }
    try await letter.settled()
    #expect(explainer.bodies.withLock { $0.count } == 1)
    #expect(try letter.session.step == .failed)
  }

  /// Two presses in one turn, with a send that is over at once. The app's own always waits for the
  /// network, so this needs a send of the test's own.
  @Test func twoPressesInOneTurnAreOneSend() async throws {
    let press = SendPress()
    var sends = 0
    for _ in 0..<2 { press.once { sends += 1 } }
    #expect(press.isWaiting)
    try await HostedView.wait(for: "the send") { !press.isWaiting }
    try await Task.sleep(for: .milliseconds(50))
    #expect(sends == 1)
    press.once { sends += 1 }
    try await HostedView.wait(for: "the next send") { sends == 2 }
  }

  /// Greyed out from the first press, and back when the reader is.
  @Test func sendCanBePressedAgainAfterStop() async throws {
    let letter = try await preview()
    let send = try await letter.element(.redactCta)
    #expect(!send.traits.contains(.notEnabled))
    send.activate()
    let first = try await letter.calls.next()
    try letter.session.stop()
    try await letter.settled()
    try await HostedView.wait(for: "the button") {
      (try? letter.elements.first { $0.identifier == "redact.cta" })?.traits
        .contains(.notEnabled) == false
    }
    // Also while the stopped send has not ended.
    try await letter.tap(.redactCta)
    let second = try await letter.calls.next()
    #expect(second.input.letter.request.body == first.input.letter.request.body)
    first.answer(.failure(.cancelled))
    #expect(letter.calls.count == 2)
    try await letter.settled()
    #expect(try letter.session.step == .sending)
    letter.end()
    second.answer(.failure(.cancelled))
  }

  @Test func nothingIsSentWithoutAPress() async throws {
    let letter = try await preview()
    try await letter.tap(.redactJump)
    #expect(try letter.backAtTheTop.activate())
    try await letter.settled()
    try await letter.tap(.reviewYes)
    try await letter.settled()
    try await Task.sleep(for: .milliseconds(300))
    #expect(letter.calls.count == 0)
    #expect(try !letter.session.mayHaveBeenSent)
  }

  // MARK: Back

  @Test(arguments: ["top", "end", "scrub"])
  func backLeadsToTheReview(way: String) async throws {
    let letter = try await preview()
    switch way {
    case "top": #expect(try letter.backAtTheTop.activate())
    case "end": try await letter.tap(.redactBack)
    default: try await letter.scrub(.redactHeading)
    }
    try await letter.settled()
    #expect(letter.model.path == [.review])
    #expect(try letter.isShown(.reviewStatus))
  }

  @Test func nothingStaysWhenTheLetterEnds() async throws {
    let letter = try await preview()
    let host = try letter.host
    func isLetterRead() -> Bool { host.elements.contains { $0.label.contains("NAV") } }
    #expect(isLetterRead())
    letter.model.endSession()
    try await Task.sleep(for: .milliseconds(1))
    var samples: [Bool] = []
    try await HostedView.wait(for: "the start screen") {
      samples.append(isLetterRead())
      return host.navigation?.viewControllers.count == 1
        && host.navigation?.transitionCoordinator == nil
    }
    #expect(!samples.contains(true))
  }

  // MARK: Every size

  private struct Content: View {
    let text: String
    @AccessibilityFocusState private var isSendFocused: Bool

    var body: some View {
      RedactionPreviewContent(
        letter: .init(text: text, removedCount: 2, wasTruncated: true), canSend: true,
        isSendFocused: $isSendFocused, onJump: {}, onSend: {}, onBack: {})
    }
  }

  @available(iOS 18, *)
  @Test(arguments: DynamicTypeSize.allCases, AppLanguage.allCases)
  func everyLineHasItsPlace(size: DynamicTypeSize, language: AppLanguage) {
    checkEveryLine(size: size, language: language) {
      Content(text: RunningExample.letterWithTwoIDs)
    }
  }

  @Test func theLargestTextOnASmallPhone() async throws {
    let letter = try await preview(
      [Self.withID], textSize: .accessibilityExtraExtraExtraLarge, on: .small)
    try expectOneAboveTheOther(letter, width: 375)
  }
}

/// Gives every request the same answer, on this machine only, and keeps the bodies it got.
private final class Loopback: Sendable {
  let url: URL
  private let listener: NWListener
  private let bodies: OSAllocatedUnfairLock<[Data]>

  var received: [Data] { bodies.withLock { $0 } }

  init(answer: Data) async throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
    let listener = try NWListener(using: parameters)
    let bodies = OSAllocatedUnfairLock<[Data]>(initialState: [])
    listener.newConnectionHandler = { connection in
      connection.start(queue: .global())
      Self.receive(on: connection, after: Data()) { body in
        bodies.withLock { $0.append(body) }
        let head =
          "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
          + "Content-Length: \(answer.count)\r\nConnection: close\r\n\r\n"
        connection.send(
          content: Data(head.utf8) + answer, contentContext: .finalMessage,
          completion: .contentProcessed { _ in })
      }
    }
    let port = await withCheckedContinuation { continuation in
      listener.stateUpdateHandler = { state in
        switch state {
        case .ready: continuation.resume(returning: listener.port)
        case .failed: continuation.resume(returning: nil)
        default: return
        }
        listener.stateUpdateHandler = nil
      }
      listener.start(queue: .global())
    }
    self.listener = listener
    self.bodies = bodies
    let number = try #require(port).rawValue
    url = try #require(URL(string: "http://127.0.0.1:\(number)/v1/explain"))
  }

  deinit { listener.cancel() }

  /// Reads until the body is as long as its header says.
  private static func receive(
    on connection: NWConnection, after start: Data, body done: @escaping @Sendable (Data) -> Void
  ) {
    connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, _, error in
      guard let data, error == nil else { return connection.cancel() }
      let all = start + data
      if let end = all.firstRange(of: Data("\r\n\r\n".utf8)) {
        let head = String(decoding: all[..<end.lowerBound], as: UTF8.self)
        let length = head.firstMatch(of: /(?i)content-length: ([0-9]+)/).flatMap { Int($0.1) }
        let body = Data(all[end.upperBound...])
        if body.count >= length ?? 0 { return done(body) }
      }
      receive(on: connection, after: all, body: done)
    }
  }
}
