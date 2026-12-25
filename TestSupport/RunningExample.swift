import Capture
import LetterSchema
import Redaction
import UIKit

/// The invented letters of design/mockups/strings.md ("Running example content") and their
/// explanations: the only letter text a picture may show. Compiled into the unit and snapshot
/// test bundles. Where the letter had an ID number it has the removal mark, never a number.
enum RunningExample {
  static let letter = """
    NAV

    Hodan
    Eksempelveien 1
    0001 Oslo

    Dato: 12.12.2026
    Saksnummer: SAK-2026-TEST-01
    Fødselsnummer: \(RedactedText.token)

    Vedtak om dagpenger

    \(body)
    """

  /// The same letter with no ID number printed in it.
  static let letterWithoutID = letter.replacing("\nFødselsnummer: \(RedactedText.token)", with: "")

  /// The same letter with two removals inside a paragraph and none in the header.
  static let letterWithTwoIDs = letterWithoutID.replacing(
    "Vedtak om dagpenger\n",
    with: """
      Vedtak om dagpenger

      Vedtaket gjelder deg, fødselsnummer \(RedactedText.token), og barnet ditt, \
      fødselsnummer \(RedactedText.token).

      """)

  private static let body = """
    Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026. \
    Dagpengene utgjør 1 180 kroner per dag før skatt.

    For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være \
    registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.

    Du har rett til å klage
    Klagefristen er 6 uker fra datoen på dette brevet. Klagen sender du til NAV.

    Har du spørsmål, kan du ringe oss på 12 34 56 78.

    Med vennlig hilsen
    NAV
    """

  /// High confidence, with a deadline counted from the letter's date.
  static let explanation = Draft(
    sender: "NAV",
    senderKey: .nav,
    senderSourceQuote: "Med vennlig hilsen\nNAV",
    letterType: .vedtak,
    letterTypeSourceQuote: "Vedtak om dagpenger",
    letterDate: "2026-12-12",
    letterDateSourceQuote: "Dato: 12.12.2026",
    summarySo: """
      Warqaddan waxaa soo diray NAV. Waa go'aan (vedtak) ku saabsan lacagta shaqo la'aanta \
      (dagpenger).

      Warqaddu waxay sheegaysaa in aad lacagta shaqo la'aanta heli doonto laga bilaabo \
      01.12.2026. Waa 1 180 kroon maalintii, ka hor canshuurta.

      Warqaddu waxay sheegaysaa in aad go'aanka cabasho (klage) ka gudbin karto 6 toddobaad \
      gudahood, laga bilaabo taariikhda warqadda.
      """,
    summaryNbEasy: """
      Dette brevet er fra NAV. Det er et vedtak om dagpenger.

      Brevet sier at du får dagpenger fra 1. desember 2026. Det er 1 180 kroner per dag før \
      skatt.

      Brevet sier at du kan klage på vedtaket innen 6 uker fra datoen på brevet.
      """,
    summaryEn: """
      This letter is from NAV. It is a decision (vedtak) about unemployment benefit \
      (dagpenger).

      The letter says you get unemployment benefit from 1 December 2026. It is 1 180 kroner \
      per day before tax.

      The letter says you can complain (klage) about the decision within 6 weeks from the \
      date on the letter.
      """,
    deadline: "2027-01-23",
    deadlineSourceQuote: "Klagefristen er 6 uker fra datoen på dette brevet.",
    deadlineBasis: .relativeAnchored,
    whatToDo: [complain, sendReportCard(uncertain: false), beRegistered],
    contact: contact,
    officialLink: officialLink,
    confidence: .high
  ).explanation

  /// The same letter read with medium confidence: sender, type, contact and the second item
  /// are unsure, the deadline is not.
  static let mediumExplanation = with {
    $0.confidence = .medium
    $0.uncertainFields = [.sender, .letterType, .contact]
    $0.whatToDo[1] = sendReportCard(uncertain: true)
  }

  /// `explanation` with some fields changed.
  static func with(_ change: (inout Draft) -> Void) -> LetterExplanation {
    var draft = Draft(explanation)
    change(&draft)
    return draft.explanation
  }

