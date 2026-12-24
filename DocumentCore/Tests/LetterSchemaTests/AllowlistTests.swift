import Foundation
import Testing

@testable import LetterSchema

func linkLetter(
  sender: String? = "NAV", senderKey: SenderKey = .nav, type: LetterType = .vedtak,
  deadline: String? = "2026-12-20",
  confidence: Confidence = .high, needsHumanHelp: Bool = false,
  link: OfficialLink = OfficialLink(domain: nil, url: nil),
  reasons: [ConfidenceReason] = []
) -> LetterExplanation {
  LetterExplanation(
    schemaVersion: "1.0", sender: sender, senderKey: senderKey, senderSourceQuote: sender,
    letterType: type, letterTypeSourceQuote: "T", letterDate: nil, letterDateSourceQuote: nil,
    summarySo: "so", summaryNbEasy: "nb", summaryEn: "en", deadline: deadline,
    deadlineSourceQuote: deadline == nil ? nil : "D",
    deadlineBasis: deadline == nil ? nil : .absolute,
    whatToDo: [], contact: Contact(phone: nil, email: nil, sourceQuote: nil), officialLink: link,
    confidence: confidence, confidenceReasons: reasons, uncertainFields: [],
    needsHumanHelp: needsHumanHelp, originalLanguageDetected: .nb)
}

@Suite struct AllowlistTests {
  @Test func everyKeyHasCanonicalURL() {
    let expected: [String: String] = [
      "nav.no": "https://www.nav.no/",
      "skatteetaten.no": "https://www.skatteetaten.no/",
      "udi.no": "https://www.udi.no/",
      "helfo.no": "https://www.helfo.no/",
      "helsenorge.no": "https://www.helsenorge.no/",
      "politiet.no": "https://www.politiet.no/",
      "lanekassen.no": "https://lanekassen.no/",
      "husbanken.no": "https://www.husbanken.no/",
      "altinn.no": "https://www.altinn.no/",
      "regjeringen.no": "https://www.regjeringen.no/",
    ]
    #expect(DomainKey.allCases.count == 10)
    for key in DomainKey.allCases {
      #expect(Allowlist.canonicalURL(for: key).absoluteString == expected[key.rawValue])
    }
    #expect(Set(DomainKey.allCases.map(\.rawValue)) == Set(expected.keys))
  }

  @Test func altinnPermittedForSkatteetaten() {
    #expect(Allowlist.permittedSenders(for: .altinnNo) == [.skatteetaten])
    #expect(Allowlist.permittedSenders(for: .helsenorgeNo) == [.helfo])
  }

  @Test func regjeringenPermittedForNone() {
    #expect(Allowlist.permittedSenders(for: .regjeringenNo).isEmpty)
  }

  @Test func matchingLinkKept() {
    let e = linkLetter(link: OfficialLink(domain: .navNo, url: "https://www.nav.no/"))
    #expect(AllowlistGuard.apply(to: e) == e)
    let a = linkLetter(
      sender: "Skatteetaten", senderKey: .skatteetaten,
      link: OfficialLink(domain: .altinnNo, url: "https://www.altinn.no/"))
    #expect(AllowlistGuard.apply(to: a) == a)
  }

