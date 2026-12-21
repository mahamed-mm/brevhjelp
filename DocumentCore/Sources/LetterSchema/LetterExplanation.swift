import Foundation

// Schema 1.0 — docs/ai-pipeline.md section 4.1 is the single source of truth.
//
// Decoding fails closed: an unknown enum raw value or a missing key is an
// error. Keys the schema marks "required but nullable" are decoded with
// `decode(T?.self, ...)`, which throws when the key is absent and accepts an
// explicit `null`; synthesized Codable would silently default them to nil.

public enum SenderKey: String, Codable, Sendable, Equatable, CaseIterable {
  case nav
  case skatteetaten
  case udi
  case helfo
  case kommune
  case lanekassen
  case husbanken
  case politiet
  case bank
  case inkasso
  case annet
}

public enum LetterType: String, Codable, Sendable, Equatable, CaseIterable {
  case vedtak
  case varsel
  case krav
  case informasjon
  case innkalling
  case annet
}

public enum DeadlineBasis: String, Codable, Sendable, Equatable, CaseIterable {
  case absolute
  case relativeAnchored = "relative_anchored"
  case relativeUnanchored = "relative_unanchored"
}

public enum Confidence: String, Codable, Sendable, Equatable, CaseIterable {
  case high
  case medium
  case low
}

public enum ConfidenceReason: String, Codable, Sendable, Equatable, CaseIterable {
  case ocrNoisy = "ocr_noisy"
  case textTooShort = "text_too_short"
  case noSender = "no_sender"
  case senderUnclear = "sender_unclear"
  case letterTypeUnclear = "letter_type_unclear"
  case noLetterDate = "no_letter_date"
  case noDeadlineFound = "no_deadline_found"
  case relativeDateWithoutAnchor = "relative_date_without_anchor"
  case conflictingDates = "conflicting_dates"
  case noContact = "no_contact"
  case languageUnsupported = "language_unsupported"
  case notALetter = "not_a_letter"
  case multipleLetters = "multiple_letters"
  case possibleInjection = "possible_injection"
  case quoteNotFound = "quote_not_found"
  case schemaInvalid = "schema_invalid"
  case advicePatternDetected = "advice_pattern_detected"
  case linkDropped = "link_dropped"
  case digitsBlanked = "digits_blanked"
}

public enum UncertainField: String, Codable, Sendable, Equatable, CaseIterable {
  case sender
  case letterType = "letter_type"
  case letterDate = "letter_date"
  case contact
}

public enum DomainKey: String, Codable, Sendable, Equatable, CaseIterable {
  case navNo = "nav.no"
  case skatteetatenNo = "skatteetaten.no"
  case udiNo = "udi.no"
  case helfoNo = "helfo.no"
  case helsenorgeNo = "helsenorge.no"
  case politietNo = "politiet.no"
  case lanekassenNo = "lanekassen.no"
  case husbankenNo = "husbanken.no"
  case altinnNo = "altinn.no"
  case regjeringenNo = "regjeringen.no"
}

public enum OriginalLanguage: String, Codable, Sendable, Equatable, CaseIterable {
  case nb
  case nn
  case en
  case mixed
  case other
  case unknown
}

public struct WhatToDo: Codable, Sendable, Equatable {
  public let textSo: String
  public let textNbEasy: String
  public let textEn: String
  public let sourceQuote: String
  public let uncertain: Bool

  enum CodingKeys: String, CodingKey {
    case textSo = "text_so"
    case textNbEasy = "text_nb_easy"
    case textEn = "text_en"
    case sourceQuote = "source_quote"
    case uncertain
  }

  public init(
    textSo: String, textNbEasy: String, textEn: String, sourceQuote: String, uncertain: Bool
  ) {
    self.textSo = textSo
    self.textNbEasy = textNbEasy
    self.textEn = textEn
    self.sourceQuote = sourceQuote
    self.uncertain = uncertain
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    textSo = try c.decode(String.self, forKey: .textSo)
    textNbEasy = try c.decode(String.self, forKey: .textNbEasy)
    textEn = try c.decode(String.self, forKey: .textEn)
    sourceQuote = try c.decode(String.self, forKey: .sourceQuote)
    uncertain = try c.decode(Bool.self, forKey: .uncertain)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(textSo, forKey: .textSo)
    try c.encode(textNbEasy, forKey: .textNbEasy)
    try c.encode(textEn, forKey: .textEn)
    try c.encode(sourceQuote, forKey: .sourceQuote)
    try c.encode(uncertain, forKey: .uncertain)
  }
}

public struct Contact: Codable, Sendable, Equatable {
  public let phone: String?
  public let email: String?
  public let sourceQuote: String?

