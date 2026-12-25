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

  /// The names that prove `sender`, for a key that has a link (rule 6): the offices' own names and
  /// their forms. The same as `SENDER_NAMES` in the proxy's `postprocess.py`;
  /// `tools/tests/test_sender_names_parity.py` compares them.
  static func names(for sender: SenderKey) -> [String] {
    switch sender {
    case .nav: ["NAV", "NAVs", "NAV-kontoret", "Arbeids- og velferdsetaten"]
    case .skatteetaten:
      [
        "Skatteetaten", "Skattekontoret", "Skatteoppkreveren", "Skatteoppkrevaren",
        "Skatteklagenemnda", "Statens innkrevingssentral", "Statens innkrevjingssentral",
      ]
    case .udi: ["Utlendingsdirektoratet", "UDI", "Norwegian Directorate of Immigration"]
    case .helfo: ["Helfo", "Helseøkonomiforvaltningen"]
    case .politiet:
      [
        "Politiet", "Politidirektoratet", "politidistrikt", "politistasjon",
        "Politiets utlendingsenhet", "Utlendingsenheten",
      ]
    case .lanekassen: ["Lånekassen", "Lånekassa", "Statens lånekasse for utdanning"]
    case .husbanken: ["Husbanken"]
    case .kommune, .bank, .inkasso, .annet: []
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
  /// Drops the official link unless `domain` is permitted for `senderKey`, the proven name of
  /// the sender holds a name of that key, and `url` is exactly the canonical URL. Adds
  /// `linkDropped` once, only when a link was present and dropped. `explanation` must have
  /// passed `QuoteGuard`: a sender with a quote is then a proven one.
  public static func apply(to explanation: LetterExplanation) -> LetterExplanation {
    let link = explanation.officialLink
    if link.domain == nil && link.url == nil { return explanation }
    if let domain = link.domain, let url = link.url,
      Allowlist.permittedSenders(for: domain).contains(explanation.senderKey),
      let sender = explanation.sender, explanation.senderSourceQuote != nil,
      PrintedValues.holds(Allowlist.names(for: explanation.senderKey), in: sender),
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
