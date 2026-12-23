# Brevhjelp: App Store privacy labels and listing safeguards, first draft

**DRAFT. Not legal advice. Not approved. Nothing here has been entered in App Store Connect.**

Written 2026-12-23, checked against branch `phase-10` at commit `6fcb7d6`. The app is not finished and the proxy is not deployed. Repeat the check on the release build.

## 1. Recommendation in short

| Question | Draft answer |
|---|---|
| Does the app collect data? | **Yes**, the cautious answer |
| Other User Content (the letter text) | Collected, **linked**, not tracking, App Functionality |
| Other Diagnostic Data (the server log) | Collected, not linked, not tracking, App Functionality |
| Everything else | Not collected, if the release build matches this draft |
| Tracking | No |

"Data Not Collected" may become a fair answer for the letter text. It should not be used on today's evidence (section 3).

## 2. Apple's rules used here

All pages read 2026-12-23. Text is paraphrased except for one short quote in section 3. Pages were read through an automated reader, so compare the wording with the live page before you submit.

| Source | What it settles |
|---|---|
| [S1: App privacy details](https://developer.apple.com/app-store/app-privacy-details/) | Meaning of collect, linked and tracking; data types; purposes |
| [S2: Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/) | A public policy URL is required; answers must be accurate and kept up to date |
| [S3: App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) | 2.3.1, 4.1, 5.1.1, 5.1.2, 5.2.1 |
| [S4: Age rating values](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions) and [setting a rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/) | Age rating questions and the higher-rating override |
| [S5: Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files) | Contents of `PrivacyInfo.xcprivacy` |
| [S6: Required reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api) and [reason codes](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons) | Which code calls need a stated reason |

## 3. The hard question: is the letter text "collected"?

Apple counts data as collected when it leaves the device and we or our partners can access it for longer than needed "to service the transmitted request in real time" (S1).

S1 also says that data sent to a server and discarded immediately after the request does not need to be disclosed.

| | Reading A: not collected | Reading B: collected |
|---|---|---|
| Argument | The text is sent to answer one request. Our server keeps no copy. The AI service keeps none. | We must be able to show that nobody keeps it. Today we cannot. |
| Support in code | The proxy has no storage and logs no text (`handler.py`, `logline.py`, `template.json`) | The code does not set or check the AI service's retention mode (DPIA R-21) |
| Depends on | V5, V6 and V7 confirmed, retention mode `none` set, live canary test passed | Nothing: safe while those are open |
| Risk | A false label if any copy is kept | The label looks stricter than the app is |

S1 defines third-party partners as vendors whose code is in the app. AWS has no code in the app, so it is not a partner in that sense. S1 has no direct rule for a company behind our server. We count AWS here because our server sends it the text.

So Reading B is a cautious choice. Apple does not force it once retention mode `none` is proven.

**Recommendation: Reading B until all of these are done.**

1. V1–V11 answered in writing, with V5, V6 and V7 closed.
2. Bedrock retention mode `none` set, with saved evidence, and model logging off.
3. The canary test passed against the live production setup.

Asking Apple's developer support or a lawyer about a processor behind our server is wise, but optional.

After that, Reading A is a fair answer for the letter text, and the founder can choose it. One exception stays: even with `none`, AWS may keep content flagged as possible child sexual abuse material (`v1-v11-draft.md`, V5). Include it in the question to Apple or the lawyer.

**The 7-day log is a separate question.** Its lines are kept after the request is finished, so the real-time rule does not cover them. They hold no text, name or IP address, only times, sizes and result codes. It is open whether Apple sees these as data from the user. The cautious answer is to declare them, whatever is chosen for the letter text.

**Why "linked"?** We have no account, no device ID and no way to connect two letters. But the text itself can contain a full name and address. S1 treats personal data under privacy law as linked. "Not linked" would need names and addresses removed before sending, and the app does not do that.

**A side effect.** The label would say data is collected, while the app says "We do not store your letter". Both can be true under Apple's wide wording, but users may be confused. Section 5 has a sentence for the listing.

## 4. Every data type

Tracking is "No" in every row: no advertising, no data broker, no outside package. "Purpose" is given only where the answer is collected.

| Apple data type | Collected? | Linked | Purpose | Reasoning |
|---|---|---|---|---|
| **User Content: Other User Content** | **Yes (cautious)** | **Yes** | App Functionality | The redacted letter text. S1 names this type for free-form text. See section 3 |
| **Diagnostics: Other Diagnostic Data** | **Yes (cautious)** | No | App Functionality | One log line per request, kept 7 days: time, sizes, durations, result codes. No IP address or text. The size comes from the user's request, and 7 days is longer than the request |
| Contact Info: name, email, phone, address, other | Not separately | – | – | Can appear inside the letter text, but the app does not ask for them. S1 lets free-form text be declared as Other User Content. Change this if a support form is added |
| Health & Fitness: health, fitness | Not separately | – | – | A Helfo or NAV letter can reveal health. The app asks for a letter, not for health data. **Founder or lawyer to confirm**, because such letters are expected |
| Financial Info: payment info | No | – | – | No payment in the app. Review if "Support the app" gets one |
| Financial Info: credit, other financial | Not separately | – | – | Same reasoning as health: debts and income can be in the text |
| Location: precise, coarse | No | – | – | No location use. The IP address is not used to find a place |
| Sensitive Info | Not separately | – | – | Same reasoning as health. An immigration letter can reveal origin |
| Contacts | No | – | – | No access |
| User Content: emails or text messages | No | – | – | A scanned paper letter is not the user's email or messages |
| User Content: photos or videos | No | – | – | The photo is processed only on the phone |
| User Content: audio, gameplay | No | – | – | Not used |
| User Content: customer support | No | – | – | No support function in the app. Review if one is added |
| Browsing History | No | – | – | Official pages open in Apple's Safari view. The app does not see what the user does there |
| Search History | No | – | – | No search |
| Identifiers: user ID, device ID | No | – | – | No account or device ID. The IP address is used only for the request limit, as a keyed code in memory. It is not written to a log, and S1 exempts an IP address that is not retained |
| Purchases | No | – | – | No purchases. Review with "Support the app" |
| Usage Data: product interaction, advertising, other | No | – | – | Counters are planned for the phone only. Data processed only on the device is not collected. **Any sending of counts changes this row** |
| Diagnostics: crash, performance | No | – | – | No crash tool of ours. If we use Apple's crash reports or App Analytics, S1 says to state what we collect from them. Founder decides |
| Surroundings, Body | No | – | – | Not used |
| Other Data | No | – | – | Page count and format version belong to the letter request |

The optional-disclosure exception in S1 does not fit: explaining a letter is the app's main function, and the exception is for rare, optional cases outside it.

## 5. Listing text: not an official service

### English

> Brevhjelp is a private app. It is not an official service and is not connected to NAV, Skatteetaten, UDI, Helfo or any other public office.
>
> The app uses AI to explain letters. The explanation can be wrong. Always compare it with the letter. Brevhjelp does not give legal, medical or financial advice. For questions about your case, contact the sender of the letter.
>
> The photo stays on your phone. When you choose to send, the letter text goes to an AI service in the EU to be explained. The app removes the ID numbers it finds first, but names and other details can still be in the text. We do not keep the letter text on our server.

### Bokmål

> Brevhjelp er en privat app. Den er ikke en offentlig tjeneste og har ingen tilknytning til NAV, Skatteetaten, UDI, Helfo eller andre offentlige kontorer.
>
> Appen bruker KI til å forklare brev. Forklaringen kan være feil. Sammenlign alltid med brevet. Brevhjelp gir ikke juridiske, medisinske eller økonomiske råd. Kontakt avsenderen av brevet hvis du har spørsmål om saken din.
>
> Bildet blir på telefonen din. Når du velger å sende, går brevteksten til en KI-tjeneste i EU for å bli forklart. Appen fjerner først ID-numrene den finner, men navn og andre opplysninger kan fortsatt stå i teksten. Vi lagrer ikke brevteksten på serveren vår.

### Somali

Founder writes or approves.

"In the EU" is true once V1 is confirmed. The photo claim needs the phone test V-C.

### Rules for the whole listing

- Put the first paragraph near the top of the description, not at the end.
- No agency name in the app name, subtitle or keywords. An agency name may appear only in the "not connected" sentence or as an example of a sender.
- No agency logo, colours, coat of arms or copied letter layout in the icon or screenshots.
- Screenshots use the synthetic letters only, with no real names or numbers.
- Do not write "official", "approved", "secure" or "anonymous". The letter text can contain a name.
- Do not write "never miss a deadline", "know your rights" or "what you should do". The app explains and does not advise.
- Do not write "all ID numbers are removed".
- Do not write "Data stays on your phone". Only the photo and the full text do.

These follow S3: 2.3.1 (accurate marketing), 4.1 (no impersonation) and 5.2.1 (no misleading names or metadata).

## 6. App Review points beyond the labels

| Point | Today | Needed |
|---|---|---|
| **Third-party AI (5.1.2(i)).** Before sharing personal data with third parties, including third-party AI, the app must say so clearly and get explicit permission | The copy says "This is what will be sent". It does not name the receiver. `redact.sensitive_note` is empty and is never shown | Required: a clear line before the send button that the text goes to an outside AI service, and explicit permission. Founder or lawyer decides if the tap is enough. Naming the service is prudent; the guideline does not expressly require it |
| **Who submits the app (5.1.1(ix)).** Arguable, not listed. The named examples do not include public letters. A separate part covers apps that require sensitive user information, without defining it, and says they "should" come from a legal entity | The decision of 2026-12-21 is an individual, with an individual Apple account | A question for Apple: does this apply to an app that explains letters? The choice between individual and company stays with the founder. A change also affects the AWS agreement, DPIA and policy |
| **Privacy policy (5.1.1(i)).** A link in App Store Connect and an easy place in the app | A page in the app is planned. No public address exists | A public web page with the same text |
| **Review notes** | None | Explain the flow and give Apple a synthetic letter to scan. Never a real one |

## 7. Age rating

Draft answers to the questionnaire (S4). The app must be complete before they are final.

| Topic | Draft answer | Note |
|---|---|---|
| Parental controls, age assurance | No | The app does not check age |
| Unrestricted web access | No | Fixed list of official pages, no address field. Links on those pages can lead further, so confirm this with Apple if in doubt |
| User-generated content, social media, chat | No | Nothing is shared between users, and there is no chat with the AI |
| Advertising | No | |
| **Medical or treatment information** | **Infrequent (cautious)** | The app gives no medical advice, but it can restate health details from a letter. S4 places infrequent medical information at 13+ |
| Health or wellness topics | No | No lifestyle advice |
| Mature themes, violence, sex, drugs, gambling | None as app content | A letter could mention a serious topic. That is the user's own letter |

- The expected result is **13+**.
- The app copy says "Brevhjelp is for adults". Apple allows a higher rating than the calculated one. **18+** matches that sentence best, but may stop teenagers who help their parents. Founder decides.
- S4 has no question about AI in the part that was read.
- Do not choose Made for Kids.

## 8. Privacy manifest (`PrivacyInfo.xcprivacy`)

**No such file exists in the repository.** It must be added to the app target before release. This table is a proposal; no file was created.

| Key | Proposed value | Why |
|---|---|---|
| `NSPrivacyTracking` | `false` | No tracking |
| `NSPrivacyTrackingDomains` | Empty | None |
| `NSPrivacyCollectedDataTypes`, item 1 | `NSPrivacyCollectedDataTypeOtherUserContent`, linked `true`, tracking `false`, purpose `NSPrivacyCollectedDataTypePurposeAppFunctionality` | Must match section 4 |
| `NSPrivacyCollectedDataTypes`, item 2 | Other Diagnostic Data, linked `false`, tracking `false`, same purpose. Take the exact type name from Xcode's list | Must match section 4 |
| `NSPrivacyAccessedAPITypes` | `NSPrivacyAccessedAPICategoryUserDefaults`, reason `CA92.1` (data only this app can access) | `ContainerPurge.swift` uses `UserDefaults` now. Settings and counters will use it in Phase 10 |

Search of `App/` and `DocumentCore/Sources/` on `phase-10`:

- No file dates, disk space, boot time or active keyboard calls were found.
- `RecordStore.swift` checks whether files exist and sets the backup exclusion. It does not read file dates.
- The planned "time to first result" timer must be checked when it is written. Some clock calls need a boot-time reason. Plain dates do not.
- There are no outside packages, so no other manifests are needed. `DocumentCore` is our own code; check in Xcode's privacy report that the app's manifest covers it in the release build.

## 9. Check of the code against the labels

| Check | Result |
|---|---|
| Other places that send data | None. `ExplainClient` is the only network client |
| Fields sent | `schema_version`, `text`, `page_count`. Matches |
| Fixed headers, no cookies | Matches (`ExplainClient.swift`) |
| Outside packages, analytics, ads | None. Matches |
| Letter text in app logs | The log accepts fixed text and whole numbers only. Matches |
| Letter text or IP in our server log | No. Ten fixed fields. Matches, not tested live |
| Log retention | 7 days. On a cautious reading this does not fit "Data Not Collected". Judged separately from the letter text |
| AI service keeps nothing | **Not supported by the code.** No code sets or checks retention mode `none`, and the founder checklist does not list it |
| Text sent once | **Not exact.** The proxy can call the AI up to four times for one tap. This does not change the label |
| ID numbers always removed | **Not supported.** The rule can miss one. A known miss is fixed on branch `phase-10-9d`, not merged when this was written |
| Counts stay on the phone | Nothing sends them. They can be in the user's own phone backup, which we cannot access |
| Letter is read on the phone only | Expected, but the phone test V-C has not been run |
| Permission before third-party AI | The send screen is not built, and the current copy does not name the receiver |
| Release build | The server address is empty and the app has no screens yet, so the release build cannot be checked |

## 10. When to review the labels again

- V1–V11 are answered, or the canary test has run live.
- Any new field, log field, log time, AI provider, server or outside package.
- Counts are sent, a support form is added, or "Support the app" gets a payment.
- Every release, together with the leak audit in Phase 11 and Phase 14.

## 11. Decisions for the founder

1. **Letter text:** accept the cautious answer "collected and linked" for the first release?
2. **Server log:** declare it as Other Diagnostic Data (recommended), or ask Apple whether it is needed?
3. **Health, financial and sensitive information:** is Other User Content enough, or should these be declared too? Ask a lawyer or Apple.
4. **Individual or company:** ask Apple whether 5.1.1(ix) applies, then choose. Ask early, because a change affects the AWS agreement and the DPIA.
5. **AI permission:** approve a line on the send screen that says the text goes to an outside AI service (required), and choose whether to name it (prudent). Somali: Founder writes or approves.
6. **Retention mode `none`:** add it to the founder checklist, and choose whether a deploy check must prove it.
7. **Age rating:** 13+ or 18+?
8. **Apple crash reports and App Analytics:** will you use them? If yes, the diagnostics and usage rows change.
9. **Listing text:** approve the English and bokmål versions, and write or approve the Somali.
10. **Public web page** for the privacy policy, and a support address.
11. **Privacy manifest:** approve adding the file as a build task in Phase 10 or 11.