  enum CodingKeys: String, CodingKey {
    case phone
    case email
    case sourceQuote = "source_quote"
  }

  public init(phone: String?, email: String?, sourceQuote: String?) {
    self.phone = phone
    self.email = email
    self.sourceQuote = sourceQuote
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    phone = try c.decode(String?.self, forKey: .phone)
    email = try c.decode(String?.self, forKey: .email)
    sourceQuote = try c.decode(String?.self, forKey: .sourceQuote)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(phone, forKey: .phone)
    try c.encode(email, forKey: .email)
    try c.encode(sourceQuote, forKey: .sourceQuote)
  }
}

public struct OfficialLink: Codable, Sendable, Equatable {
  /// Null when no link is permitted or the proxy dropped it (`link_dropped`).
  public let domain: DomainKey?
  public let url: String?

  enum CodingKeys: String, CodingKey {
    case domain
    case url
  }

  public init(domain: DomainKey?, url: String?) {
    self.domain = domain
    self.url = url
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    domain = try c.decode(DomainKey?.self, forKey: .domain)
    url = try c.decode(String?.self, forKey: .url)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(domain, forKey: .domain)
    try c.encode(url, forKey: .url)
  }
}

public struct LetterExplanation: Codable, Sendable, Equatable {
  public let schemaVersion: String
  public let sender: String?
  public let senderKey: SenderKey
  public let senderSourceQuote: String?
  public let letterType: LetterType
  public let letterTypeSourceQuote: String?
  /// ISO `YYYY-MM-DD`. Date semantics belong to QuoteGuard (Phase 8).
  public let letterDate: String?
  public let letterDateSourceQuote: String?
  public let summarySo: String
  public let summaryNbEasy: String
  public let summaryEn: String
  /// ISO `YYYY-MM-DD`. Date semantics belong to QuoteGuard (Phase 8).
  public let deadline: String?
  public let deadlineSourceQuote: String?
  public let deadlineBasis: DeadlineBasis?
  public let whatToDo: [WhatToDo]
  public let contact: Contact
  public let officialLink: OfficialLink
  public let confidence: Confidence
  public let confidenceReasons: [ConfidenceReason]
  public let uncertainFields: [UncertainField]
  public let needsHumanHelp: Bool
  public let originalLanguageDetected: OriginalLanguage

  enum CodingKeys: String, CodingKey {
    case schemaVersion = "schema_version"
    case sender
    case senderKey = "sender_key"
    case senderSourceQuote = "sender_source_quote"
    case letterType = "letter_type"
    case letterTypeSourceQuote = "letter_type_source_quote"
    case letterDate = "letter_date"
    case letterDateSourceQuote = "letter_date_source_quote"
    case summarySo = "summary_so"
    case summaryNbEasy = "summary_nb_easy"
    case summaryEn = "summary_en"
    case deadline
    case deadlineSourceQuote = "deadline_source_quote"
    case deadlineBasis = "deadline_basis"
    case whatToDo = "what_to_do"
    case contact
    case officialLink = "official_link"
    case confidence
    case confidenceReasons = "confidence_reasons"
    case uncertainFields = "uncertain_fields"
    case needsHumanHelp = "needs_human_help"
    case originalLanguageDetected = "original_language_detected"
  }

