import Foundation

// docs/ai-pipeline.md section 6. The same table as the proxy's allowlist.json.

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

  /// The link the sender picker offers for `sender`; nil when the picker has none.
  public static func domain(for sender: SenderKey) -> DomainKey? {
    switch sender {
    case .nav: .navNo
    case .skatteetaten: .skatteetatenNo
    case .udi: .udiNo
    case .helfo: .helfoNo
    case .kommune, .lanekassen, .husbanken, .politiet, .bank, .inkasso, .annet: nil
    }
  }

  /// The phone number the sender picker offers for `sender`. None ships until the founder has
  /// approved phone numbers and each one is checked on the official site (Q18).
  public static func mainPhone(for sender: SenderKey) -> String? { nil }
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
    reasons.add(.linkDropped)
    return explanation.replacing(
      officialLink: .set(OfficialLink(domain: nil, url: nil)), confidenceReasons: .set(reasons))
  }
}
