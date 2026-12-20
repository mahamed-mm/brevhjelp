# Brevhjelp mockups: copy strings

Status: Phase 6 draft, 2026-12-20. Owner: ui-designer.
**The single source every mockup copies from.** Do not write copy inside a
mockup that is not in this file; add the row here first.

`[SO: needs founder review]` applies to **every** cell in the SO column.
The Somali is my plain-register draft. It is not checked by a Somali
speaker and I do not claim it is correct. Status `proposed` means exactly
that: nobody has approved it. Only the founder approves Somali (decision
2026-12-20, `docs/somali-review-terms.md`); somali-language-reviewer may
flag, never approve.

Sources: the copy-slot tables in `design/screens.md` section 2 (keys are
authoritative, decision 2026-12-20 row "screens.md is the authority for
copy-slot keys"), with the English placeholders changed in
`design/design-system.md` section 9 applied (latest wins), plus the new
slots in design-system 9. Rows marked **new (ui-designer)** are keys I had
to add for Phase 6 because a visible or spoken string had no slot; they
need product-planner to adopt them into screens.md.

## Rules for using this file

- Copy the cell text exactly. Keep `{placeholders}` and fill them with the
  running example (below), never with real data.
- Every Somali element in a mockup carries `lang="so"` and
  `data-so-review="pending"`. Norwegian letter text and quotes carry
  `lang="nb" dir="ltr"`.
- Proper names stay as printed: NAV, Skatteetaten, UDI, Helfo, Brevhjelp,
  kommune. Endonyms are fixed: Soomaali, Norsk, English.
- Dates: Somali UI uses the numeric form `23.01.2027` (design-system 3.5,
  founder D-5). Norwegian `23. januar 2027`. English `23 January 2027`.
  Digits are always Latin.
- Quotation marks around letter quotes are drawn by the component
  (`.source-quote__text`), never typed into a string.
- No string may advise. Each row was checked against "the app explains,
  it never advises": imperatives appear only where they describe using the
  app (Tap, Open Settings) or restate the letter under "The letter says".

## The six public-sector terms (one Somali rendering each)

Used consistently in every SO cell below. In running text (summaries and
"what the letter says" items) the Norwegian word follows in brackets on
first use: `go'aan (vedtak)`. In short UI labels the Somali word stands
alone unless the label is the letter-type label, which always carries the
Norwegian word because it is printed on the paper.

| Norwegian | English placeholder | Somali draft | Note for the founder |
|---|---|---|---|
| vedtak | decision | go'aan | Same as the evals anchor (`evals/README.md` 3.4). |
| varsel | notice | ogeysiis | **Differs from the evals anchor**, which uses *digniin* (warning). I chose *ogeysiis* because a varsel is often a neutral advance notice and *digniin* may alarm. One of the two must win project-wide. |
| krav | request for payment | dalab (dalab lacag bixin when it is a payment) | Plain "demand/request". Founder to say whether *dalab* reads as too soft for an inkasso krav. |
| frist | deadline | waqti kama dambays ah (label form: Waqtiga kama dambaysta ah) | Same as the evals anchor. Spelling *waqti* used throughout (not *wakhti*). Long at AX5. |
| klage | complaint / complain | cabasho (verb: cabasho ka gudbin) | Same as the evals anchor. Founder to decide whether *rafcaan* (appeal) is clearer for a klage on a vedtak. |
| innkalling | invitation to a meeting or appointment | casuumad | *Casuumad* may sound social (party invitation); *yeedhmo* is an alternative. Founder to choose. |

## Copy slots

| key | EN | NB | SO (draft) | status |
|---|---|---|---|---|
| **2.1 Language Select** | | | | |
| `lang.heading` | Choose your language | Velg språk | Dooro luqaddaada | proposed |
| `lang.option.so` | Soomaali | Soomaali | Soomaali | proposed · fixed endonym, founder confirms spelling |
| `lang.option.nb` | Norsk | Norsk | Norsk | proposed · fixed endonym |
| `lang.option.en` | English | English | English | proposed · fixed endonym |
| `lang.continue` | Continue | Fortsett | Sii wad | proposed |
| `lang.a11y.selected` | Selected | Valgt | La doortay | proposed · VoiceOver only |
| `lang.a11y.current` | Current language | Språket du bruker nå | Luqadda hadda | proposed · VoiceOver only |
| **2.2 Privacy Promise** | | | | |
| `privacy.heading` | What happens to your letter | Hva skjer med brevet ditt | Waxa ku dhacaya warqaddaada | proposed |
| `privacy.row1` | Your letter is read on your phone. | Brevet ditt blir lest på telefonen din. | Warqaddaada waxaa lagu akhriyaa taleefankaaga. | proposed |
| `privacy.row2` | ID numbers are removed on your phone before anything is sent. | ID-nummer blir fjernet på telefonen før noe blir sendt. | Lambarrada aqoonsiga waxaa laga saaraa taleefankaaga ka hor inta aan waxba la dirin. | proposed |
| `privacy.row3` | We do not store your letter. The text is sent only to explain it and is not used for training. | Vi lagrer ikke brevet ditt. Teksten blir bare sendt for å forklare brevet, og den blir ikke brukt til trening. | Ma kaydinno warqaddaada. Qoraalka waxaa loo diraa oo keliya si loo sharxo, looma isticmaalo in lagu tababaro kombiyuutar. | proposed · [verify against provider DPA, Phase 4] |
| `privacy.row4` | The explanation is made by AI. It can be wrong. Always check it against the letter. | Forklaringen er laget av KI. Den kan være feil. Sammenlign alltid med brevet. | Sharraxaadda waxaa sameeya AI. Way khaldami kartaa. Had iyo jeer barbar dhig warqadda. | proposed |
| `privacy.footer` | Brevhjelp is for adults. | Brevhjelp er for voksne. | Brevhjelp waxaa loogu talagalay dadka waaweyn. | proposed · founder decision 2026-12-20: "Made by …" dropped from the footer; the maker is named in `about.body` before release |
| `privacy.policy_link` | Privacy policy | Personvernerklæring | Siyaasadda asturnaanta | proposed |
| `privacy.not_office` | Brevhjelp is not connected to NAV, Skatteetaten, UDI, Helfo or any public office. | Brevhjelp har ingen tilknytning til NAV, Skatteetaten, UDI, Helfo eller andre offentlige kontorer. | Brevhjelp xiriir lama laha NAV, Skatteetaten, UDI, Helfo ama xafiis dowladeed kale. | proposed · **new (ui-designer, p6-onboarding)**: the not-a-public-office line on Privacy Promise (F-7, privacy-review addendum S13); wording reuses the second sentence of `about.body` so one Somali phrasing covers both |
| `privacy.cta` | I understand | Jeg forstår | Waan fahmay | proposed |
| **2.3 Camera Primer** | | | | |
| `primer.app_name` | Brevhjelp | Brevhjelp | Brevhjelp | proposed · fixed, pending founder Q5 |
| `primer.sentence` | To read a letter, Brevhjelp needs the camera. The photo stays on your phone. | For å lese et brev trenger Brevhjelp kameraet. Bildet blir på telefonen din. | Si uu warqad u akhriyo, Brevhjelp wuxuu u baahan yahay kamarada. Sawirku taleefankaaga ayuu ku hadhayaa. | proposed |
| `primer.dialog_hint` | Your phone will ask you. Tap {ios_allow_word}. | Telefonen vil spørre deg. Trykk på {ios_allow_word}. | Taleefankaagu wuu ku weydiin doonaa. Taabo {ios_allow_word}. | proposed · token is the system's word, never translated |
| `primer.a11y.dialog_word` | The word on the button will be: {ios_allow_word} | Ordet på knappen blir: {ios_allow_word} | Erayga badhanka ku qoran wuxuu noqon doonaa: {ios_allow_word} | proposed · **new (ui-designer)**, VoiceOver only, from screens.md 2.3 Accessibility |
| `primer.camera_on` | Camera is on. | Kameraet er på. | Kamaradu way shaqaynaysaa. | proposed |
| `primer.cta` | Scan a letter | Skann et brev | Sawir warqad | proposed |
| `primer.not_now` | Not now | Ikke nå | Hadda maya | proposed |
| `primer.link.settings` | Settings | Innstillinger | Dejinta | proposed |
| `primer.link.history` | Saved letters | Lagrede brev | Warqadaha la kaydiyay | proposed |
| `system.ios_allow_word` | Allow | Tillat | (none: iOS has no Somali UI; the phone's own language is shown) | system string, not ours · **new (ui-designer, p6-onboarding)**: the value that fills `{ios_allow_word}` in the mocks. Mocks assume the phone is set to Norwegian and show `Tillat`. ios-architect to VERIFY the exact current iOS wording of the camera-permission button in nb and en |
| **2.4 Camera Denied** | | | | |
| `denied.sentence` | Brevhjelp can't open the camera yet. You can allow it in Settings. | Brevhjelp kan ikke åpne kameraet ennå. Du kan gi tilgang i Innstillinger. | Brevhjelp weli ma furi karo kamarada. Waxaad ku oggolaan kartaa Dejinta. | proposed |
| `denied.step1` | Open Settings | Åpne Innstillinger | Fur Dejinta | proposed |
| `denied.step2` | Tap Camera | Trykk på Kamera | Taabo Kamarada | proposed · the iOS row is in the phone language |
| `denied.step3` | Turn it on | Slå den på | Shid | proposed |
| `denied.manual_heading` | Open the Settings app yourself and find Brevhjelp. | Åpne Innstillinger-appen selv og finn Brevhjelp. | Adigu fur barnaamijka Dejinta oo raadi Brevhjelp. | proposed |
| `denied.cta` | Open Settings | Åpne Innstillinger | Fur Dejinta | proposed |
| `denied.not_now` | Not now | Ikke nå | Hadda maya | proposed |
| `denied.a11y.step` | Step {n} of {total} | Steg {n} av {total} | Tallaabada {n} ee {total} | proposed · VoiceOver only |
| **2.5 Scanner and Multi-page prompt** | | | | |
| `scanner.blur_banner` | The photo is blurry. Hold still and try more light. | Bildet er uklart. Hold telefonen stille og prøv mer lys. | Sawirku ma cadda. Taleefanka ha dhaqaajin, isku dayna iftiin badan. | proposed |
| `scanner.blur_banner_short` | Blurry. Hold still. | Uklart. Hold stille. | Ma cadda. Ha dhaqaajin. | proposed · new slot (design-system 9); only if the live banner survives P5-1 |
| `multipage.question` | Does the letter have more pages? | Har brevet flere sider? | Warqaddu bogag kale ma leedahay? | proposed |
| `multipage.count` (one) | {n} page so far. | {n} side så langt. | {n} bog ilaa hadda. | proposed · Somali plural rule is founder F-8 |
| `multipage.count` (other) | {n} pages so far. | {n} sider så langt. | {n} bog ilaa hadda. | proposed · Somali plural rule is founder F-8 |
| `multipage.instruction` | Take the pages in order, front page first. | Ta sidene i rekkefølge, forsiden først. | Bogagga u sawir si isku xigta, bogga hore marka hore. | proposed |
| `multipage.softcap` | That is a lot of pages. Brevhjelp works best with the first pages, where the decision and dates usually are. | Det er mange sider. Brevhjelp fungerer best med de første sidene, der vedtaket og datoene vanligvis står. | Taasi waa bogag badan. Brevhjelp wuxuu si fiican ugu shaqeeyaa bogagga hore, halkaas oo go'aanka iyo taariikhaha badanaa ku qoran yihiin. | proposed |
| `multipage.done` | Done | Ferdig | Dhammaatay | proposed |
| `multipage.add` | Add page | Legg til side | Ku dar bog | proposed |
| `multipage.retake` | Take again | Ta på nytt | Mar kale sawir | proposed |
| `multipage.start_over` | Start over | Begynn på nytt | Bilow mar kale | proposed |
| `pageactions.retake` | Take again | Ta på nytt | Mar kale sawir | proposed |
| `pageactions.remove` | Remove this page | Fjern denne siden | Ka saar boggan | proposed |
| `pageactions.cancel` | Cancel | Avbryt | Ka noqo | proposed |
| `page.marker` | Page {n} | Side {n} | Bogga {n} | proposed |
| `page.a11y.thumb` | Page {n} of {total}, tap for options | Side {n} av {total}, trykk for valg | Bogga {n} ee {total}, taabo si aad u aragto doorashooyinka | proposed · VoiceOver only |
| `ocr.reading` | Reading the letter… | Leser brevet … | Warqadda ayaa la akhrinayaa… | proposed |
| `system.scanner_cancel` | Cancel | Avbryt | (none: system UI in the phone's language) | system string, not ours · **new (ui-designer, p6-onboarding)**: the Cancel control VisionKit draws on the Scanner, shown in the mocks only to depict the system top bar. Phone assumed Norwegian. ios-architect to VERIFY which language VisionKit uses when the app's UI language is Somali (iOS has no Somali localisation) |
| **2.6 Text Review and Full text viewer** | | | | |
| `review.status` | Nothing has been sent yet. | Ingenting er sendt ennå. | Weli waxba lama dirin. | proposed |
| `review.heading` | Did we read this right? | Leste vi dette riktig? | Si sax ah ma u akhrinnay? | proposed |
| `review.label.sender` | From | Fra | Ka yimid | proposed |
| `review.label.date` | Letter date | Brevets dato | Taariikhda warqadda | proposed |
| `review.label.date_sentence` | A sentence with a date | En setning med en dato | Jumlad taariikh leh | proposed |
| `review.not_found` | Not found | Ikke funnet | Lama helin | proposed |
| `badge.check_this` | Check this | Sjekk dette | Hubi tan | proposed · shared |
| `original.pill` | Letter text | Brevteksten | Qoraalka warqadda | proposed · shared |
| `review.yes` | Yes, this is right | Ja, dette er riktig | Haa, tani waa sax | proposed |
| `review.no` | No, scan again | Nei, skann på nytt | Maya, mar kale sawir | proposed |
| `fulltext.heading` | Letter text, page {n} of {total} | Brevteksten, side {n} av {total} | Qoraalka warqadda, bogga {n} ee {total} | proposed |
| `fulltext.photo_a11y` | Photo of page {n} | Bilde av side {n} | Sawirka bogga {n} | proposed · VoiceOver only |
| `fulltext.close` | Close | Lukk | Xir | proposed |
| `a11y.hint.original_pill` | Opens the letter text | Åpner brevteksten | Wuxuu furayaa qoraalka warqadda | proposed · **new (ui-designer)**, VoiceOver hint from design-system 6.14 |
| **2.7 Redaction Preview** | | | | |
| `redact.heading` | This is what will be sent. | Dette blir sendt. | Tan ayaa la diri doonaa. | proposed |
| `redact.count.some` (one) | We removed {n} ID number. | Vi fjernet {n} ID-nummer. | Waxaan saarnay {n} lambar aqoonsi. | proposed · plural rule F-8 |
| `redact.count.some` (other) | We removed {n} ID numbers. | Vi fjernet {n} ID-nummer. | Waxaan saarnay {n} lambar aqoonsi. | proposed · plural rule F-8 |
| `redact.count.none` | We found no ID number in this letter. | Vi fant ikke noe ID-nummer i dette brevet. | Warqaddan kuma aannaan helin lambar aqoonsi. | proposed |
| `redact.stays` | Stays on your phone: the photo. | Blir på telefonen din: bildet. | Taleefankaaga ku hadhaya: sawirka. | proposed |
| `redact.sent` | Is sent: the text below. | Blir sendt: teksten under. | La dirayo: qoraalka hoose. | proposed |
| `redact.chip` | ID number removed | ID-nummer fjernet | Lambarka aqoonsiga waa la saaray | proposed · shared; one of the AX5 long-string tests |
| `redact.reminder_none` | Names, addresses and amounts are still in the text. Read it before you send. | Navn, adresser og beløp står fortsatt i teksten. Les den før du sender. | Magacyada, cinwaannada iyo lacagaha weli qoraalka ayay ku jiraan. Akhri ka hor intaadan dirin. | proposed |
| `redact.sensitive_note` | (empty, reserved) | (tom, reservert) | (bannaan, la keydiyay) | reserved · no copy until DPIA legal question 3 is answered; leave room for two lines |
| `redact.jump` | Jump to the Send button | Gå til Send-knappen | U bood badhanka Dir | proposed · **founder flag:** this names the Send button "Dir", but the button itself (`redact.cta`) reads "U dir si loo sharxo". A reader looking for a button labelled "Dir" will not find one. Founder chooses the name; Somali left unchanged here |
| `redact.cta` | Send for explanation | Send for forklaring | U dir si loo sharxo | proposed |
| `redact.back` | Back | Tilbake | Dib u noqo | proposed |
| `a11y.hint.send` | Sends the text shown above to be explained | Sender teksten over for å bli forklart | Wuxuu dirayaa qoraalka kore si loo sharxo | proposed · **new (ui-designer)**, VoiceOver hint from design-system 6.1 |
| **2.8 Processing** | | | | |
| `processing.sending` | Sending the text… | Sender teksten … | Qoraalka ayaa la dirayaa… | proposed · **new (privacy review F6-2)**: neutral line shown and announced on arrival at Processing, until the client reports that bytes were sent; only then does `processing.reassure.*` replace it (DPIA R-26) |
| `processing.reassure.some` | Sent without your ID number. | Sendt uten ID-nummeret ditt. | Waa la diray, lambarkaaga aqoonsi la'aantiis. | proposed |
| `processing.reassure.none` | Sent. No ID number was found in this letter. | Sendt. Det ble ikke funnet noe ID-nummer i dette brevet. | Waa la diray. Warqaddan lambar aqoonsi lagama helin. | proposed |
| `processing.wait` | This usually takes under a minute. | Dette tar vanligvis under ett minutt. | Tani badanaa waxay qaadataa wax ka yar hal daqiiqo. | proposed |
| `processing.stop` | Stop and go back | Stopp og gå tilbake | Jooji oo dib u noqo | proposed · founder Q-A4 |
| `processing.a11y.progress` | Explaining the letter | Forklarer brevet | Warqadda ayaa la sharxayaa | proposed · VoiceOver only |
| `processing.a11y.stopped` | Stopped. Nothing was saved. | Stoppet. Ingenting ble lagret. | Waa la joojiyay. Waxba lama kaydin. | proposed · VoiceOver only |
| `processing.error.offline` | No internet connection. Your letter has not left your phone. Try again when you are connected. | Ingen internettforbindelse. Brevet ditt har ikke forlatt telefonen. Prøv igjen når du er tilkoblet. | Internet ma jiro. Warqaddaadu kama bixin taleefankaaga. Isku day mar kale marka aad internet hesho. | proposed |
| `processing.error.offline_title` | No internet connection. | Ingen internettforbindelse. | Internet ma jiro. | proposed — split of processing.error.offline (lead, Phase 6) |
| `processing.error.offline_body` | Your letter has not left your phone. Try again when you are connected. | Brevet ditt har ikke forlatt telefonen. Prøv igjen når du er tilkoblet. | Warqaddaadu kama bixin taleefankaaga. Isku day mar kale marka aad internet hesho. | proposed — split; shown only when zero bytes were sent (R-26) |
| `processing.error.server` | (retired) | (utgått) | (la joojiyay) | retired · split into `processing.error.server_title` and `processing.error.server_body` (a11y review Phase 6: one idea per Title 2 heading). Do not use |
| `processing.error.server_title` | We couldn't reach the service. | Vi fikk ikke kontakt med tjenesten. | Adeegga lama gaari karin. | proposed · Error Card heading (Title 2) |
| `processing.error.server_body` | Nothing was saved. | Ingenting ble lagret. | Waxba lama kaydin. | proposed · Error Card Body sentence under the heading, above `processing.error.retry_note` |
| `processing.error.retry_note` | Try again sends the same text again. | «Prøv igjen» sender den samme teksten en gang til. | "Isku day mar kale" wuxuu mar kale dirayaa isla qoraalkii. | proposed |
| `processing.error.retry` | Try again | Prøv igjen | Isku day mar kale | proposed |
| `processing.error.back` | Back to the letter | Tilbake til brevet | Ku noqo warqadda | proposed |
| **2.9 Result** | | | | |
| `result.disclosure` | Made by AI. It can be wrong. Compare it with the letter text below. | Laget av KI. Det kan være feil. Sammenlign med brevteksten under. | Waxaa sameeyay AI. Way khaldami kartaa. Barbar dhig qoraalka warqadda ee hoose. | proposed |
| `a11y.hint.disclosure` | Opens an explanation of how the result was made | Åpner en forklaring av hvordan resultatet ble laget | Wuxuu furayaa sharraxaad ku saabsan sida natiijada loo sameeyay | proposed · **new (ui-designer)**, VoiceOver hint from design-system 6.11 |
| `result.saved_on` | Saved on {date} | Lagret {date} | La kaydiyay {date} | proposed |
| `result.lang.header` | Language of the explanation | Språk for forklaringen | Luqadda sharraxaadda | proposed · new slot (design-system 9) |
| `result.lang.so` / `.nb` / `.en` | Soomaali / Norsk / English | Soomaali / Norsk / English | Soomaali / Norsk / English | proposed · fixed endonyms |
| `result.sender_type` | From {sender}. This is {letter_type_label}. | Fra {sender}. Dette er {letter_type_label}. | Waxaa soo diray {sender}. Tani waa {letter_type_label}. | proposed |
| `result.label.type` | Letter type | Type brev | Nooca warqadda | proposed · **new (ui-designer)**: label of the second read-back row on Result when `sender` or `letter_type` is uncertain (screens.md 2.9 block 5, design-system 6.10). The first row reuses `review.label.sender` ("From"). Value: the `type.*` label |
| `type.vedtak` | a decision (vedtak) | en avgjørelse (vedtak) | go'aan (vedtak) | proposed |
| `type.varsel` | a notice (varsel) | en beskjed på forhånd (varsel) | ogeysiis (varsel) | proposed |
| `type.krav` | a request for payment (krav) | et krav om å betale (krav) | dalab lacag bixin (krav) | proposed |
| `type.informasjon` | information (informasjon) | et brev med informasjon (informasjon) | macluumaad (informasjon) | proposed |
| `type.innkalling` | an invitation to a meeting or appointment (innkalling) | et brev om et møte eller en time (innkalling) | casuumad kulan ama ballan (innkalling) | proposed |
| `type.annet` | a letter; we are not sure of the type | et brev; vi er ikke sikre på hva slags | warqad; ma hubno nooca ay tahay | proposed |
| `result.summary_label` | Explanation, made by AI | Forklaring, laget av KI | Sharraxaad, waxaa sameeyay AI | proposed |
| `result.number_removed` | [number removed] | [nummer fjernet] | [lambar waa la saaray] | proposed · **scope (privacy review F6-4):** used only inside AI text (`summary_*` and what-the-letter-says item text) where the proxy has blanked a digit run of 10 or more (`digits_blanked`, DPIA R-22). Plain inline text in the paragraph. Never used for ID numbers, which are removed on the phone and shown only as the Redaction Chip; never a stand-in for the Redaction Chip; never inside letter text or a Source Quote Block. The blanked run may have been a KID or account number, so the label must not say "ID". Reviewer suggests EN "[long number left out]"; product-planner to decide the English, founder the Somali |
| `deadline.label` | Deadline | Frist | Waqtiga kama dambaysta ah | proposed · founder: add "(frist)"? |
| `deadline.anchor_label` | The letter's date: | Brevets dato: | Taariikhda warqadda: | proposed · founder Q-A5 |
| `quote.from_letter` | From the letter: | Fra brevet: | Warqadda waxaa ku qoran: | proposed · shared |
| `deadline.none` | We did not find a deadline in this letter. Check the letter. | Vi fant ingen frist i dette brevet. Se i brevet. | Warqaddan kuma aannaan helin waqti kama dambays ah. Eeg warqadda. | proposed |
| `deadline.period_label` | The letter gives a time limit: | Brevet oppgir en frist: | Warqaddu waxay sheegaysaa waqti kama dambays ah: | proposed · conditional, only if founder picks the 4th banner state (F-9) |
| `result.asks.label` | What the letter says | Hva brevet sier | Waxa warqaddu sheegayso | proposed |
| `result.asks.none` | We found no request in this letter. | Vi fant ingen forespørsel i dette brevet. | Warqaddan kuma aannaan helin wax laga codsanayo. | proposed |
| `contact.label` | Contact {sender} | Kontakt {sender} | La xiriir {sender} | proposed |
| `contact.call` | Call {number} | Ring {number} | Wac {number} | proposed · shared |
| `contact.none` | We did not find a phone number in this letter. It is usually printed at the top of the letter. | Vi fant ikke noe telefonnummer i dette brevet. Det står vanligvis øverst i brevet. | Warqaddan kuma aannaan helin lambar taleefan. Badanaa wuxuu ku qoran yahay xagga sare ee warqadda. | proposed |
| `link.row` | Open {domain} | Åpne {domain} | Fur {domain} | proposed · shared |
| `link.note` | Opens in the browser. Your letter is not sent. | Åpnes i nettleseren. Brevet ditt blir ikke sendt. | Wuxuu ku furmayaa biraawsarka. Warqaddaada lama dirayo. | proposed |
| `original.heading` | Letter text, as we read it | Brevteksten, slik vi leste den | Qoraalka warqadda, sidii aan u akhrinnay | proposed |
| `feedback.question` | Did this help you understand the letter? | Hjalp dette deg å forstå brevet? | Tani ma kaa caawisay inaad fahanto warqadda? | proposed |
| `feedback.yes` | Yes | Ja | Haa | proposed |
| `feedback.partly` | Partly | Delvis | Qayb ahaan | proposed |
| `feedback.no` | No | Nei | Maya | proposed |
| `feedback.skip` | Not now | Ikke nå | Hadda maya | proposed |
| `feedback.thanks` | Thank you. | Takk. | Mahadsanid. | proposed · new slot (design-system 9), pending founder Q20 |
| `result.done` | Done | Ferdig | Dhammaatay | proposed · shared |
| `result.keep` | Keep this letter | Behold dette brevet | Kaydi warqaddan | proposed |
| `result.delete` | Delete this | Slett dette | Tirtir tan | proposed |
| `confirm.delete_one.title` | Delete this letter? | Vil du slette dette brevet? | Ma tirtiraysaa warqaddan? | proposed |
| `confirm.delete` | Delete | Slett | Tirtir | proposed · shared |
| `confirm.cancel` | Cancel | Avbryt | Ka noqo | proposed · shared |
| `aisheet.heading` | About the explanation | Om forklaringen | Ku saabsan sharraxaadda | proposed |
| `aisheet.row1` | The explanation is made by a computer program (AI), not by a person. | Forklaringen er laget av et dataprogram (KI), ikke av et menneske. | Sharraxaadda waxaa sameeyay barnaamij kombiyuutar (AI), ma aha qof. | proposed |
| `aisheet.row2` | It can misread the letter or get something wrong. | Det kan lese brevet feil eller ta feil. | Waxaa dhici karta inuu warqadda si khaldan u akhriyo ama uu wax ku khaldamo. | proposed |
| `aisheet.row3` | It is not legal advice. The letter itself and the sender decide what the letter means. | Det er ikke juridisk rådgivning. Det er brevet selv og avsenderen som bestemmer hva brevet betyr. | Ma aha talo sharci. Warqadda lafteeda iyo cidda soo dirtay ayaa go'aamiya waxa warqaddu ka dhigan tahay. | proposed |
| `aisheet.row4` | Compare the explanation with the letter text. You can open it at any time. | Sammenlign forklaringen med brevteksten. Du kan åpne den når som helst. | Sharraxaadda barbar dhig qoraalka warqadda. Waad furi kartaa waqti kasta. | proposed · product-planner to add the counting sentence (design-system 9) |
| `aisheet.cta` | I understand | Jeg forstår | Waan fahmay | proposed |
| **2.10 Result Low Confidence** | | | | |
| `low.heading.a` | We're not sure what this letter means. | Vi er ikke sikre på hva dette brevet betyr. | Ma hubno waxa warqaddani ka dhigan tahay. | proposed |
| `low.subline.a` | Contact {sender} to be sure. | Kontakt {sender} for å være sikker. | La xiriir {sender} si aad u hubiso. | proposed |
| `low.subline.a_unknown` | Contact the sender to be sure. | Kontakt avsenderen for å være sikker. | La xiriir cidda soo dirtay si aad u hubiso. | proposed |
| `low.understood_label` | What we could read | Det vi klarte å lese | Waxa aan akhrin karnay | proposed |
| `low.from` | From {sender}. | Fra {sender}. | Waxaa soo diray {sender}. | proposed |
| `low.date` | Letter date: {date} | Brevets dato: {date} | Taariikhda warqadda: {date} | proposed |
| `low.heading.b` | We understood who sent this, but not the deadline. | Vi forsto hvem som sendte dette, men ikke fristen. | Waxaan fahannay cidda soo dirtay, laakiin ma fahmin waqtiga kama dambaysta ah. | proposed |
| `deadline.uncertain` | We could not find a deadline sentence. Letters like this often have one. Check the letter or ask {sender}. | Vi fant ikke en setning med frist. Brev som dette har ofte en. Se i brevet eller spør {sender}. | Ma aannaan helin jumlad sheegaysa waqti kama dambays ah. Warqadaha noocan ah badanaa mid bay leeyihiin. Eeg warqadda ama weydii {sender}. | proposed |
| `low.no_contact` | The phone number is usually printed at the top of the letter. | Telefonnummeret står vanligvis øverst i brevet. | Lambarka taleefanka badanaa wuxuu ku qoran yahay xagga sare ee warqadda. | proposed |
| `low.pick_sender` | Who sent the letter? | Hvem sendte brevet? | Yaa soo diray warqadda? | proposed |
| `low.scan_again` | Scan again | Skann på nytt | Mar kale sawir | proposed |
| `badge.not_sure` | Not sure | Usikker | Lama hubo | proposed · shared |
| **2.11 Error Unreadable and Sender picker** | | | | |
| `unread.heading` | We couldn't read this photo. | Vi klarte ikke å lese dette bildet. | Ma aannaan akhrin karin sawirkan. | proposed |
| `unread.tip1` | Use more light. Near a window or a lamp. | Bruk mer lys. Nær et vindu eller en lampe. | Isticmaal iftiin badan. Daaqad ama nal u dhow. | proposed |
| `unread.tip2` | Hold the phone still until the outline locks onto the page. | Hold telefonen stille til rammen låser seg på siden. | Taleefanka si deggan u hay ilaa xariiqdu ay ku dhegto bogga. | proposed · wording pending P5-7 |
| `unread.tip3` | Keep the whole page in the picture. | Ha hele siden med i bildet. | Bogga oo dhan sawirka ku dhex hay. | proposed |
| `unread.tip4` | You can also ask someone to hold the letter flat while you take the photo. | Du kan også be noen holde brevet flatt mens du tar bildet. | Waxaad sidoo kale qof ka codsan kartaa inuu warqadda si siman u qabto inta aad sawirayso. | proposed |
| `unread.retry` | Try again | Prøv igjen | Isku day mar kale | proposed |
| `unread.cant` | I can't take a better photo | Jeg klarer ikke å ta et bedre bilde | Ma qaadi karo sawir ka fiican | proposed |
| `unread.close` | Close | Lukk | Xir | proposed |
| `picker.heading` | Who sent the letter? | Hvem sendte brevet? | Yaa soo diray warqadda? | proposed |
| `picker.hint` | Look at the logo at the top of the letter. | Se på logoen øverst i brevet. | Eeg astaanta xagga sare ee warqadda. | proposed |
| `picker.nav` / `.skatt` / `.udi` / `.helfo` | NAV / Skatteetaten / UDI / Helfo | NAV / Skatteetaten / UDI / Helfo | NAV / Skatteetaten / UDI / Helfo | proposed · fixed proper names |
| `picker.kommune` | My kommune | Kommunen min | Kommune-kayga | proposed · unsure of the possessive on a loan word |
| `picker.bank` | A bank or debt collector | En bank eller et inkassoselskap | Bangi ama shirkad deyn soo ururisa (inkasso) | proposed |
| `picker.unknown` | I don't know | Jeg vet ikke | Ma garanayo | proposed |
| `picker.provenance` | This number and link come from Brevhjelp's list of official senders, not from your letter. | Dette nummeret og denne lenken kommer fra Brevhjelps liste over offentlige avsendere, ikke fra brevet ditt. | Lambarkan iyo linkigan waxay ka yimaadeen liiska Brevhjelp ee hay'adaha rasmiga ah, kamana iman warqaddaada. | proposed |
| `picker.fallback` | The phone number is usually printed at the top of the letter. You can also ask someone you trust to read it with you. | Telefonnummeret står vanligvis øverst i brevet. Du kan også be noen du stoler på om å lese det sammen med deg. | Lambarka taleefanka badanaa wuxuu ku qoran yahay xagga sare ee warqadda. Waxaad sidoo kale ka codsan kartaa qof aad aaminsan tahay inuu kula akhriyo. | proposed |
| `picker.back` | Back to the list | Tilbake til listen | Ku noqo liiska | proposed |
| **2.12 History** | | | | |
| `history.title` | Saved letters | Lagrede brev | Warqadaha la kaydiyay | proposed |
| `history.storage_line` | Saved on this phone only. We cannot see them. | Lagret bare på denne telefonen. Vi kan ikke se dem. | Waxay ku kaydsan yihiin taleefankan oo keliya. Ma arki karno. | proposed |
| `history.row.saved` | Saved {date} | Lagret {date} | La kaydiyay {date} | proposed |
| `history.row.letter_date` | Letter date {date} | Brevets dato {date} | Taariikhda warqadda {date} | proposed |
| `history.delete_all` | Delete all | Slett alle | Tirtir dhammaan | proposed |
| `history.empty` | No saved letters yet. The next letter you scan will appear here. | Ingen lagrede brev ennå. Det neste brevet du skanner, kommer her. | Weli warqad la kaydiyay ma jirto. Warqadda xigta ee aad sawirto halkan ayay ka muuqan doontaa. | proposed |
| `confirm.delete_all.title` | Delete all saved letters? | Vil du slette alle lagrede brev? | Ma tirtiraysaa dhammaan warqadaha la kaydiyay? | proposed |
| `confirm.delete_all.cta` | Delete all | Slett alle | Tirtir dhammaan | proposed |
| **2.13 Settings and sheets** | | | | |
| `settings.title` | Settings | Innstillinger | Dejinta | proposed |
| `settings.language` | Language | Språk | Luqadda | proposed |
| `settings.history` | Saved letters | Lagrede brev | Warqadaha la kaydiyay | proposed · EN changed from "History" (design-system 9, F-4); screens.md table not yet updated |
| `settings.history.off` | Off | Av | Dansan | proposed |
| `settings.history.on` | On | På | Shidan | proposed |
| `settings.history.off_line` | Nothing is saved. Each letter is forgotten when you close it. | Ingenting blir lagret. Hvert brev blir glemt når du lukker det. | Waxba lama kaydiyo. Warqad kasta waa la ilaawaa marka aad xirto. | proposed |
| `settings.history.on_line` | Saved letters stay on this phone only. We cannot see them. | Lagrede brev blir bare på denne telefonen. Vi kan ikke se dem. | Warqadaha la kaydiyay waxay ku hadhayaan taleefankan oo keliya. Ma arki karno. | proposed |
| `settings.history.turn_off_button` | Turn off and delete saved letters | Slå av og slett lagrede brev | Dami oo tirtir warqadaha la kaydiyay | proposed |
| `settings.history.turn_off` | (retired) | (utgått) | (la joojiyay) | retired · do not translate or use |
| `confirm.turn_off.title` | Turn off history? Saved letters will be deleted. | Vil du slå av lagring? Lagrede brev blir slettet. | Ma damisaa kaydinta? Warqadaha la kaydiyay waa la tirtiri doonaa. | proposed · EN still says "history"; F-4 suggests "saved letters" here too |
| `confirm.turn_off.cta` | Delete and turn off | Slett og slå av | Tirtir oo dami | proposed |
| `hsheet.heading` | Keep letters on this phone? | Vil du lagre brev på denne telefonen? | Ma rabtaa inaad warqadaha ku kaydiso taleefankan? | proposed |
| `hsheet.row1` | Saved letters stay on this phone only. We cannot see them. | Lagrede brev blir bare på denne telefonen. Vi kan ikke se dem. | Warqadaha la kaydiyay waxay ku hadhayaan taleefankan oo keliya. Ma arki karno. | proposed |
| `hsheet.row2` | We save the explanation and the letter text with ID numbers removed. We never save the photo. | Vi lagrer forklaringen og brevteksten uten ID-nummer. Vi lagrer aldri bildet. | Waxaan kaydinnaa sharraxaadda iyo qoraalka warqadda iyadoo lambarrada aqoonsiga laga saaray. Weligeen ma kaydinno sawirka. | proposed |
| `hsheet.row3` | You can delete one letter or all of them at any time. | Du kan slette ett brev eller alle når som helst. | Waxaad tirtiri kartaa hal warqad ama dhammaan waqti kasta. | proposed |
| `hsheet.row4` | Saved letters are not included in your phone's backup. A new phone starts with no saved letters. | Lagrede brev er ikke med i sikkerhetskopien av telefonen. En ny telefon starter uten lagrede brev. | Warqadaha la kaydiyay kuma jiraan kaydka nuqulka (backup) ee taleefankaaga. Taleefan cusub wuxuu ku bilaabmayaa iyadoo aan warqad la kaydiyay jirin. | proposed |
| `hsheet.cta` | Turn on history | Slå på lagring | Shid kaydinta | proposed · EN still says "history" (F-4) |
| `hsheet.not_now` | Not now | Ikke nå | Hadda maya | proposed |
| `settings.delete_all` | Delete all data | Slett alle data | Tirtir dhammaan xogta | proposed |
| `settings.delete_all_line` | Deletes saved letters, settings, your language choice and usage counts. The app starts fresh. | Sletter lagrede brev, innstillinger, språkvalget ditt og brukstall. Appen starter på nytt. | Waxay tirtiraysaa warqadaha la kaydiyay, dejinta, luqadda aad dooratay iyo tirinta isticmaalka. Barnaamijku wuxuu dib uga bilaabmayaa bilow cusub. | proposed |
| `confirm.delete_everything.title` | Delete everything? Saved letters, settings, your language choice and usage counts will be deleted. | Vil du slette alt? Lagrede brev, innstillinger, språkvalget ditt og brukstall blir slettet. | Ma tirtiraysaa wax walba? Warqadaha la kaydiyay, dejinta, luqadda aad dooratay iyo tirinta isticmaalka waa la tirtiri doonaa. | proposed |
| `confirm.delete_everything.note` | Your own screenshots, your call history and your browser history are not affected. | Dine egne skjermbilder, anropsloggen og nettleserloggen din blir ikke berørt. | Sawirrada shaashadda ee aad adigu qaadday, taariikhda wicitaannadaada iyo taariikhda biraawsarkaaga waxba kuma dhacayaan. | proposed |
| `settings.support` | Support the app | Støtt appen | Taageer barnaamijka | proposed |
| `settings.support_line` | Your support pays for the computer service that explains letters, so the app stays free for everyone. | Støtten din betaler for datatjenesten som forklarer brev, slik at appen er gratis for alle. | Taageeradaadu waxay bixisaa adeegga kombiyuutarka ee sharxa warqadaha, si barnaamijku ugu ahaado bilaash qof walba. | proposed |
| `support.no_thanks` | No thanks | Nei takk | Maya, mahadsanid | proposed |
| `settings.privacy` | Privacy policy | Personvernerklæring | Siyaasadda asturnaanta | proposed |
| `settings.ai_info` | About the AI explanation | Om KI-forklaringen | Ku saabsan sharraxaadda AI | proposed |
| `settings.about` | About Brevhjelp | Om Brevhjelp | Ku saabsan Brevhjelp | proposed |
| `about.body` | Brevhjelp is made by [founder / company to confirm]. It is not connected to NAV, Skatteetaten, UDI, Helfo or any public office. | Brevhjelp er laget av [grunnlegger / selskap bekreftes]. Appen har ingen tilknytning til NAV, Skatteetaten, UDI, Helfo eller andre offentlige kontorer. | Brevhjelp waxaa sameeyay [aasaasaha / shirkadda, la xaqiijin doono]. Xiriir lama laha NAV, Skatteetaten, UDI, Helfo ama xafiis dowladeed kale. | proposed |
| `about.version` | Version {version} | Versjon {version} | Nooca {version} | proposed |
| **Shared chrome (new, ui-designer)** | | | | |
| `nav.back` | Back | Tilbake | Dib u noqo | proposed · **new (ui-designer)**: label of the navigation-bar back control on pushed screens (Settings, History, Camera Denied); no slot existed |
| `sheet.close` | Close | Lukk | Xir | proposed · **new (ui-designer)**: the visible Close control every sheet needs (navigation rule 5) where no screen-specific key exists (AI explanation sheet, History explanation sheet, Language sheet) |

## Running example content (fictional; not copy slots)

The screens.md running example, made concrete for the mockups. All of it
is invented: first name only, placeholder address, test reference, the
placeholder phone number, and the ID line shown only as the Redaction Chip.
The summaries and items stand in for AI output; the Somali is my draft,
`[SO: needs founder review]`, status `proposed`, and must not be mistaken
for the founder's readability anchors.

**Fill values.** `{sender}` = NAV · `{number}` = 12 34 56 78 · `{domain}` =
nav.no · `{letter_type_label}` = `type.vedtak` · letter date 12.12.2026 ·
deadline 23.01.2027 / 23. januar 2027 / 23 January 2027
(`relative_anchored`: 12.12.2026 + 6 weeks).

**Letter text (recognised, Norwegian, one page).** Paragraphs separated by
blank lines; the ID line carries the chip, never a number.

```
NAV

Hodan
Eksempelveien 1
0001 Oslo

Dato: 12.12.2026
Saksnummer: SAK-2026-TEST-01
Fødselsnummer: [Redaction Chip]

Vedtak om dagpenger

Vi har innvilget søknaden din om dagpenger. Du får dagpenger fra 01.12.2026. Dagpengene utgjør 1 180 kroner per dag før skatt.

For å få utbetalt dagpenger må du sende meldekort hver 14. dag. Du må også være registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.

Du har rett til å klage
Klagefristen er 6 uker fra datoen på dette brevet. Klagen sender du til NAV.

Har du spørsmål, kan du ringe oss på 12 34 56 78.

Med vennlig hilsen
NAV
```

**Verbatim quotes used on Result** (each appears byte for byte above):
deadline `Klagefristen er 6 uker fra datoen på dette brevet.` · letter date
`Dato: 12.12.2026` · contact `Har du spørsmål, kan du ringe oss på 12 34 56 78.`
· item 2 `For å få utbetalt dagpenger må du sende meldekort hver 14. dag.` ·
item 3 `Du må også være registrert som arbeidssøker og være aktiv jobbsøker i hele perioden.`

**Letter-text variants (new, ui-designer, p6-review-send).** Fictional,
Norwegian letter text only (not UI copy, no SO column needed), status
`proposed`:

- *None-found variant* (`05b-redaction-preview-none.so.html`): the letter
  above with the line `Fødselsnummer: [Redaction Chip]` removed, so the
  letter prints no ID number and nothing is redacted.
- *AX-03 two-chip variant* (`ax-03-original-text-chips.so.html`): the
  `Fødselsnummer:` header line removed, and this paragraph added directly
  after `Vedtak om dagpenger`, with two chips and no digits:
  `Vedtaket gjelder deg, fødselsnummer [Redaction Chip], og barnet ditt, fødselsnummer [Redaction Chip].`

| example | EN | NB | SO (draft) | status |
|---|---|---|---|---|
| `example.summary.p1` | This letter is from NAV. It is a decision (vedtak) about unemployment benefit (dagpenger). | Dette brevet er fra NAV. Det er et vedtak om dagpenger. | Warqaddan waxaa soo diray NAV. Waa go'aan (vedtak) ku saabsan lacagta shaqo la'aanta (dagpenger). | proposed |
| `example.summary.p2` | The letter says you get unemployment benefit from 1 December 2026. It is 1 180 kroner per day before tax. | Brevet sier at du får dagpenger fra 1. desember 2026. Det er 1 180 kroner per dag før skatt. | Warqaddu waxay sheegaysaa in aad lacagta shaqo la'aanta heli doonto laga bilaabo 01.12.2026. Waa 1 180 kroon maalintii, ka hor canshuurta. | proposed |
| `example.summary.p3` | The letter says you can complain (klage) about the decision within 6 weeks from the date on the letter. | Brevet sier at du kan klage på vedtaket innen 6 uker fra datoen på brevet. | Warqaddu waxay sheegaysaa in aad go'aanka cabasho (klage) ka gudbin karto 6 toddobaad gudahood, laga bilaabo taariikhda warqadda. | proposed |
| `example.item1` | The letter says you can complain about the decision within 6 weeks from the date on the letter. | Brevet sier at du kan klage på vedtaket innen 6 uker fra datoen på brevet. | Warqaddu waxay sheegaysaa in aad go'aanka cabasho ka gudbin karto 6 toddobaad gudahood, laga bilaabo taariikhda warqadda. | proposed |
| `example.item2` | The letter says you must send a report card (meldekort) every 14 days to get the money paid. | Brevet sier at du må sende meldekort hver 14. dag for å få pengene utbetalt. | Warqaddu waxay sheegaysaa in loo baahan yahay in aad meldekort (warbixin) dirto 14-kii maalmoodba mar, si lacagta laguu bixiyo. | proposed · "in loo baahan yahay" restates the letter's "må"; avoids the forbidden "waa inaad" |
| `example.item3` | The letter says you must also be registered as a job seeker (arbeidssøker) and actively look for work the whole time. | Brevet sier at du også må være registrert som arbeidssøker og søke jobb aktivt hele tiden. | Warqaddu waxay sheegaysaa in sidoo kale loo baahan yahay in aad diiwaan gashan tahay qof shaqo raadinaya (arbeidssøker), oo aad shaqo si firfircoon u raadiso muddada oo dhan. | proposed |

**Medium-confidence state of the same letter** (`06b-result-medium.so.html`,
ui-designer fix pass). Same letter, same quotes, same deadline. Response
flags: `confidence = medium`, `uncertain_fields = [sender, letter_type,
contact]`, `what_to_do[1].uncertain = true` (the meldekort item). The
deadline is never in `uncertain_fields`; the banner stays found and ink.

### Second running example: information letter, no deadline

For `06c-result-deadline-not-found.so.html` (ui-designer fix pass). Same
fictional person and placeholders; `letter_type = informasjon`,
`deadline = null` (no time-limit sentence), `what_to_do = []`,
`confidence = high`. Information letters are not a date-bearing type, so
this is the normal Result with the Deadline Banner in its not-found state,
not Low Confidence B.

```
NAV

Hodan
Eksempelveien 1
0001 Oslo

Dato: 05.01.2027
Saksnummer: SAK-2027-TEST-02
Fødselsnummer: [Redaction Chip]

Informasjon om utbetaling av dagpenger

Vi har behandlet meldekortet ditt for perioden 14.12.2026 til 27.12.2026.

Dagpengene for denne perioden blir utbetalt til kontoen din.

Har du spørsmål, kan du ringe oss på 12 34 56 78.

Med vennlig hilsen
NAV
```

Verbatim quote used: contact `Har du spørsmål, kan du ringe oss på 12 34 56 78.`
Slots shown: `type.informasjon`, `deadline.none`, `result.asks.none`.

| example | EN | NB | SO (draft) | status |
|---|---|---|---|---|
| `example2.summary.p1` | This letter is from NAV. It is information (informasjon) about a payment of unemployment benefit (dagpenger). | Dette brevet er fra NAV. Det er informasjon om utbetaling av dagpenger. | Warqaddan waxaa soo diray NAV. Waa macluumaad (informasjon) ku saabsan bixinta lacagta shaqo la'aanta (dagpenger). | proposed |
| `example2.summary.p2` | The letter says NAV has processed your report card (meldekort) for 14 December 2026 to 27 December 2026. The letter says the money for this period will be paid to your account. | Brevet sier at NAV har behandlet meldekortet ditt for 14. desember til 27. desember 2026. Brevet sier at pengene for denne perioden blir utbetalt til kontoen din. | Warqaddu waxay sheegaysaa in NAV ay ka shaqaysay meldekort-kaaga (warbixin) ee muddada 14.12.2026 ilaa 27.12.2026. Warqaddu waxay sheegaysaa in lacagta muddadaas lagu shubi doono akoonkaaga. | proposed |