  /// The second running example: an information letter with no deadline.
  static let informationLetter = """
    NAV

    Hodan
    Eksempelveien 1
    0001 Oslo

    Dato: 05.01.2027
    Saksnummer: SAK-2027-TEST-02
    Fødselsnummer: \(RedactedText.token)

    Informasjon om utbetaling av dagpenger

    Vi har behandlet meldekortet ditt for perioden 14.12.2026 til 27.12.2026.

    Dagpengene for denne perioden blir utbetalt til kontoen din.

    Har du spørsmål, kan du ringe oss på 12 34 56 78.

    Med vennlig hilsen
    NAV
    """

  static let informationExplanation = with {
    $0.letterType = .informasjon
    $0.letterTypeSourceQuote = "Informasjon om utbetaling av dagpenger"
    $0.letterDate = "2027-01-05"
    $0.letterDateSourceQuote = "Dato: 05.01.2027"
    $0.summarySo = """
      Warqaddan waxaa soo diray NAV. Waa macluumaad (informasjon) ku saabsan bixinta lacagta \
      shaqo la'aanta (dagpenger).

      Warqaddu waxay sheegaysaa in NAV ay ka shaqaysay meldekort-kaaga (warbixin) ee muddada \
      14.12.2026 ilaa 27.12.2026. Warqaddu waxay sheegaysaa in lacagta muddadaas lagu shubi \
      doono akoonkaaga.
      """
    $0.summaryNbEasy = """
      Dette brevet er fra NAV. Det er informasjon om utbetaling av dagpenger.

      Brevet sier at NAV har behandlet meldekortet ditt for 14. desember til 27. desember \
      2026. Brevet sier at pengene for denne perioden blir utbetalt til kontoen din.
      """
    $0.summaryEn = """
      This letter is from NAV. It is information (informasjon) about a payment of unemployment \
      benefit (dagpenger).

      The letter says NAV has processed your report card (meldekort) for 14 December 2026 to \
      27 December 2026. The letter says the money for this period will be paid to your account.
      """
    $0.deadline = nil
    $0.deadlineSourceQuote = nil
    $0.deadlineBasis = nil
    $0.whatToDo = []
  }

  private static let complain = WhatToDo(
    textSo: """
      Warqaddu waxay sheegaysaa in aad go'aanka cabasho ka gudbin karto 6 toddobaad gudahood, \
      laga bilaabo taariikhda warqadda.
      """,
    textNbEasy: "Brevet sier at du kan klage på vedtaket innen 6 uker fra datoen på brevet.",
    textEn: """
      The letter says you can complain about the decision within 6 weeks from the date on the \
      letter.
      """,
    sourceQuote: "Klagefristen er 6 uker fra datoen på dette brevet.",
    uncertain: false)

  private static func sendReportCard(uncertain: Bool) -> WhatToDo {
    WhatToDo(
      textSo: """
        Warqaddu waxay sheegaysaa in loo baahan yahay in aad meldekort (warbixin) dirto 14-kii \
        maalmoodba mar, si lacagta laguu bixiyo.
        """,
      textNbEasy: "Brevet sier at du må sende meldekort hver 14. dag for å få pengene utbetalt.",
      textEn: """
        The letter says you must send a report card (meldekort) every 14 days to get the money \
        paid.
        """,
      sourceQuote: "For å få utbetalt dagpenger må du sende meldekort hver 14. dag.",
      uncertain: uncertain)
  }

  private static let beRegistered = WhatToDo(
    textSo: """
      Warqaddu waxay sheegaysaa in sidoo kale loo baahan yahay in aad diiwaan gashan tahay qof \
      shaqo raadinaya (arbeidssøker), oo aad shaqo si firfircoon u raadiso muddada oo dhan.
      """,
    textNbEasy: """
      Brevet sier at du også må være registrert som arbeidssøker og søke jobb aktivt hele tiden.
      """,
    textEn: """
      The letter says you must also be registered as a job seeker (arbeidssøker) and actively \
      look for work the whole time.
      """,
    sourceQuote: """
      Du må også være registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.
      """,
    uncertain: false)

