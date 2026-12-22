import LetterSchema
import Redaction
import SwiftUI
import Testing
import UIKit

@testable import Brevhjelp
@testable import PrivacyUI

/// The components that show what a letter says, and the ways to reach its sender.
@MainActor
struct LetterComponentTests {
  private static let quote = RunningExample.explanation.deadlineSourceQuote!
  private static let dateLine = RunningExample.explanation.letterDateSourceQuote!
  private static let phoneSentence = RunningExample.explanation.contact.sourceQuote!

  /// "nb" for "nb-Latn-NO", in the order they are heard.
  private func languages(_ element: HostedView.Element) -> [String] {
    element.spokenLanguages.map { String($0.prefix(2)) }
  }

  // MARK: Phone numbers

  @Test(arguments: [
    ("12 34 56 78", "tel:12345678"), ("+47 12 34 56 78", "tel:+4712345678"),
    ("(12) 34-56-78", "tel:12345678"), ("*21*12345678#", nil), ("12 34", nil), ("ring oss", nil),
  ])
  func telURL(printed: String, expected: String?) {
    #expect(PhoneLink.url(for: printed)?.absoluteString == expected)
  }

  /// A person must never call another number than the one they see in the letter.
  @Test(arguments: [
    ("800 80 000", "tel:80080000"), ("02800", "tel:02800"), (" 12 34 56 78 ", "tel:12345678"),
    ("12\u{A0}34\u{A0}56\u{A0}78", "tel:12345678"), ("(+47) 12 34 56 78", "tel:+4712345678"),
    ("+471234567890", "tel:+471234567890"), ("1234567890123", nil), ("++4712345678", nil),
    ("12 34 +56 78", nil), ("+", nil), ("", nil), ("12 34 56 78, 87 65 43 21", nil),
    ("12 34 56 78 / 79", nil), ("12 34 56 78 tast 1", nil), ("12345678;ext=1", nil),
    ("12345678,,1", nil), ("12.12.2026", nil), ("١٢٣٤٥٦٧٨", nil), ("１２３４５６７８", nil),
  ])
  func onlyAPlainNumberCanBeCalled(printed: String, expected: String?) {
    #expect(PhoneLink.url(for: printed)?.absoluteString == expected)
  }

  // MARK: Deadline

  @Test func bannerIsOneElement() async throws {
    let anchored = try await HostedView(language: .en) {
      DeadlineBanner(
        .found(date: "23 January 2027", quote: Self.quote, anchorQuote: Self.dateLine))
    }.onlyElement()
    #expect(
      anchored.label == """
        Deadline, 23 January 2027. From the letter: Klagefristen er 6 uker fra datoen på dette \
        brevet. The letter's date: Dato: 12.12.2026
        """)
    #expect(languages(anchored) == ["en", "nb", "en", "nb"])
    #expect(!anchored.traits.contains(.button))

