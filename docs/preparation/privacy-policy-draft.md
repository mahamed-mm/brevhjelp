# Brevhjelp: privacy policy, first draft

**DRAFT. Not legal advice. Not approved. Do not publish.**

- Written 2026-12-23, checked against branch `phase-10` at commit `6fcb7d6`.
- It describes the finished app. Several parts are not built, and no real provider call is allowed yet (`proxy/config/approval.json` is all `null`). The tables in part 3 say what is true today.
- Codes such as [C5] point to part 3. Remove them before publishing.
- Text in [square brackets] is a placeholder that only the founder or a lawyer can fill in.
- **Somali: Founder writes or approves.** No Somali text is proposed here. Whether a Somali version is legally required is DPIA legal question 10; the DPIA recommends one in any case.

---

## 1. English

### Privacy policy for Brevhjelp

Last changed: [date]

Brevhjelp explains official letters and other important letters in Norway. This page tells you what happens to your letter and your information.

**The short version**

- The photo of your letter stays on your phone. [C1]
- The app looks for Norwegian ID numbers and removes the ones it finds before anything is sent. It can miss one. Read the text before you send it. [C4, C5]
- The rest of the text is sent to a computer service in the EU, so that AI can explain it. Names, addresses and other details can still be in the text. [C6, C8]
- We do not keep your letter on our server. [C11]
- The app does not save letters unless you turn that on. [C15]

#### Who is responsible

[Name of the person responsible]
[Postal address]
[Email address]

This is the person who decides how your information is used in Brevhjelp (the "data controller"). [C20]

Brevhjelp is not connected to NAV, Skatteetaten, UDI, Helfo or any public office.

#### What stays on your phone

- **The photo.** It is never sent to us. The app does not save it. [C1]
- **The full text, before ID numbers are removed.** Your phone reads the letter. This text is not sent to us. [C2, C3]
- **Your choices**, such as language. [C16]
- **Simple counts of how the app is used.** For example: how many letters were explained, what kind of letter it was (such as a decision or a demand for payment), and how sure the AI was. The counts do not contain text, names, dates from the letter or amounts. They are not sent to us. [C17]

Your choices and the counts can be part of your phone's own backup, for example in iCloud. We cannot see that backup. [C18]

#### What is sent

Nothing from your letter is sent before you tap "Send for explanation". The app first shows you the text that will be sent. [C7]

Then the app sends:

- the text of the letter, after the app has removed the ID numbers it found
- the number of pages
- a version number for the message format [C6]

The text can still contain names, addresses, amounts, account numbers, case numbers and other numbers. It can also contain private information about health, money, family or your right to live in Norway. [C8]

The app removes Norwegian national identity numbers (fødselsnummer), D-numbers and similar ID numbers. It can miss a number, for example if the photo is unclear. It does not remove other numbers, such as a DUF number. Sometimes it removes a number that is not an ID number. [C4, C5]

We do not send your app language, a user name or a device ID. You do not have an account. [C9]

If you tap "Try again", the same text is sent again. Our server can also ask the AI more than once to get a usable answer. [C10]

If you tap "Stop and go back", the text may already have been sent.

#### Who receives it, and where

1. **Our server.** It runs at Amazon Web Services (AWS) in [Sweden or Germany]. It checks the text and passes it on. [C12]
2. **The AI service.** It is called Amazon Bedrock and is also run by AWS. It uses an AI model named Claude, made by the company Anthropic. [Only after V1 is confirmed: The text is handled in the EU. This can be in Sweden, Germany, Ireland, France, Italy or Spain.] [C12]

[Only after V3 is confirmed: AWS works for us under a data processing agreement.] [C13]
[Only after V4 is confirmed: The text is not used to train AI.] [C14]
[Only after V5 and V8 are confirmed: AWS does not give the text to Anthropic.] [C14]
AWS belongs to a company group in the USA. [Lawyer: what must be said here about access from outside the EU/EEA?] [C13]

We do not sell your information. We do not use it for advertising. [C19]

#### Your internet address (IP address)

Every phone on the internet has an address, called an IP address. Our server receives it when you send a letter. We use it only to stop too many requests from one place.