  @Test func wrongSenderDropsLink() {
    let e = linkLetter(
      sender: "Skatteetaten", senderKey: .skatteetaten,
      link: OfficialLink(domain: .navNo, url: "https://www.nav.no/"))
    let g = AllowlistGuard.apply(to: e)
    #expect(g.officialLink == OfficialLink(domain: nil, url: nil))
    #expect(g.confidenceReasons == [.linkDropped])
    // Every other field is carried over.
    #expect(
      g == linkLetter(sender: "Skatteetaten", senderKey: .skatteetaten, reasons: [.linkDropped]))
  }

  @Test func nonCanonicalURLDropsLink() {
    for url in [
      "https://www.nav.no/dagpenger", "http://www.nav.no/", "https://nav.no/",
      "https://www.nav.no", "https://evil.example/",
    ] {
      let g = AllowlistGuard.apply(
        to: linkLetter(link: OfficialLink(domain: .navNo, url: url)))
      #expect(g.officialLink == OfficialLink(domain: nil, url: nil))
      #expect(g.confidenceReasons == [.linkDropped])
    }
  }

  @Test func inconsistentPairsDropLink() {
    for link in [
      OfficialLink(domain: nil, url: "https://www.nav.no/"),
      OfficialLink(domain: .navNo, url: nil),
    ] {
      let g = AllowlistGuard.apply(to: linkLetter(link: link))
      #expect(g.officialLink == OfficialLink(domain: nil, url: nil))
      #expect(g.confidenceReasons == [.linkDropped])
    }
  }

  @Test func noLinkChangesNothing() {
    let e = linkLetter()
    #expect(AllowlistGuard.apply(to: e) == e)
  }

  @Test func keylessSendersDropAnyLink() {
    for s in [SenderKey.kommune, .bank, .inkasso, .annet] {
      let g = AllowlistGuard.apply(
        to: linkLetter(
          senderKey: s, link: OfficialLink(domain: .navNo, url: "https://www.nav.no/")))
      #expect(g.officialLink == OfficialLink(domain: nil, url: nil))
    }
  }

  @Test func linkDroppedAddedOnce() {
    let e = linkLetter(
      sender: "UDI", senderKey: .udi,
      link: OfficialLink(domain: .navNo, url: "https://www.nav.no/"),
      reasons: [.ocrNoisy, .linkDropped])
    #expect(AllowlistGuard.apply(to: e).confidenceReasons == [.ocrNoisy, .linkDropped])
  }

  @Test func reasonsStayAtEight() {
    let e = linkLetter(
      sender: "UDI", senderKey: .udi,
      link: OfficialLink(domain: .navNo, url: "https://www.nav.no/"),
      reasons: [
        .ocrNoisy, .textTooShort, .noSender, .senderUnclear, .noLetterDate,
        .conflictingDates, .noContact, .quoteNotFound,
      ])
    #expect(
      AllowlistGuard.apply(to: e).confidenceReasons == [
        .ocrNoisy, .textTooShort, .noSender, .senderUnclear, .noLetterDate,
        .noContact, .quoteNotFound, .linkDropped,
      ])
  }

  /// The app and the proxy ship the same table (pipeline 6, rule 4).
  @Test func allowlistMatchesProxy() throws {
    struct Entry: Decodable {
      let url: String?
      let senders: [String]
    }
    let file = try #require(
      Bundle.module.url(
        forResource: "allowlist", withExtension: "json", subdirectory: "Contract"))
    let proxy = try JSONDecoder().decode([String: Entry].self, from: Data(contentsOf: file))

    let linked = proxy.filter { $0.value.url != nil }
    #expect(Set(linked.keys) == Set(DomainKey.allCases.map(\.rawValue)))
    for key in DomainKey.allCases {
      let entry = try #require(linked[key.rawValue], "\(key.rawValue)")
      #expect(entry.url == Allowlist.canonicalURL(for: key).absoluteString)
      #expect(
        entry.senders.sorted() == Allowlist.permittedSenders(for: key).map(\.rawValue).sorted(),
        "\(key.rawValue)")
    }

    // Senders the proxy lists without a link: the app must offer none for them either.
    let unlinked = proxy.filter { $0.value.url == nil }
    #expect(Set(unlinked.keys) == ["kommune", "bank", "inkasso", "annet"])
    for (name, entry) in unlinked {
      #expect(entry.senders == [name])
      let sender = try #require(SenderKey(rawValue: name))
      let offered = DomainKey.allCases.filter {
        Allowlist.permittedSenders(for: $0).contains(sender)
      }
      #expect(offered.isEmpty, "\(name)")
      #expect(Allowlist.domain(for: sender) == nil, "\(name)")
    }
  }

  /// The senders pipeline 6 marks "In sender picker", each with its own link; no phone
  /// number is shipped (Q18).
  @Test func pickerOffersFourLinksAndNoPhone() {
    let links = SenderKey.allCases.compactMap { sender in
      Allowlist.domain(for: sender).map { (sender, $0) }
    }
    #expect(
      Dictionary(uniqueKeysWithValues: links)
        == [.nav: .navNo, .skatteetaten: .skatteetatenNo, .udi: .udiNo, .helfo: .helfoNo])
    #expect(links.allSatisfy { Allowlist.permittedSenders(for: $0.1).contains($0.0) })
    #expect(SenderKey.allCases.allSatisfy { Allowlist.mainPhone(for: $0) == nil })
  }
}