    let absolute = try await HostedView {
      DeadlineBanner(.found(date: "Janaayo 23, 2027", quote: Self.quote, anchorQuote: nil))
    }.onlyElement()
    #expect(
      absolute.label == """
        Waqtiga kama dambaysta ah, Janaayo 23, 2027. Warqadda waxaa ku qoran: \
        Klagefristen er 6 uker fra datoen på dette brevet.
        """)
    #expect(languages(absolute) == ["so", "nb"])
  }

  @Test func bannerWithoutADateIsOneElement() async throws {
    let none = try await HostedView(language: .en) { DeadlineBanner(.notFound) }.onlyElement()
    #expect(none.label == "Deadline. We did not find a deadline in this letter. Check the letter.")
    let uncertain = try await HostedView(language: .en) {
      DeadlineBanner(.uncertain(sender: "NAV"))
    }.onlyElement()
    #expect(
      uncertain.label == """
        Deadline. We could not find a deadline sentence. Letters like this often have one. \
        Check the letter or ask NAV.
        """)
  }

  /// 6.8: "If the component cannot show the quote, it must render the not-found state instead."
  @Test(arguments: [
    DeadlineBanner.State.found(date: "23 January 2027", quote: "", anchorQuote: nil),
    .found(date: "23 January 2027", quote: " \n\t", anchorQuote: nil),
    .found(date: "23 January 2027", quote: "\u{200B}\u{A0}", anchorQuote: nil),
    .found(date: "23 January 2027", quote: "«».", anchorQuote: nil),
    .found(date: "23 January 2027", quote: "", anchorQuote: "Dato: 12.12.2026"),
    .found(date: "23 January 2027", quote: "Klagefristen er 6 uker.", anchorQuote: ""),
    .found(date: "23 January 2027", quote: "Klagefristen er 6 uker.", anchorQuote: " "),
    .found(date: " ", quote: "Klagefristen er 6 uker.", anchorQuote: nil),
  ])
  func aDateIsNeverShownWithoutItsQuote(state: DeadlineBanner.State) async throws {
    let banner = try await HostedView(language: .en) { DeadlineBanner(state) }
    #expect(
      try banner.onlyElement().label
        == "Deadline. We did not find a deadline in this letter. Check the letter.")
    // The picture too, not only what is heard.
    let notFound = try await HostedView(language: .en) { DeadlineBanner(.notFound) }
    #expect(banner.picture == notFound.picture)
  }

  // MARK: Quotes

  @Test func quotesAreNorwegianLTR() async throws {
    let block = try await HostedView {
      SourceQuote(Self.dateLine, label: "Warqadda waxaa ku qoran:", form: .standalone)
    }.onlyElement()
    #expect(block.label == "Warqadda waxaa ku qoran: Dato: 12.12.2026")
    #expect(languages(block) == ["so", "nb"])

    // In a right-to-left app the block turns and the letter's own words do not.
    func words(_ direction: LayoutDirection) throws -> [CGRect] {
      try rowsOfWords(width: 318) {
        SourceQuote(Self.dateLine, label: "Warqadda waxaa ku qoran:", form: .standalone)
          .environment(\.layoutDirection, direction)
      }
    }
    let (ltr, rtl) = (try words(.leftToRight), try words(.rightToLeft))
    #expect(ltr.count == 2 && rtl.count == 2)
    #expect(ltr.allSatisfy { $0.minX < 30 })
    #expect(try #require(rtl.first).maxX > 290)
    #expect(try #require(rtl.last).minX < 20)
  }

  /// The boxes around the lines of words, from the top. The rule and the border at the edges are
  /// lower than words.
  private func rowsOfWords(
    width: CGFloat, @ViewBuilder _ content: () -> some View
  ) throws -> [CGRect] {
    let renderer = ImageRenderer(
      content: content().frame(width: width)
        .localized(by: LocalizationController(language: .so)))
    let image = try #require(renderer.cgImage)
    let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
    var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
    pixels.withUnsafeMutableBytes { bytes in
      CGContext(
        data: bytes.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
        bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(image, in: bounds)
    }
    var rows: [CGRect] = []
    for y in 0..<image.height {
      let dark = (4..<image.width - 4).filter { x in
        let pixel = (y * image.width + x) * 4
        return pixels[pixel + 3] > 200 && (0..<3).allSatisfy { pixels[pixel + $0] < 130 }
      }
      guard let first = dark.first, let last = dark.last else { continue }
      let row = CGRect(x: first, y: y, width: last - first, height: 1)
      if let above = rows.last, above.maxY == row.minY {
        rows[rows.count - 1] = above.union(row)
      } else {
        rows.append(row)
      }
    }
    return rows.filter { $0.height > 10 }
  }

  /// "…" can hide a date, a number or what a sentence is. Where a component gets too little
  /// height it takes what it needs.
  @available(iOS 18, *)
  @Test(arguments: [DynamicTypeSize.large, .accessibility5], [nil, 80] as [CGFloat?])
  func nothingIsCut(textSize: DynamicTypeSize, height: CGFloat?) throws {
    func cutTexts(@ViewBuilder _ content: () -> some View) throws -> [Bool] {
      let shown = ShownLayouts()
      let renderer = ImageRenderer(
        content: content()
          .frame(width: 362, height: height)
          .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
            let _ = shown.store(layouts.map(\.layout))
            Color.clear
          }
          .dynamicTypeSize(textSize)
          .localized(by: LocalizationController(language: .so)))
      _ = try #require(renderer.cgImage)
      return shown.layouts.map(\.isTruncated)
    }
    // The check itself: this one is cut.
    #expect(try cutTexts { Text(verbatim: Self.quote).lineLimit(1) } == [true])

    let quotes = Card(header: nil, symbol: nil) {
      SourceQuote(Self.quote, label: "Warqadda waxaa ku qoran:", form: .standalone)
      SourceQuote(Self.dateLine, label: "Warqadda waxaa ku qoran:", form: .compact)
    }
    let banners = [
      DeadlineBanner(
        .found(date: "23. januar 2027", quote: Self.quote, anchorQuote: Self.dateLine)),
      DeadlineBanner(.notFound), DeadlineBanner(.uncertain(sender: "NAV")),
    ]
    let rows = [
      ReadBackRow(
        label: "Taariikhda warqadda", value: Self.quote, isUncertain: true, isLetterText: true),
      ReadBackRow(
        label: "Taariikhda warqadda", value: nil, isUncertain: false, isLetterText: false),
    ]
    let components: [(String, AnyView)] =
      [
        ("quotes", AnyView(quotes)),
        ("contact", AnyView(ContactBlock(found(), isPrimary: true))),
        ("no contact", AnyView(ContactBlock(.notFound(sender: "NAV"), isPrimary: false))),
        ("link", AnyView(LinkRow(domain: .skatteetatenNo, isPrimary: false))),
        ("pill", AnyView(LetterTextPill {})),
        ("letter", AnyView(letter(RunningExample.letterWithTwoIDs))),
      ] + banners.enumerated().map { ("banner \($0)", AnyView($1)) }
      + rows.enumerated().map { ("row \($0)", AnyView($1)) }
    for (name, component) in components {
      let cut = try cutTexts { component }
      #expect(!cut.isEmpty && !cut.contains(true), "\(name): \(cut)")
    }
  }

  // MARK: Letter text

  private func letter(_ text: String) -> some View {
    LetterText(
      text: text, chipLabel: "ID number removed",
      pageLabel: { LocalizationController(language: .so).text(.pageMarker, "\($0)") })
  }

  @Test func chipIsPartOfItsParagraph() async throws {
    let panel = try await HostedView { letter(RunningExample.letterWithTwoIDs) }
    let paragraph = try panel.element(
      """
      Vedtaket gjelder deg, fødselsnummer ID number removed, og barnet ditt, fødselsnummer \
      ID number removed.
      """)
    #expect(languages(paragraph) == ["nb", "so", "nb", "so", "nb"])
    #expect(!panel.elements.contains { $0.label == "ID number removed" })
    #expect(!panel.elements.contains { $0.label.contains(RedactedText.token) })
  }

  /// Every word of the letter is there, once, in order, and nothing else is.
  @Test func letterTextIsTheLetter() async throws {
    let text = RunningExample.letter
    let panel = try await HostedView { letter(text) }
    let heading = try #require(panel.elements.first)
    #expect(heading.label == "Qoraalka warqadda, sidii aan u akhrinnay")
    #expect(heading.traits.contains(.header))
    #expect(languages(heading) == ["so"])
    let paragraphs = panel.elements.dropFirst()
    #expect(
      paragraphs.map(\.label)
        == text.replacing(RedactedText.token, with: "ID number removed")
        .components(separatedBy: "\n\n"))
    #expect(paragraphs.allSatisfy { languages($0).first == "nb" })
    #expect(paragraphs.allSatisfy { !$0.traits.contains(.header) })
  }

  @Test func pagesAreMarkedInTheAppsLanguage() async throws {
    let text = "NAV\n— Page 2 —\nSide to\nmer\n\nHilsen\n— Page 3 —\nVedlegg"
    let panel = try await HostedView { letter(text) }
    #expect(
      panel.elements.dropFirst().map(\.label) == [
        "NAV", "Bogga 2", "Side to\nmer", "Hilsen", "Bogga 3", "Vedlegg",
      ])
    #expect(try languages(panel.element("Bogga 2")) == ["so"])
  }

  /// Only our own mark is one: the next page's number, alone on its line.
  @Test func aLineOfTheLetterIsNotAPageMark() async throws {
    let text = "- Page 2 -\n— Page 3 —\n— Page 2 — av 4\n— Page 1 —"
    let panel = try await HostedView { letter(text) }
    #expect(panel.elements.dropFirst().map(\.label) == [text])
  }

  @Test func letterTextRunsLeftToRight() throws {
    let rows = try rowsOfWords(width: 350) {
      letter("Hodan\nOslo\nNr. \(RedactedText.token)")
        .environment(\.layoutDirection, .rightToLeft)
    }
    // The heading follows the app, the letter does not.
    #expect(rows.count >= 4)
    #expect(try #require(rows.first).maxX > 310)
    #expect(rows.suffix(3).allSatisfy { $0.minX < 30 })
  }

  @Test func letterTextPillOpensTheLetter() async throws {
    var taps = 0
    let pill = try await HostedView { LetterTextPill { taps += 1 } }.onlyElement()
    #expect(pill.label == "Qoraalka warqadda")
    #expect(pill.hint == "Wuxuu furayaa qoraalka warqadda")
    #expect(pill.traits.contains(.button))
    #expect(pill.frame.height >= 56)
    pill.activate()
    #expect(taps == 1)
  }

  // MARK: Rows and badges

  /// The row or block that holds a badge says it.
  @Test func badgeIsNotAStop() async throws {
    let shown = try await HostedView {
      VStack {
        ConfidenceBadge(.checkThis)
        ConfidenceBadge(.notSure)
        Text(verbatim: "NAV")
      }
    }
    #expect(shown.elements.map(\.label) == ["NAV"])
  }

  @Test func readBackRowIsOneElement() async throws {
    func row(
      _ label: L10nKey, _ value: String?, isUncertain: Bool = false, isLetterText: Bool = false
    ) async throws -> HostedView.Element {
      try await HostedView(language: .en) {
        ReadBackRow(
          label: LocalizationController(language: .en).text(label), value: value,
          isUncertain: isUncertain, isLetterText: isLetterText)
      }.onlyElement()
    }
    let sender = try await row(.reviewLabelSender, "NAV")
    #expect(sender.label == "From: NAV")
    #expect(languages(sender) == ["en"])
    #expect(
      try await row(.reviewLabelDate, "12 December 2026", isUncertain: true).label
        == "Letter date: 12 December 2026. Check this")
    // A sentence of the letter is a quote, and is heard as one.
    let sentence = try await row(.reviewLabelDateSentence, Self.quote, isLetterText: true)
    #expect(
      sentence.label
        == "A sentence with a date. From the letter: Klagefristen er 6 uker fra datoen på dette brevet."
    )
    #expect(languages(sentence) == ["en", "nb"])
    let unsure = try await row(
      .reviewLabelDateSentence, Self.dateLine, isUncertain: true, isLetterText: true)
    #expect(
      unsure.label
        == "A sentence with a date. From the letter: Dato: 12.12.2026. Check this")
    #expect(languages(unsure) == ["en", "nb", "en"])
  }

  /// Not finding something is not a mistake to check (screens.md 2.6).
  @Test(arguments: [nil, "", " \n"], [true, false])
  func aValueThatWasNotFoundSaysSo(value: String?, isLetterText: Bool) async throws {
    let row = try await HostedView(language: .en) {
      ReadBackRow(label: "From", value: value, isUncertain: true, isLetterText: isLetterText)
    }.onlyElement()
    #expect(row.label == "From: Not found")
  }

  // MARK: Contact

  private func found(
    sender: String? = "NAV", phone: String = "12 34 56 78", tel: String = "tel:12345678",
    quote: String = phoneSentence, isUncertain: Bool = false
  ) -> ContactBlock.State {
    .found(
      sender: sender, phone: phone, tel: URL(string: tel)!, quote: quote, isUncertain: isUncertain)
  }

  @Test(arguments: [true, false])
  func contactBlockCallsTheNumberInTheLetter(isPrimary: Bool) async throws {
    var opened: [URL] = []
    let block = try await HostedView(language: .en) {
      ContactBlock(found(), isPrimary: isPrimary)
        .environment(
          \.openURL,
          OpenURLAction { url in
            opened.append(url)
            return .handled
          })
    }
    #expect(
      block.elements.map(\.label) == [
        "Contact NAV", "Call 12 34 56 78", "From the letter: \(Self.phoneSentence)",
      ])
    #expect(block.elements.map { $0.traits.contains(.header) } == [true, false, false])
    #expect(block.elements.map { $0.traits.contains(.button) } == [false, true, false])
    #expect(try languages(#require(block.elements.last)) == ["en", "nb"])
    let call = try block.element("Call 12 34 56 78")
    #expect(call.value == "")
    #expect(call.frame.height >= 56)
    #expect(opened.isEmpty)
    call.activate()
    #expect(opened.map(\.absoluteString) == ["tel:12345678"])
  }

  @Test func contactBlockSaysThatTheNumberIsUnsure() async throws {
    let block = try await HostedView(language: .en) {
      ContactBlock(found(sender: nil, isUncertain: true), isPrimary: false)
    }
    #expect(block.elements.count == 2)
    #expect(try block.element("Call 12 34 56 78").value == "Check this")
  }

  /// No number, no button. A number comes from its own sentence, and what is called is what is
  /// printed, or it is not shown at all.
  @Test func contactBlockWithoutANumberHasNoButton() async throws {
    let sentence = """
      We did not find a phone number in this letter. It is usually printed at the top of the \
      letter.
      """
    let states: [ContactBlock.State] = [
      .notFound(sender: "NAV"), found(quote: ""), found(quote: " \n"), found(phone: ""),
      found(tel: "tel:87654321"), found(tel: "https://www.nav.no/"),
      found(phone: "*21*12345678#", tel: "tel:*21*12345678%23"),
    ]
    for state in states {
      let block = try await HostedView(language: .en) { ContactBlock(state, isPrimary: true) }
      #expect(block.elements.map(\.label) == ["Contact NAV", sentence])
      #expect(block.elements.allSatisfy { !$0.traits.contains(.button) })
    }
    let unknown = try await HostedView(language: .en) {
      ContactBlock(.notFound(sender: nil), isPrimary: true)
    }
    #expect(try unknown.onlyElement().label == sentence)
  }

  // MARK: Official link

  /// The page opens from the shipped list, whatever the letter or the answer says.
  @Test(arguments: DomainKey.allCases)
  func safariViewOpensTheListedAddress(domain: DomainKey) {
    #expect(SafariView(domain: domain).url == Allowlist.canonicalURL(for: domain))
  }

  @Test(arguments: [true, false])
  func linkRowOpensItsOwnDomain(isPrimary: Bool) async throws {
    var opened: [DomainKey] = []
    let page: @MainActor @Sendable (DomainKey) -> AnyView = { domain in
      AnyView(Text(verbatim: "page").onAppear { opened.append(domain) })
    }
    let row = try await HostedView(language: .en) {
      LinkRow(domain: .skatteetatenNo, isPrimary: isPrimary).environment(\.officialPage, page)
    }
    let link = try row.onlyElement()
    #expect(link.label == "Open skatteetaten.no")
    #expect(link.hint == "Opens in the browser. Your letter is not sent.")
    #expect(link.traits.contains(.link))
    #expect(!link.traits.contains(.button))
    #expect(link.frame.height >= 56)
    #expect(opened.isEmpty)
    link.activate()
    try await HostedView.wait(for: "the page") { !opened.isEmpty }
    #expect(opened == [.skatteetatenNo])
  }

  // MARK: No copying (P57)

  @Test func nothingCanBeCopied() async throws {
    let shown = try await HostedView {
      ScrollView {
        SourceQuote(Self.quote, label: "Warqadda", form: .compact)
        DeadlineBanner(.found(date: "23.01.2027", quote: Self.quote, anchorQuote: Self.dateLine))
        letter(RunningExample.letter)
        ReadBackRow(label: "Ka yimid", value: "NAV", isUncertain: false, isLetterText: false)
        ContactBlock(found(), isPrimary: false)
        LinkRow(domain: .navNo, isPrimary: false)
      }
    }
    let names = shown.interactions.map { String(describing: type(of: $0)) }
    #expect(names.filter { $0.contains("Menu") || $0.contains("Selection") } == [])
    #expect(names.filter { $0.contains("TextInteraction") } == [])
    let copyable = try await HostedView {
      Text(verbatim: "NAV").contextMenu { Button("Copy") {} }
    }
    #expect(copyable.interactions.contains { $0 is UIContextMenuInteraction })
  }
}

@available(iOS 18, *)
private final class ShownLayouts {
  private(set) var layouts: [Text.Layout] = []
  func store(_ layouts: [Text.Layout]) { self.layouts = layouts }
}