We turn the address into a code. The code is in the server's working memory, usually for about an hour. It can stay longer, until that copy of the server stops. We do not write the address or the code to our log. The AI service does not get your IP address from us. [C21]

AWS runs the network and also handles the address in order to deliver the message. [C21]

#### What is stored, and for how long

| What | Where | How long |
|---|---|---|
| Photo and full text | Phone memory only | Until you finish the letter, start again or the app closes [C2] |
| Text and explanation, saving off | Phone memory only | Same [C15] |
| Text and explanation, saving on | Your phone | Until you delete them [C15] |
| Text and explanation on our server | Not saved. In memory while we answer | Until the answer is sent [C11] |
| Text at the AI service | [Only after V5 is confirmed: Not saved after the answer.] | [Lawyer words this, with AWS's exception for text flagged as possible child sexual abuse material] [C14] |
| Code made from your IP address | Our server's working memory | Usually about an hour. Can be longer, until that copy of the server stops [C21] |
| Technical log on our server | AWS, in the EU | 7 days [C22] |

The technical log has one line for each request. It has these ten things: the time, the result code, how long it took, the size of the request, the size of the answer, the AI service's result code, how long the AI service took, whether the request was stopped because there were too many, how many quotes did not match the letter, and a random number for the request. It has no letter text, no name and no IP address. [C22]

#### Saved letters

Saving is off when you start. You can turn it on.

When it is on, the app saves the explanation, the letter text without the ID numbers it found, and the date. It never saves the photo. Saved letters stay on this phone. We cannot see them. They are not part of the phone's backup, so a new phone starts with none. [C15]

The app does not encrypt saved letters itself. The iPhone's file protection keeps them encrypted while the phone is locked. This needs a passcode on the phone. [C15]

You can delete one letter or all of them. If you turn saving off, all saved letters are deleted. "Delete all data" deletes saved letters, your choices and the counts. It does not delete your own screenshots. It does not remove your choices and the counts from a phone backup you already have. [C15, C18, C23]

#### No analytics on your letters

We do not collect statistics about what your letters say. There are no advertising or tracking tools in the app. The counts described above stay with you. [C17, C19]

If your phone shares crash reports with app developers, Apple may send us technical reports. You can turn that off in your phone's settings. We do not put letter text in the app's technical messages. [C24]

#### Links and phone calls

If you open an official website or call a number, the letter is not sent with it. The website has its own privacy rules. [C25]

#### If you write to us

We then get your email address and what you write. We use it to answer you. Our email provider, [name of email provider], also receives it. We delete it after [time]. Please do not send us your letter. [C26]

#### Why we are allowed to use your information

[Lawyer or founder: the legal basis for each of these: sending the text; health and other sensitive information in it; using the IP address; the technical log; emails to us. DPIA legal questions 2, 3 and 7. Emails are not covered in the DPIA.] [C27]

#### Other people's information

A letter can be about someone else, or name other people. [Founder or lawyer: may the user scan a letter for someone they help, and what must they do first? DPIA legal question 6.] [C28]

#### Your rights

You have the right to:

- ask what information we have about you, and get a copy
- have wrong information corrected
- have information deleted
- ask us to limit how we use it, or object to how we use it
- in some cases, get your information in a form you can take with you
- take back your consent, if we use consent [C27]

How to use them:

- **On your phone:** open Saved letters to see or delete what is saved. Use "Delete all data" in Settings to delete everything the app has saved on the phone. A phone backup you already have can still contain your choices and the counts. [C18, C23]
- **From us:** write to [email address]. We answer within one month. [C29]

We do not keep your letter, and we do not know who sent a request. So we usually cannot find anything about you on our server. We will tell you if that is the case. [C29]

#### Complaints

Please contact us first, so we can try to put it right. You can also complain to Datatilsynet, the Norwegian Data Protection Authority: www.datatilsynet.no, phone 22 39 69 00, Postboks 458 Sentrum, 0105 Oslo. [C30]

#### Children

Brevhjelp is for adults. We do not ask for age, so we cannot know if a child uses the app. A letter can contain information about children. [C31]

#### The explanation is made by AI

The explanation can be wrong. Always compare it with the letter. Brevhjelp explains letters. It does not give legal, medical or financial advice.

#### Changes

If we change how we use your information, we change this page and the date at the top. If the change is important, we tell you in the app before you send another letter. [C32]

---

## 2. Norsk (bokmål)

### Personvernerklæring for Brevhjelp

Sist endret: [dato]

Brevhjelp forklarer offentlige brev og andre viktige brev i Norge. Her kan du lese hva som skjer med brevet ditt og opplysningene dine.

**Kort fortalt**

- Bildet av brevet blir på telefonen din. [C1]
- Appen leter etter norske ID-nummer og fjerner dem den finner, før noe blir sendt. Den kan overse et nummer. Les teksten før du sender den. [C4, C5]
- Resten av teksten blir sendt til en datatjeneste i EU, slik at KI kan forklare den. Navn, adresser og andre opplysninger kan fortsatt stå i teksten. [C6, C8]
- Vi lagrer ikke brevet ditt på serveren vår. [C11]
- Appen lagrer ikke brev hvis du ikke slår det på selv. [C15]

#### Hvem har ansvaret

[Navn på den ansvarlige]
[Postadresse]
[E-postadresse]

Dette er personen som bestemmer hvordan opplysningene dine blir brukt i Brevhjelp («behandlingsansvarlig»). [C20]

Brevhjelp har ingen tilknytning til NAV, Skatteetaten, UDI, Helfo eller andre offentlige kontorer.

#### Dette blir på telefonen din

- **Bildet.** Det blir aldri sendt til oss. Appen lagrer det ikke. [C1]
- **Hele teksten, før ID-nummer er fjernet.** Telefonen leser brevet. Denne teksten blir ikke sendt til oss. [C2, C3]
- **Valgene dine**, for eksempel språk. [C16]
- **Enkle tall om hvordan appen blir brukt.** For eksempel: hvor mange brev som er forklart, hva slags brev det var (som et vedtak eller et krav om betaling), og hvor sikker KI-en var. Tallene inneholder ikke tekst, navn, datoer fra brevet eller beløp. De blir ikke sendt til oss. [C17]

Valgene dine og tallene kan bli med i telefonens egen sikkerhetskopi, for eksempel i iCloud. Vi kan ikke se den kopien. [C18]

#### Dette blir sendt

Ingenting fra brevet blir sendt før du trykker «Send for forklaring». Appen viser deg først teksten som skal sendes. [C7]

Da sender appen:

- teksten i brevet, etter at appen har fjernet ID-numrene den fant
- hvor mange sider brevet har
- et versjonsnummer for meldingen [C6]

Teksten kan fortsatt inneholde navn, adresser, beløp, kontonummer, saksnummer og andre nummer. Den kan også inneholde private opplysninger om helse, penger, familie eller retten din til å bo i Norge. [C8]

Appen fjerner fødselsnummer, D-nummer og lignende ID-nummer. Den kan overse et nummer, for eksempel hvis bildet er uklart. Den fjerner ikke andre nummer, for eksempel DUF-nummer. Noen ganger fjerner den et nummer som ikke er et ID-nummer. [C4, C5]

Vi sender ikke språket du har valgt, et brukernavn eller en ID for telefonen. Du har ingen konto. [C9]

Hvis du trykker «Prøv igjen», blir den samme teksten sendt en gang til. Serveren vår kan også spørre KI-en flere ganger for å få et svar som kan brukes. [C10]

Hvis du trykker «Stopp og gå tilbake», kan teksten allerede være sendt.

#### Hvem får teksten, og hvor

1. **Serveren vår.** Den står hos Amazon Web Services (AWS) i [Sverige eller Tyskland]. Den kontrollerer teksten og sender den videre. [C12]
2. **KI-tjenesten.** Den heter Amazon Bedrock og drives også av AWS. Den bruker en KI-modell som heter Claude. Modellen er laget av selskapet Anthropic. [Bare når V1 er bekreftet: Teksten blir behandlet i EU. Det kan være i Sverige, Tyskland, Irland, Frankrike, Italia eller Spania.] [C12]

[Bare når V3 er bekreftet: AWS arbeider for oss etter en databehandleravtale.] [C13]
[Bare når V4 er bekreftet: Teksten blir ikke brukt til å trene KI.] [C14]
[Bare når V5 og V8 er bekreftet: AWS gir ikke teksten til Anthropic.] [C14]
AWS er en del av et konsern i USA. [Jurist: Hva må stå her om tilgang fra land utenfor EU/EØS?] [C13]

Vi selger ikke opplysningene dine. Vi bruker dem ikke til reklame. [C19]

#### Internettadressen din (IP-adresse)

Alle telefoner på internett har en adresse. Den heter IP-adresse. Serveren vår får den når du sender et brev. Vi bruker den bare til å stoppe for mange forespørsler fra samme sted.

Vi gjør adressen om til en kode. Koden ligger i arbeidsminnet på serveren, vanligvis i omtrent en time. Den kan ligge der lenger, til den kopien av serveren stopper. Vi skriver ikke adressen eller koden i loggen vår. KI-tjenesten får ikke IP-adressen din fra oss. [C21]

AWS driver nettverket og behandler også adressen for å levere meldingen. [C21]

#### Hva blir lagret, og hvor lenge

| Hva | Hvor | Hvor lenge |
|---|---|---|
| Bildet og hele teksten | Bare i telefonens minne | Til du er ferdig med brevet, starter på nytt eller appen lukkes [C2] |
| Tekst og forklaring når lagring er av | Bare i telefonens minne | Det samme [C15] |
| Tekst og forklaring når lagring er på | På telefonen din | Til du sletter dem [C15] |
| Tekst og forklaring på serveren vår | Ikke lagret. I minnet mens vi svarer | Til svaret er sendt [C11] |
| Teksten hos KI-tjenesten | [Bare når V5 er bekreftet: Ikke lagret etter svaret.] | [Jurist skriver dette, med unntaket AWS har for tekst som er merket som mulig materiale om seksuelle overgrep mot barn] [C14] |
| Koden laget av IP-adressen din | Arbeidsminnet på serveren vår | Vanligvis omtrent en time. Kan være lenger, til den kopien av serveren stopper [C21] |
| Teknisk logg på serveren vår | Hos AWS, i EU | 7 dager [C22] |

Den tekniske loggen har én linje for hver forespørsel. Den har disse ti tingene: tidspunktet, resultatkoden, hvor lang tid det tok, størrelsen på forespørselen, størrelsen på svaret, resultatkoden fra KI-tjenesten, hvor lang tid KI-tjenesten brukte, om forespørselen ble stoppet fordi det var for mange, hvor mange sitater som ikke stemte med brevet, og et tilfeldig nummer for forespørselen. Den har ikke tekst fra brevet, navn eller IP-adresse. [C22]

#### Lagrede brev

Lagring er av når du begynner. Du kan slå det på.

Når lagring er på, lagrer appen forklaringen, brevteksten uten ID-numrene den fant, og datoen. Den lagrer aldri bildet. Lagrede brev blir på denne telefonen. Vi kan ikke se dem. De er ikke med i sikkerhetskopien av telefonen. En ny telefon starter derfor uten lagrede brev. [C15]

Appen krypterer ikke lagrede brev selv. Filbeskyttelsen i iPhone holder dem kryptert mens telefonen er låst. Da må telefonen ha en kode. [C15]

Du kan slette ett brev eller alle. Hvis du slår av lagring, blir alle lagrede brev slettet. «Slett alle data» sletter lagrede brev, valgene dine og tallene. Det sletter ikke dine egne skjermbilder. Det fjerner ikke valgene dine og tallene fra en sikkerhetskopi du allerede har. [C15, C18, C23]

#### Ingen analyse av brevene dine

Vi samler ikke statistikk om hva som står i brevene dine. Appen har ingen verktøy for reklame eller sporing. Tallene som er beskrevet over, blir hos deg. [C17, C19]

Hvis telefonen din deler krasjrapporter med apputviklere, kan Apple sende oss tekniske rapporter. Du kan slå dette av i innstillingene på telefonen. Vi legger ikke tekst fra brevet i appens tekniske meldinger. [C24]

#### Lenker og telefonsamtaler

Hvis du åpner et offentlig nettsted eller ringer et nummer, blir ikke brevet sendt med. Nettstedet har sine egne regler for personvern. [C25]

#### Hvis du skriver til oss

Da får vi e-postadressen din og det du skriver. Vi bruker det til å svare deg. E-postleverandøren vår, [navn på e-postleverandør], får det også. Vi sletter det etter [tid]. Ikke send oss brevet ditt. [C26]

#### Hvorfor vi har lov til å bruke opplysningene

[Jurist eller grunnlegger: det rettslige grunnlaget for hvert av disse: å sende teksten; helseopplysninger og andre sensitive opplysninger i den; bruken av IP-adressen; den tekniske loggen; e-post til oss. Juridisk spørsmål 2, 3 og 7 i DPIA. E-post er ikke med i DPIA.] [C27]

#### Opplysninger om andre

Et brev kan handle om en annen person eller nevne andre. [Grunnlegger eller jurist: Kan brukeren skanne et brev for en person de hjelper, og hva må de gjøre først? Juridisk spørsmål 6 i DPIA.] [C28]

#### Rettighetene dine

Du har rett til å:

- spørre hvilke opplysninger vi har om deg, og få en kopi
- få rettet opplysninger som er feil
- få slettet opplysninger
- be oss begrense bruken, eller protestere mot bruken
- i noen tilfeller få opplysningene i en form du kan ta med deg
- trekke tilbake samtykket ditt, hvis vi bruker samtykke [C27]

Slik gjør du det:

- **På telefonen:** Åpne Lagrede brev for å se eller slette det som er lagret. Bruk «Slett alle data» i Innstillinger for å slette alt appen har lagret på telefonen. En sikkerhetskopi du allerede har, kan fortsatt inneholde valgene dine og tallene. [C18, C23]
- **Hos oss:** Skriv til [e-postadresse]. Vi svarer innen én måned. [C29]

Vi lagrer ikke brevet ditt, og vi vet ikke hvem som har sendt en forespørsel. Derfor kan vi vanligvis ikke finne noe om deg på serveren vår. Vi sier fra til deg hvis det er slik. [C29]

#### Klage

Ta gjerne kontakt med oss først, så vi kan prøve å rette opp feilen. Du kan også klage til Datatilsynet: www.datatilsynet.no, telefon 22 39 69 00, Postboks 458 Sentrum, 0105 Oslo. [C30]

#### Barn

Brevhjelp er for voksne. Vi spør ikke om alder, så vi kan ikke vite om et barn bruker appen. Et brev kan inneholde opplysninger om barn. [C31]

#### Forklaringen er laget av KI

Forklaringen kan være feil. Sammenlign alltid med brevet. Brevhjelp forklarer brev. Appen gir ikke juridiske, medisinske eller økonomiske råd.

#### Endringer

Hvis vi endrer hvordan vi bruker opplysningene dine, endrer vi denne siden og datoen øverst. Hvis endringen er viktig, sier vi fra i appen før du sender et nytt brev. [C32]

---

## 3. Source and state of each claim (internal, not published)

States:

- **True in code**: the code on `phase-10` does this. "Module only" means the part exists and is not yet connected to a screen.
- **True once V1–V11 are confirmed**: depends on the provider answers in DPIA section 9.
- **Founder or lawyer decides**.
- **Not yet in code**: added because the three states above would hide the gap. The text must not be published while a row says this.

On `phase-10` today, `App/RootView.swift` shows an empty background, so no claim has been seen working in the finished app.

| # | Claim | Source | State |
|---|---|---|---|
| C1 | Photo stays on the phone, never saved | `Capture/DocumentCameraView.swift` (images handed over in memory); `ExplainClient/ExplainRequest.swift` (only three text fields); architecture L20, L21 | True in code, module only. Whether Apple's scanner writes temporary files itself is not checked on a phone |
| C2 | Photo and full text are held in memory and dropped | `App/Model/ScanSession.swift`: `startOver()` drops all; the full text is dropped at the result, the photos stay until the letter is closed | True in code, module only |
| C3 | Letter is read on the phone | `Recognition/TextRecognizer.swift` uses Apple's Vision | True in code for our part. **Not verified on a phone**: item 1 (V-C) in `docs/verification/phase-8-device.md` is pending and blocking |
| C4 | Norwegian ID numbers that are found are removed | `Redaction/NorwegianIDRule.swift`, `LetterPipeline.prepare` | True in code. A fix for a missed number beside a look-alike character is on branch `phase-10-9d` (`265f1c0`), not merged at the time of writing |
| C5 | A number can be missed; other numbers stay; a wrong number can go | DPIA R1 and section 6; the rule covers 11-digit checksum numbers and labelled runs of 10–12 digits | True in code. A DUF number has 12 digits and stays unless an ID label stands near it |
| C6 | Exactly three fields are sent | `ExplainRequest.make`; proxy `request.py` refuses any other field | True in code |
| C7 | Sent only after the tap, and the text is shown first | `ScanSession.send()` is the only send and works only from the preview or after a failure | Sending rule: true in code. Preview screen: not yet in code (Phase 10 Task 14) |
| C8 | Names, addresses and sensitive details can remain | DPIA section 3; no rule removes them | True in code |
| C9 | No language, account or device ID | `ExplainClient.swift`: fixed `User-Agent` and `Accept-Language`, no cookies or credentials | True in code |
| C10 | Same text on "Try again"; AI may be asked more than once | `ScanSession.send()`; proxy `explain.py` (up to 4 calls, decisions R16, R16a) | True in code. The documents often say "once" |
| C11 | Our server keeps no letter text | Proxy `handler.py`, `logline.py`; no database or file storage in `template.json` | True in code, tested with mocks. Live canary test waits for Phase 9 Part B |
| C12 | AWS server in Sweden or Germany; AI in six EU countries | `template.json` (`EuRegionOnly`), `bedrock.py` (`REGIONS`, `eu.` prefix); country list from `docs/provider-comparison.md` route 2 | Server Region: true in code. AI locations: true once V1 is confirmed. Region: founder decides |
| C13 | Agreement in force; US parent | `approval.json` is `null`; DPIA V3, V7, V11, legal questions 18, 19 | True once V1–V11 are confirmed, then lawyer decides the wording |
| C14 | No training, no retention at the AI service, not passed to Anthropic | DPIA V4, V5, V6, V8; `v1-v11-draft.md` V4, V5, V8 | True once V1–V11 are confirmed. "Not saved" has an exception for content flagged as possible child sexual abuse material; a lawyer words it. **The code does not set or check the Bedrock retention mode `none` (R-21)**, and the founder checklist does not list it |
| C15 | Saving off by default, on this phone only, not in backup, no photo | `SecureStore/RecordStore.swift` (`completeFileProtection`, backup exclusion) | Store: true in code, module only. Encryption is the iPhone's, not the app's, and applies while the phone is locked. Setting, record and screens: not yet in code (Tasks 11, 17, 18) |
| C16 | Choices stay on the phone | Architecture 4.3 | Not yet in code on `phase-10` (Task 11 in progress) |
| C17 | Counts, including kind of letter and confidence, are never sent | PRD section 6; architecture 4.3 | Never sent: true in code (one network client, three fields). Counters: not yet in code on `phase-10`. PRD question 17 (ever send?) is open |
| C18 | Choices and counts can be in the phone's backup | Architecture 4.3 says so | Not yet in code, follows from the design. "Never leaves your phone" would be wrong for these, and "Delete all data" cannot reach an existing backup |
| C19 | No ads, tracking or sale | No outside package in `DocumentCore/Package.swift` or the Xcode project | True in code. Not selling: founder's promise |
| C20 | Who is responsible | Decision 2026-12-21: the founder as an individual | Founder decides name and contact details. The DPIA still says "to confirm" |
| C21 | IP address: a code in memory, usually about an hour, can be longer; not in our log, not passed to the AI service | `ratelimit.py`, `handler.py`, `logline.py`, `bedrock.py` | True in code. **No exact time can be promised**: a code is dropped once it is an hour old, and all codes after a day, but only when a later request arrives or AWS stops the instance. AWS's own handling: true once V9–V10 are confirmed |
| C22 | Ten log fields, 7 days | `logline.py`; `RetentionInDays: 7` in `template.json` | True in code, not deployed. AWS also writes its own warnings to the same log (`SystemLogLevel: WARN`); content not checked live. Founder confirms 7 days |
| C23 | "Delete all data" and seeing saved letters | `SecureStore/ContainerPurge.swift` | Deletion: true in code, module only. Buttons: not yet in code (Tasks 17, 18) |
| C24 | No letter text in technical messages; Apple crash reports | `DiagnosticLog/Log.swift` accepts fixed text and whole numbers only | True in code. Apple's part is Apple's policy |
| C25 | Letter not sent with links or calls | `App/Handoff/SafariView.swift` (fixed list), `PhoneLink.swift` | True in code, module only |
| C26 | Email to us | No support address exists | Founder decides address, email provider and deletion time |
| C27 | Legal basis; consent | DPIA section 5, legal questions 2, 3, 7; support email is not in the DPIA | Founder or lawyer decides |
| C28 | Letters about others | DPIA legal question 6, PRD question 19 | Founder or lawyer decides |
| C29 | Rights process; we usually cannot find you | DPIA section 8, legal question 11 (GDPR art. 11, 12) | No link to a person: true in code. Process and wording: lawyer decides |
| C30 | Datatilsynet contact details | [Datatilsynet contact page](https://www.datatilsynet.no/om-datatilsynet/kontakt-oss/), read 2026-12-23 | Details checked. That it is the right authority: lawyer confirms |
| C31 | For adults, no age check | `privacy.footer` in `strings.md`; DPIA legal question 12 | No age check: true in code. Enough or not: lawyer decides |
| C32 | Notice of important changes in the app | Nothing in the code or plan does this | Not yet in code. Founder decides: build it or remove the sentence |

### Existing app copy that says more than the code can promise

`design/mockups/strings.md` was not changed.

| Key | Problem | Suggested direction |
|---|---|---|
| `privacy.row2` | Says ID numbers are removed, with no exception | "We remove the ID numbers we find" |
| `processing.reassure.some` | "Sent without your ID number" is false after a miss | Say how many were removed |
| `privacy.row1` | Depends on the pending phone test (C3) | Keep, but do not ship before V-C passes |
| `privacy.row3` | "Not used for training" depends on V4 | Do not ship before V4 is confirmed |
| `redact.sent` | Does not say who receives the text, or that it is AI from an outside company | Say before the send button that the text goes to an outside AI service. Apple requires this and explicit permission; naming the service is prudent (see `app-store-labels-draft.md`, section 6) |

New Somali wording for any of these: Founder writes or approves.

---

## 4. Decisions for the founder

1. **Name and contact details** for the person responsible, and a contact address that can be published.
2. **Legal basis** for sending the text, for health and other sensitive details in it, for the IP address, for the log and for support email. Is the "Send for explanation" tap enough? (Lawyer, legal questions 2 and 3.)
3. **Letters for other people:** allowed or not, and what the user must confirm. (Legal question 6.)
4. **AWS Region:** Sweden or Germany.
5. **V1–V11 in writing**, including Bedrock retention mode `none`. Should the proxy or a deploy check refuse to run without it?
6. **Wording about the US parent company** and access from outside the EU/EEA. (Lawyer, legal question 19.)
7. **Log time:** confirm 7 days.
8. **Usage counts:** the app counts kinds of letters and confidence on the phone. Keep these, or drop the ones that come from the letter's content? Architecture 4.1 says no stored value derives from letter content, and 4.3 lists these counts. Also: may counts ever be sent? (PRD question 17.) This draft assumes never.
9. **Backup:** accept that choices and counts can be in the phone's backup, or exclude them.
10. **Copy changes** in the table above.
11. **Notice of changes** in the app: build it or remove the promise.
12. **Email to us:** which provider, and how long it is kept.
13. **Somali version:** who writes it, and when. A lawyer should settle the English and bokmål text first.
14. **A public web address** for the policy. Apple requires one in addition to the page in the app.