  public init(
    schemaVersion: String,
    sender: String?,
    senderKey: SenderKey,
    senderSourceQuote: String?,
    letterType: LetterType,
    letterTypeSourceQuote: String?,
    letterDate: String?,
    letterDateSourceQuote: String?,
    summarySo: String,
    summaryNbEasy: String,
    summaryEn: String,
    deadline: String?,
    deadlineSourceQuote: String?,
    deadlineBasis: DeadlineBasis?,
    whatToDo: [WhatToDo],
    contact: Contact,
    officialLink: OfficialLink,
    confidence: Confidence,
    confidenceReasons: [ConfidenceReason],
    uncertainFields: [UncertainField],
    needsHumanHelp: Bool,
    originalLanguageDetected: OriginalLanguage
  ) {
    self.schemaVersion = schemaVersion
    self.sender = sender
    self.senderKey = senderKey
    self.senderSourceQuote = senderSourceQuote
    self.letterType = letterType
    self.letterTypeSourceQuote = letterTypeSourceQuote
    self.letterDate = letterDate
    self.letterDateSourceQuote = letterDateSourceQuote
    self.summarySo = summarySo
    self.summaryNbEasy = summaryNbEasy
    self.summaryEn = summaryEn
    self.deadline = deadline
    self.deadlineSourceQuote = deadlineSourceQuote
    self.deadlineBasis = deadlineBasis
    self.whatToDo = whatToDo
    self.contact = contact
    self.officialLink = officialLink
    self.confidence = confidence
    self.confidenceReasons = confidenceReasons
    self.uncertainFields = uncertainFields
    self.needsHumanHelp = needsHumanHelp
    self.originalLanguageDetected = originalLanguageDetected
  }

  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    schemaVersion = try c.decode(String.self, forKey: .schemaVersion)
    sender = try c.decode(String?.self, forKey: .sender)
    senderKey = try c.decode(SenderKey.self, forKey: .senderKey)
    senderSourceQuote = try c.decode(String?.self, forKey: .senderSourceQuote)
    letterType = try c.decode(LetterType.self, forKey: .letterType)
    letterTypeSourceQuote = try c.decode(String?.self, forKey: .letterTypeSourceQuote)
    letterDate = try c.decode(String?.self, forKey: .letterDate)
    letterDateSourceQuote = try c.decode(String?.self, forKey: .letterDateSourceQuote)
    summarySo = try c.decode(String.self, forKey: .summarySo)
    summaryNbEasy = try c.decode(String.self, forKey: .summaryNbEasy)
    summaryEn = try c.decode(String.self, forKey: .summaryEn)
    deadline = try c.decode(String?.self, forKey: .deadline)
    deadlineSourceQuote = try c.decode(String?.self, forKey: .deadlineSourceQuote)
    deadlineBasis = try c.decode(DeadlineBasis?.self, forKey: .deadlineBasis)
    whatToDo = try c.decode([WhatToDo].self, forKey: .whatToDo)
    contact = try c.decode(Contact.self, forKey: .contact)
    officialLink = try c.decode(OfficialLink.self, forKey: .officialLink)
    confidence = try c.decode(Confidence.self, forKey: .confidence)
    confidenceReasons = try c.decode([ConfidenceReason].self, forKey: .confidenceReasons)
    uncertainFields = try c.decode([UncertainField].self, forKey: .uncertainFields)
    needsHumanHelp = try c.decode(Bool.self, forKey: .needsHumanHelp)
    originalLanguageDetected = try c.decode(
      OriginalLanguage.self, forKey: .originalLanguageDetected)
  }

  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(schemaVersion, forKey: .schemaVersion)
    try c.encode(sender, forKey: .sender)
    try c.encode(senderKey, forKey: .senderKey)
    try c.encode(senderSourceQuote, forKey: .senderSourceQuote)
    try c.encode(letterType, forKey: .letterType)
    try c.encode(letterTypeSourceQuote, forKey: .letterTypeSourceQuote)
    try c.encode(letterDate, forKey: .letterDate)
    try c.encode(letterDateSourceQuote, forKey: .letterDateSourceQuote)
    try c.encode(summarySo, forKey: .summarySo)
    try c.encode(summaryNbEasy, forKey: .summaryNbEasy)
    try c.encode(summaryEn, forKey: .summaryEn)
    try c.encode(deadline, forKey: .deadline)
    try c.encode(deadlineSourceQuote, forKey: .deadlineSourceQuote)
    try c.encode(deadlineBasis, forKey: .deadlineBasis)
    try c.encode(whatToDo, forKey: .whatToDo)
    try c.encode(contact, forKey: .contact)
    try c.encode(officialLink, forKey: .officialLink)
    try c.encode(confidence, forKey: .confidence)
    try c.encode(confidenceReasons, forKey: .confidenceReasons)
    try c.encode(uncertainFields, forKey: .uncertainFields)
    try c.encode(needsHumanHelp, forKey: .needsHumanHelp)
    try c.encode(originalLanguageDetected, forKey: .originalLanguageDetected)
  }
}

// Counts only (review M4, ruling R11): these types hold verbatim letter quotes, the
// contact phone and email, and summaries of the letter, so interpolation,
// `String(describing:)`, `String(reflecting:)` and `dump` never show a field value.
// Enum fields are left out too: the sender key and letter type say who wrote and why.
// The types stay `Codable`: decoding and opt-in history need it.

extension LetterExplanation: CustomStringConvertible, CustomDebugStringConvertible,
  CustomReflectable
{
  public var description: String {
    "LetterExplanation(whatToDo: \(whatToDo.count), deadline: \(deadline != nil), "
      + "confidenceReasons: \(confidenceReasons.count))"
  }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension WhatToDo: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String {
    "WhatToDo(quoteCharacters: \(sourceQuote.count), uncertain: \(uncertain))"
  }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

extension Contact: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
  public var description: String {
    "Contact(phone: \(phone != nil), email: \(email != nil), sourceQuote: \(sourceQuote != nil))"
  }
  public var debugDescription: String { description }
  public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