  private static let contact = Contact(
    phone: "12 34 56 78", email: nil,
    sourceQuote: "Har du spørsmål, kan du ringe oss på 12 34 56 78.")

  private static let officialLink = OfficialLink(
    domain: .navNo, url: Allowlist.canonicalURL(for: .navNo).absoluteString)
}

extension RunningExample {
  /// An explanation whose fields can be changed; `LetterExplanation` itself is read-only.
  struct Draft {
    var sender: String?
    var senderKey: SenderKey
    var senderSourceQuote: String?
    var letterType: LetterType
    var letterTypeSourceQuote: String?
    var letterDate: String?
    var letterDateSourceQuote: String?
    var summarySo: String
    var summaryNbEasy: String
    var summaryEn: String
    var deadline: String?
    var deadlineSourceQuote: String?
    var deadlineBasis: DeadlineBasis?
    var whatToDo: [WhatToDo]
    var contact: Contact
    var officialLink: OfficialLink
    var confidence: Confidence
    var confidenceReasons: [ConfidenceReason] = []
    var uncertainFields: [UncertainField] = []
    var needsHumanHelp = false
    var originalLanguageDetected = OriginalLanguage.nb

    var explanation: LetterExplanation {
      LetterExplanation(
        schemaVersion: "1.0",
        sender: sender,
        senderKey: senderKey,
        senderSourceQuote: senderSourceQuote,
        letterType: letterType,
        letterTypeSourceQuote: letterTypeSourceQuote,
        letterDate: letterDate,
        letterDateSourceQuote: letterDateSourceQuote,
        summarySo: summarySo,
        summaryNbEasy: summaryNbEasy,
        summaryEn: summaryEn,
        deadline: deadline,
        deadlineSourceQuote: deadlineSourceQuote,
        deadlineBasis: deadlineBasis,
        whatToDo: whatToDo,
        contact: contact,
        officialLink: officialLink,
        confidence: confidence,
        confidenceReasons: confidenceReasons,
        uncertainFields: uncertainFields,
        needsHumanHelp: needsHumanHelp,
        originalLanguageDetected: originalLanguageDetected)
    }
  }
}

extension RunningExample.Draft {
  init(_ explanation: LetterExplanation) {
    self.init(
      sender: explanation.sender,
      senderKey: explanation.senderKey,
      senderSourceQuote: explanation.senderSourceQuote,
      letterType: explanation.letterType,
      letterTypeSourceQuote: explanation.letterTypeSourceQuote,
      letterDate: explanation.letterDate,
      letterDateSourceQuote: explanation.letterDateSourceQuote,
      summarySo: explanation.summarySo,
      summaryNbEasy: explanation.summaryNbEasy,
      summaryEn: explanation.summaryEn,
      deadline: explanation.deadline,
      deadlineSourceQuote: explanation.deadlineSourceQuote,
      deadlineBasis: explanation.deadlineBasis,
      whatToDo: explanation.whatToDo,
      contact: explanation.contact,
      officialLink: explanation.officialLink,
      confidence: explanation.confidence,
      confidenceReasons: explanation.confidenceReasons,
      uncertainFields: explanation.uncertainFields,
      needsHumanHelp: explanation.needsHumanHelp,
      originalLanguageDetected: explanation.originalLanguageDetected)
  }
}

extension RunningExample {
  /// A page as the scanner hands it over, drawn from the letter that has no ID number. Page 2
  /// starts at the letter's second paragraph, and so on, so that no two pages look the same.
  static func page(_ number: Int) -> CapturedPage {
    let paper = CGRect(x: 0, y: 0, width: 620, height: 877)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let text = letterWithoutID.components(separatedBy: "\n\n").dropFirst(number - 1)
      .joined(separator: "\n\n")
    let picture = UIGraphicsImageRenderer(bounds: paper, format: format).image { context in
      UIColor.white.setFill()
      context.fill(paper)
      (text as NSString).draw(
        in: paper.insetBy(dx: 60, dy: 60),
        withAttributes: [.font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.black])
    }
    return CapturedPage(number: number, image: picture.cgImage!)
  }
}
