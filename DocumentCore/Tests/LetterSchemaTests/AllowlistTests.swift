import Foundation
import Testing

@testable import LetterSchema

func linkLetter(
  senderKey: SenderKey = .nav, type: LetterType = .vedtak, deadline: String? = "2026-12-20",
  confidence: Confidence = .high, needsHumanHelp: Bool = false,
  link: OfficialLink = OfficialLink(domain: nil, url: nil),
  reasons: [ConfidenceReason] = []
) -> LetterExplanation {
  LetterExplanation(
    schemaVersion: "1.0", sender: "S", senderKey: senderKey, senderSourceQuote: "S",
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
      senderKey: .skatteetaten,
      link: OfficialLink(domain: .altinnNo, url: "https://www.altinn.no/"))
    #expect(AllowlistGuard.apply(to: a) == a)
  }

  @Test func wrongSenderDropsLink() {
    let e = linkLetter(
      senderKey: .skatteetaten, link: OfficialLink(domain: .navNo, url: "https://www.nav.no/"))
    let g = AllowlistGuard.apply(to: e)
    #expect(g.officialLink == OfficialLink(domain: nil, url: nil))
    #expect(g.confidenceReasons == [.linkDropped])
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
      senderKey: .udi, link: OfficialLink(domain: .navNo, url: "https://www.nav.no/"),
      reasons: [.ocrNoisy, .linkDropped])
    #expect(AllowlistGuard.apply(to: e).confidenceReasons == [.ocrNoisy, .linkDropped])
  }
}
