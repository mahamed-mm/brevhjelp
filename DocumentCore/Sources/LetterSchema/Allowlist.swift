import Foundation

// docs/ai-pipeline.md section 6. Canonical URLs and permitted senders only;
// phone numbers are not shipped in Phase 8 (Q18, sender picker in Phase 10).

public enum Allowlist {
  public static func canonicalURL(for key: DomainKey) -> URL {
    switch key {
    case .navNo: URL(string: "https://www.nav.no/")!
    case .skatteetatenNo: URL(string: "https://www.skatteetaten.no/")!
    case .udiNo: URL(string: "https://www.udi.no/")!
    case .helfoNo: URL(string: "https://www.helfo.no/")!
    case .helsenorgeNo: URL(string: "https://www.helsenorge.no/")!
    case .politietNo: URL(string: "https://www.politiet.no/")!
    case .lanekassenNo: URL(string: "https://lanekassen.no/")!
    case .husbankenNo: URL(string: "https://www.husbanken.no/")!
    case .altinnNo: URL(string: "https://www.altinn.no/")!
    case .regjeringenNo: URL(string: "https://www.regjeringen.no/")!
    }
  }

  public static func permittedSenders(for key: DomainKey) -> Set<SenderKey> {
    switch key {
    case .navNo: [.nav]
    case .skatteetatenNo: [.skatteetaten]
    case .udiNo: [.udi]
    case .helfoNo: [.helfo]
    case .helsenorgeNo: [.helfo]
    case .politietNo: [.politiet]
    case .lanekassenNo: [.lanekassen]
    case .husbankenNo: [.husbanken]
    case .altinnNo: [.skatteetaten]
    case .regjeringenNo: []
    }
  }
}

public enum AllowlistGuard {
  /// Drops the official link unless `domain` is permitted for `senderKey` and
  /// `url` is exactly the canonical URL. Adds `linkDropped` once, only when a
  /// link was present and dropped.
  public static func apply(to explanation: LetterExplanation) -> LetterExplanation {
    let link = explanation.officialLink
    if link.domain == nil && link.url == nil { return explanation }
    if let domain = link.domain, let url = link.url,
      Allowlist.permittedSenders(for: domain).contains(explanation.senderKey),
      url == Allowlist.canonicalURL(for: domain).absoluteString
    {
      return explanation
    }
    var reasons = explanation.confidenceReasons
    if !reasons.contains(.linkDropped) { reasons.append(.linkDropped) }
    let e = explanation
    return LetterExplanation(
      schemaVersion: e.schemaVersion, sender: e.sender, senderKey: e.senderKey,
      senderSourceQuote: e.senderSourceQuote, letterType: e.letterType,
      letterTypeSourceQuote: e.letterTypeSourceQuote, letterDate: e.letterDate,
      letterDateSourceQuote: e.letterDateSourceQuote, summarySo: e.summarySo,
      summaryNbEasy: e.summaryNbEasy, summaryEn: e.summaryEn, deadline: e.deadline,
      deadlineSourceQuote: e.deadlineSourceQuote, deadlineBasis: e.deadlineBasis,
      whatToDo: e.whatToDo, contact: e.contact,
      officialLink: OfficialLink(domain: nil, url: nil), confidence: e.confidence,
      confidenceReasons: reasons, uncertainFields: e.uncertainFields,
      needsHumanHelp: e.needsHumanHelp, originalLanguageDetected: e.originalLanguageDetected)
  }
}
