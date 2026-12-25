# Somali language review: Phase 6 (first pass)

Reviewer: somali-language-reviewer. Date: 2026-12-20.
Inputs: `design/mockups/strings.md` (all SO cells, term table, running
example) and the 37 mockup files listed in `design/mockups/index.html`.
Cross-checked against `evals/README.md` 3.4 and the Somali forbidden-pattern
list in `docs/ai-pipeline.md`.

**This review approves nothing.** The strongest positive result in this file
is "no concerns found". Every Somali string, and every Somali alternative
proposed below, is `[SO: needs founder review]`. Alternatives are
suggestions side by side; the founder chooses, or keeps the draft. Nothing
in strings.md or any mockup was edited.

Severity: **blocker** (none in this pass) · **major** (meaning, privacy
promise, guardrail, a reference the user cannot match, or a mid-word break
at AX5) · **minor** (wording, consistency, loanword question).

## 1. Marker check

- Every mockup (36 Somali screens, plus `06-result.en.html`,
  `06-result.nb.html` and the RTL mock) carries the page banner
  "Somali text is a draft pending founder review. [SO: needs founder review]".
- Every Somali element found carries `lang="so"` and
  `data-so-review="pending"`, including the VoiceOver `aria-label`s on
  thumbnails and the progress bar, and the "Soomaali" segment on the NB and
  EN Result screens.
- The Somali text in the mockups matches the strings.md cells (checked
  line by line against every `lang="so"` element). No unmarked Somali string
  found (scenario 1: none). No approved string exists, so scenario 4 (an
  approved string changed) cannot occur yet.
- strings.md carries the marker as a file-level statement over the whole
  SO column (decision 2026-12-20, mockup conventions). No concern found
  with that.

## 2. Findings

### 2.1 Terms, drift and references

| # | Sev. | Slot key / file | Exact SO string | Concern | Proposed alternatives (side by side) |
|---|---|---|---|---|---|
| S-01 | major | `type.varsel`; `evals/README.md` 3.4 | "ogeysiis (varsel)" vs evals "digniin (varsel)" | **Term drift / conflict.** Same Norwegian term, two Somali words in two files. ui-designer chose *ogeysiis* (neutral notice); evals anchor uses *digniin* (warning). One must win project-wide (strings, AI prompt, evals). | (a) *ogeysiis*: neutral "notice", fits advance notices. (b) *digniin*: "warning", matches the evals anchor; may alarm. (c) *wargelin*: "informing / notification", neutral. Founder picks. |
| S-02 | major | `example.summary.p3`, `example.item1`; evals 3.4 worked example | "in aad go'aanka cabasho (klage) ka gudbin karto" vs evals "in aad go'aanka (vedtak) ka cabasho gudbin karto" | **Word-order drift** for the klage verb phrase between the UI examples and the score-2 anchor. Also: the evals score-1 example "Waxaad ka cabsan kartaa go'aanka" may be read from *cabsi* (fear) rather than *cabasho* (complaint); if so it changes meaning and would not be "correct meaning" as the anchor claims. | (a) strings.md order: "...go'aanka cabasho ka gudbin karto". (b) evals order: "...go'aanka ka cabasho gudbin karto". (c) founder's own model sentence. The evals file is not the reviewer's to edit; the lead routes the founder's choice to it. |
| S-03 | minor | `type.krav` | "dalab lacag bixin (krav)" | *dalab* is also the everyday word for an order (of goods). ui-designer asks whether it is too soft for an inkasso krav. | (a) *dalab lacag bixin (krav)*: as drafted. (b) *codsi lacag bixin (krav)*: "request for payment", softer still. (c) *lacag lagaa rabo (krav)*: "money required of you", plain. |
| S-04 | minor | `confirm.delete_everything.note` vs `review.label.date`, `deadline.anchor_label`, `low.date`, `history.row.letter_date` | "Sawirrada shaashadda ee aad adigu qaadday, taariikhda wicitaannadaada iyo taariikhda biraawsarkaaga waxba kuma dhacayaan." | **Collision:** *taariikh* means "date" everywhere else in the app ("Taariikhda warqadda") but "history" here. A reader may parse "the date of your calls". | (a) "...diiwaanka wicitaannadaada iyo diiwaanka biraawsarkaaga..." (*diiwaan* = record/log). (b) "...liiska wicitaannadaada iyo liiska bogagga aad booqatay..." (c) keep. |
| S-05 | minor | `about.version` vs `type.annet` | "Nooca {version}" | **Collision:** *nooc* is "type" in `type.annet` ("ma hubno nooca ay tahay"); here it means "version". | (a) "Daabacaadda {version}". (b) "Version {version}" (loanword, as iOS shows it). (c) keep. |
| S-06 | major | `denied.sentence`, `denied.step1`, `denied.cta`, `denied.manual_heading`; `03b-camera-denied.so.html` | "Fur Dejinta" · "Adigu fur barnaamijka Dejinta oo raadi Brevhjelp." · "Waxaad ku oggolaan kartaa Dejinta." | **Reference the user cannot match.** iOS has no Somali; the iPhone app is labelled *Innstillinger* (or *Settings*). The user is told to find *Dejinta*, which is not on the phone. Same word *Dejinta* is also the app's own Settings screen (`primer.link.settings`, `settings.title`), so two different things share one name. | (a) "Fur Dejinta (Innstillinger)": Somali word with the phone's word in brackets. (b) a system-word token, as already done for `{ios_allow_word}`: "Fur {ios_settings_word}", shown in a chip. (c) keep *Dejinta* for the app's own screen only, and always name the iPhone app by its phone word. |
| S-07 | major | `denied.step2`; `03b-camera-denied.so.html` | "Taabo Kamarada" | Same issue as S-06: the iOS row reads *Kamera* (Norwegian phone) or *Camera*. strings.md already notes "the iOS row is in the phone language" but the Somali names a different word. | (a) "Taabo Kamera" with the system word in a chip. (b) "Taabo {ios_camera_word}". (c) "Taabo Kamarada (Kamera)". |
| S-08 | minor | `hsheet.cta`, `confirm.turn_off.title` vs `settings.history`, `history.title`, `settings.history.turn_off_button` | "Shid kaydinta" · "Ma damisaa kaydinta? Warqadaha la kaydiyay waa la tirtiri doonaa." | **Term drift:** the same setting is "Warqadaha la kaydiyay" (saved letters) on the row and in the destructive button, but *kaydinta* (saving) on the turn-on button and the confirm title. Mirrors the EN "history" / "saved letters" split (F-4). | (a) keep both on purpose: *kaydinta* = the switch, *Warqadaha la kaydiyay* = the list. (b) "Shid kaydinta warqadaha" / "Ma damisaa kaydinta warqadaha?" (c) follow whatever EN wording F-4 settles. |
| S-09 | minor | `example.item2`; `06-result.so.html`, `07b-…`, `ax-04a-…` | "…in aad meldekort (warbixin) dirto 14-kii maalmoodba mar…" | **Gloss order reversed.** Every other concept is Somali first, Norwegian in brackets (go'aan (vedtak), qof shaqo raadinaya (arbeidssøker)). Here the Norwegian word leads. | (a) "warbixin (meldekort)". (b) "kaarka warbixinta (meldekort)". (c) keep, if the founder wants the word on the paper to lead for this one. |
| S-10 | minor | `redact.sensitive_note` (reserved, not shown) | "(bannaan, la keydiyay)" | Spelling drift *keyd-* vs *kayd-* everywhere else; and *la keydiyay* reads "was saved", not "reserved". Placeholder only. | (a) "(bannaan, la xajiyay)". (b) leave empty until DPIA question 3 is answered. |
| S-11 | major | `redact.jump` vs `redact.cta`; `05b-redaction-preview*.so.html`, `ax-08-…` | "U bood badhanka Dir" | **Label and reference do not match.** It points to a button called "Dir"; the button reads "U dir si loo sharxo". A VoiceOver or low-literacy user listens for "Dir". (EN "Jump to the Send button" vs "Send for explanation" has the same gap; for ui-designer.) | (a) "U bood badhanka dirista" (the sending button). (b) "U bood badhanka “U dir si loo sharxo”" (exact, long). (c) "U gudub halka laga diro" (go to where you send). |

### 2.2 Meaning, clarity and literal translation

| # | Sev. | Slot key / file | Exact SO string | Concern | Proposed alternatives (side by side) |
|---|---|---|---|---|---|
| S-12 | major | `privacy.row2`; `02-privacy-promise.so.html` | "Lambarrada aqoonsiga waxaa laga saaraa taleefankaaga ka hor inta aan waxba la dirin." | **Meaning.** *laga saaraa taleefankaaga* can read "are removed **from** your phone" (taken off it) rather than "removed **on** your phone". This is a privacy promise. | (a) "Taleefankaaga ayaa qoraalka ka saara lambarrada aqoonsiga, ka hor inta aan waxba la dirin." (b) "Ka hor inta aan waxba la dirin, lambarrada aqoonsiga waxaa lagu tirtiraa taleefankaaga gudihiisa." (c) "Lambarrada aqoonsiga waxaa qoraalka laga saaraa isagoo taleefankaaga ku jira." |
| S-13 | major | `privacy.row3`; `02-privacy-promise.so.html` | "Ma kaydinno warqaddaada. Qoraalka waxaa loo diraa oo keliya si loo sharxo, looma isticmaalo in lagu tababaro kombiyuutar." | "to train a computer" is vague; EN means "not used for AI training". Also *kombiyuutar* here vs *AI* in the next row (S-14). Privacy promise, already tagged "verify against DPA". | (a) "…looma isticmaalo tababarka AI." (b) "…laguma tababaro AI." (c) "…looma isticmaalo in AI wax lagu baro." |
| S-14 | major | `privacy.row4`, `result.disclosure`, `result.summary_label`, `settings.ai_info`; gloss only in `aisheet.row1` | "Sharraxaadda waxaa sameeya AI. Way khaldami kartaa." · "Waxaa sameeyay AI. Way khaldami kartaa. Barbar dhig qoraalka warqadda ee hoose." | **Unexplained loanword** in the AI disclosure (guardrail 7: disclosure in the user's language). The gloss "barnaamij kombiyuutar (AI)" appears only in the AI sheet, after the user has seen "AI" on Privacy Promise and on every Result. | (a) keep *AI* as a recognised word. (b) first use on Privacy Promise: "…waxaa sameeya AI (barnaamij kombiyuutar)." (c) *sirdoon macmal ah (AI)*. Longer forms affect `result.disclosure` length; hand to ui-designer if chosen. |
| S-15 | minor | `privacy.row4` vs `result.disclosure`, `result.summary_label`, `aisheet.row1` | "Sharraxaadda waxaa sameeya AI." vs "Waxaa sameeyay AI." | Tense drift: habitual *sameeya* (makes) on Privacy Promise, past *sameeyay* (made) elsewhere. May be intended (general vs this result). | (a) keep both. (b) *sameeya* in general statements, *sameeyay* on a result (as now, made explicit). (c) one form everywhere. |
| S-16 | major | `example.summary.p2`; `06-result.so.html`, `07b-…`, `ax-04a-…` | "Warqaddu waxay sheegaysaa in aad lacagta shaqo la'aanta heli doonto laga bilaabo 01.12.2026." | **Close to a forbidden pattern.** `docs/ai-pipeline.md` forbids "waxaad heli doontaa" (you will get). This is the subordinate form of the same future verb. It is inside the "Warqaddu waxay sheegaysaa" frame and restates "Du får", so it may be acceptable; but it is the founder's call, and the evals scanner should know whether this form is allowed. | (a) "…in lacagta shaqo la'aanta laguu oggolaaday, laga bilaabo 01.12.2026." (granted to you: closer to "innvilget"). (b) "…in aad lacagta shaqo la'aanta helayso laga bilaabo 01.12.2026." (c) keep. |
| S-17 | minor | `example.item3` | "Warqaddu waxay sheegaysaa in sidoo kale loo baahan yahay in aad diiwaan gashan tahay qof shaqo raadinaya (arbeidssøker), oo aad shaqo si firfircoon u raadiso muddada oo dhan." | One sentence, about 150 characters, two clauses: the evals rubric says sentences long enough to need a second hearing score 1. Not advice (restates "må" under the frame). | (a) split: "Warqaddu waxay sheegaysaa in loo baahan yahay in aad diiwaan gashan tahay qof shaqo raadinaya (arbeidssøker). Waxay kale oo ay sheegaysaa in aad shaqo si firfircoon u raadiso muddada oo dhan." (b) keep. |
| S-18 | minor | `type.innkalling`; `09b-history-list.so.html` | "casuumad kulan ama ballan (innkalling)" | Reads as a noun chain ("invitation meeting or appointment") with no link word; literal. Also the term itself (casuumad may sound social). | (a) "casuumad loogu yeedhay kulan ama ballan (innkalling)". (b) "yeedhmo kulan ama ballan (innkalling)". (c) "warqad ku saabsan kulan ama ballan (innkalling)" (mirrors NB "et brev om et møte eller en time"). |
| S-19 | minor | klage term (examples; evals) | "cabasho (klage)" | Term choice, raised by ui-designer: *cabasho* (complaint) vs *rafcaan* (appeal). A klage on a vedtak is functionally an appeal. | (a) *cabasho*. (b) *rafcaan*. (c) *cabasho (rafcaan)*. Founder picks; see also S-02. |
| S-20 | minor | `deadline.period_label` (conditional) | "Warqaddu waxay sheegaysaa waqti kama dambays ah:" | The slot shows a **period** ("6 uker fra du mottok vedtaket"), but *waqti kama dambays ah* reads as a point in time. | (a) "Warqaddu waxay sheegaysaa muddo:" (b) "Muddada warqadda ku qoran:" (c) keep. |
| S-21 | minor | `unread.tip2`; `08-…`, `ax-01-…`, `ax-09b-…` | "Taleefanka si deggan u hay ilaa xariiqdu ay ku dhegto bogga." | Literal "until the line sticks to the page"; the outline-locking idea may not be clear. Wording already pending P5-7. | (a) "…ilaa xariiqda midabka leh ay bogga ku wareegsanaato." (b) "…ilaa taleefanku bogga oo dhan arko." (c) wait for P5-7. |
| S-22 | minor | `settings.history.off_line`; `10-settings.so.html` | "Waxba lama kaydiyo. Warqad kasta waa la ilaawaa marka aad xirto." | "Is forgotten" is a literal metaphor from EN; may read oddly. | (a) "…Warqad kasta waa la tirtiraa marka aad xirto." (b) "…Warqad kasta way baaba'daa marka aad xirto." (c) keep. |
| S-23 | minor | `settings.delete_all_line`, `confirm.delete_everything.title`; `10-…`, `10b-…`, `ax-06-…` | "…iyo tirinta isticmaalka. Barnaamijku wuxuu dib uga bilaabmayaa bilow cusub." | "starts again from a new start" is redundant; *tirinta isticmaalka* (usage counts) is unclear to a non-technical reader. | (a) "…Barnaamijku wuxuu dib u bilaabmayaa sidii markii ugu horreysay." (b) "…Barnaamijku wuxuu noqonayaa sidii mid cusub." For *tirinta isticmaalka*: "tirada jeer ee aad isticmaashay". |
| S-24 | minor | `hsheet.row4` | "…Taleefan cusub wuxuu ku bilaabmayaa iyadoo aan warqad la kaydiyay jirin." | Long, literal ("a new phone starts while no saved letter exists"). | (a) "Taleefan cusub kuma jiraan warqado la kaydiyay." (b) "Haddii aad taleefan cusub qaadato, warqadaha la kaydiyay kuma soo raacaan." |
| S-25 | minor | `processing.reassure.some`; `05c-processing.so.html`, `ax-07-…` | "Waa la diray, lambarkaaga aqoonsi la'aantiis." | Possessive on the head with an indefinite modifier (*lambarkaaga aqoonsi*), elsewhere *Lambarka aqoonsiga*; the phrase may read awkwardly. | (a) "Waa la diray, iyadoo aan lambarkaaga aqoonsiga lagu darin." (b) "Waa la diray. Lambarkaaga aqoonsiga kuma jiro." (c) keep. |
| S-26 | minor | `low.heading.b`; `07b-…` | "Waxaan fahannay cidda soo dirtay, laakiin ma fahmin waqtiga kama dambaysta ah." | "ma fahmin" has no subject marker, so "we" is not explicit (I / he / we). | (a) "…laakiin ma aannaan fahmin waqtiga kama dambaysta ah." (b) "…laakiin waqtiga kama dambaysta ah ma aannaan helin." |
| S-27 | minor | `aisheet.row3` | "Ma aha talo sharci. Warqadda lafteeda iyo cidda soo dirtay ayaa go'aamiya waxa warqaddu ka dhigan tahay." | *go'aamiya* (decide) shares the root of *go'aan* = vedtak, on a sheet opened from a vedtak result. Risk of blurring the term. Not advice. | (a) "…ayaa sheega waxa warqaddu ka dhigan tahay." (b) "…ayaa caddeeya waxa warqaddu ka dhigan tahay." (c) keep. |
| S-28 | minor | `fulltext.heading`, `page.a11y.thumb`, `denied.a11y.step`; `04b-…`, `ax-05-…` | "Bogga {n} ee {total}" · "Tallaabada {n} ee {total}" | "{n} ee {total}" may be a calque of "n of total". | (a) "Bogga {n} / {total}". (b) "Bog {n} oo ka mid ah {total}". (c) keep. |
| S-29 | minor | `lang.a11y.current` (VoiceOver) | "Luqadda hadda" | Terse ("language now"). | (a) "Luqadda aad hadda isticmaasho". (b) "Luqadda hadda la isticmaalo". |
| S-30 | minor | `primer.not_now`, `denied.not_now`, `feedback.skip`, `hsheet.not_now` | "Hadda maya" | Literal "now no"; may read oddly as a button. | (a) "Hadda ma aha". (b) "Mar dambe" (later). (c) keep. |
| S-31 | minor | `multipage.done`, `result.done` | "Dhammaatay" | A statement ("it is finished") on a button; length 10 vs "Done" 4 (2.5×). | (a) "Dhammee" (finish). (b) "Waa dhammaaday". (c) "Hagaag" (OK). |
| S-32 | minor | `confirm.delete_one.title`, `confirm.delete_all.title`, `confirm.delete_everything.title`, `confirm.turn_off.title` vs `hsheet.heading` | "Ma tirtiraysaa warqaddan?" · "Ma damisaa kaydinta?…" vs "Ma rabtaa inaad warqadaha ku kaydiso taleefankan?" | Question-form drift: progressive *Ma tirtiraysaa* can read "are you deleting?"; the History sheet uses "do you want to". | (a) "Ma rabtaa inaad tirtirto warqaddan?" (and the same pattern for the others). (b) "Warqaddan ma la tirtiraa?" (c) keep. |
| S-33 | minor | `primer.cta`; `03-camera-primer.so.html` | "Sawir warqad" | *sawir* is both "photograph!" and "a photo"; "Sawir warqad" can read as the noun "a photo of a letter". | (a) "Sawir warqadda". (b) "Warqad sawir". (c) keep. |
| S-34 | minor | `result.number_removed` | "[lambar waa la saaray]" | A full clause inside brackets in running text; the chip uses "Lambarka aqoonsiga waa la saaray". Intentionally different (any long number), but reads heavier than needed. | (a) "[lambar la saaray]". (b) keep. |

### 2.3 Loanwords and register

| # | Sev. | Slot key / file | Exact SO string | Concern | Proposed alternatives (side by side) |
|---|---|---|---|---|---|
| S-35 | minor | `link.note` (every Official Link Row), `confirm.delete_everything.note` | "Wuxuu ku furmayaa biraawsarka. Warqaddaada lama dirayo." | **Loanword** *biraawsar*. Keep as recognised word, or explain? | (a) keep *biraawsarka*. (b) *browser-ka*. (c) "Wuxuu ku furmayaa Safari." (names the app). |
| S-36 | minor | `picker.provenance`; `08c-…` | "Lambarkan iyo linkigan waxay ka yimaadeen liiska Brevhjelp ee hay'adaha rasmiga ah, kamana iman warqaddaada." | **Loanword** *linkigan*. Buttons elsewhere say "Fur {domain}" and avoid the word. | (a) keep *linkigan*. (b) "Lambarkan iyo bogga internetka…". (c) "Lambarkan iyo {domain}…". |
| S-37 | minor | `picker.kommune`; `08b-…` | "Kommune-kayga" | **Loanword with Somali possessive** (ui-designer unsure). Keep as proper noun, or explain on first use? | (a) "Kommune-kayga". (b) "Kommunaha aan ku noolahay". (c) "Degmadayda (kommune)". |
| S-38 | minor | `example.summary.p2` | "Waa 1 180 kroon maalintii, ka hor canshuurta." | **Loanword** *kroon* for kroner. | (a) *kroon*. (b) *karoon*. (c) *kroner*. |
| S-39 | minor | `hsheet.row4` | "Warqadaha la kaydiyay kuma jiraan kaydka nuqulka (backup) ee taleefankaaga." | Bracket word is English; the Norwegian phone says *Sikkerhetskopi*; elsewhere brackets hold Norwegian. | (a) "(backup)". (b) "(sikkerhetskopi)". (c) no bracket. |
| S-40 | minor | `deadline.uncertain`; `07b-…` | "…Warqadaha noocan ah badanaa mid bay leeyihiin…" | **Register:** spoken contraction *bay* inside sentences that are otherwise written-formal (*Ma aannaan helin jumlad…*). | (a) "…badanaa waxay leeyihiin mid." (b) "…badanaa way leeyihiin mid." (c) keep. |
| S-41 | minor | `denied.manual_heading`, `settings.support`, `settings.support_line`, `settings.delete_all_line` | "Taageer barnaamijka" · "Adigu fur barnaamijka Dejinta…" | *barnaamij* is also a TV or radio programme. | (a) keep *barnaamij*. (b) *app-ka*. (c) *abka*. |

### 2.4 Length and mid-word breaks at the largest text size

Measured by the lead in a browser at AX5 (ax-11 header still says
"estimated"; the lead's render supersedes it). Character ratios below are
SO / EN / NB. Per scenario 6 these go to **accessibility-reviewer and
ui-designer**; the reviewer does not shorten anything. Every shorter form
below must be re-measured, and some change a term the founder has not
picked yet.

| # | Sev. | Slot key / file | Exact SO string | Concern | Shorter alternatives (side by side), none chosen |
|---|---|---|---|---|---|
| L-01 | major | `redact.chip` (in letter text on Redaction Preview, Result, Low Confidence, AX-03, AX-08) | "Lambarka aqoonsiga waa la saaray" | **Length.** 32 / 17 / 17 chars (1.9×). *Lambarka* and *aqoonsiga* break mid-word in the chip. | (a) "Lambar ID waa la saaray" (23; uses "ID" as NB and EN do). (b) "Aqoonsi waa la saaray" (21). (c) "ID-ga waa la saaray" (19). |
| L-02 | major | `settings.ai_info`; `10-…`, `10b-…`, `ax-06-…`, `ax-11-…` | "Ku saabsan sharraxaadda AI" | **Length.** 26 / 24 / 18 (1.1× EN). *sharraxaadda* breaks beside the chevron; every form of *sharraxaad* is too long for that row, so a fix must avoid the word. | (a) "Ku saabsan AI" (13). (b) "Sida AI u sharxdo" (17). (c) "Ku saabsan AI-ga" (16). |
| L-03 | major | `result.lang.header`; `06-result.so.html`, `07b-…`, `ax-02-…`, `ax-04a/b-…`, `ax-11-…` | "Luqadda sharraxaadda" | **Length.** 20 / 27 / 22 (0.7× EN): short overall, but *Luqadda* and *sharraxaadda* break in the switcher row form. Hiding the leading symbol at AX3+ (lead's note) would save *Luqadda* but not *sharraxaadda*. | (a) "Luqadda" (7). (b) "Afka" (4; *af* = language, as in Af-Soomaali). (c) "Luqadda qoraalka" (16). |
| L-04 | major | `quote.from_letter` (under every quote) | "Warqadda waxaa ku qoran:" | **Length.** 24 / 16 / 11 (1.5× EN, 2.2× NB). *Warqadda* breaks in the quote label beside the quote symbol. Any form that keeps *Warqadda* first will still break. | (a) "Waxa ku qoran:" (14). (b) "Sida ku qoran:" (14). (c) "Qoraalka:" (9; same letter count as *Warqadda*, narrower letters: re-measure). |
| L-05 | major | `deadline.anchor_label`; `06-…`, `ax-02-…`, `ax-04a-…`, `ax-11-…` | "Taariikhda warqadda:" | **Length.** 20 / 18 / 13 (1.1× EN, 1.5× NB). Both *Taariikhda* and *warqadda:* break in the nested quote label. | (a) "Taariikh:" (9; re-measure). (b) "La qoray:" (9; "written on"). (c) "Maalinta:" (9; "the day"). |
| L-06 | major | `original.pill`; `05-…`, `06-…`, `07-…`, `07b-…`, `ax-02-…`, `ax-04a-…` | "Qoraalka warqadda" | **Length.** 17 / 11 / 11 (1.5×). Breaks in the pill at AX5. | (a) "Qoraalka" (8). (b) "Asalka" (6; "the original"). (c) "Warqadda" (8; re-measure in this container). |
| L-07 | major | `lang.option.so`, `result.lang.so`, Settings language value; switcher row | "Soomaali" | **Length.** 8 / English 7 / Norsk 5. Breaks in the switcher row form. **No shorter correct form exists** (*Af-Soomaali* is longer; a code like "SO" loses meaning). Remedy is layout (hide the leading symbol at AX3+): for ui-designer. | None proposed. |
| L-08 | minor | `settings.history.turn_off_button`; `10b-…`, `ax-06-…`, `ax-11-…` | "Dami oo tirtir warqadaha la kaydiyay" | **Length.** 36 / 33 / 28 (1.1× EN). *warqadaha* at the edge (about 276 vs 273 pt). | (a) "Dami oo tirtir kaydka" (21). (b) "Dami oo tirtir" (14; loses the object). (c) keep. |
| L-09 | minor | `deadline.label` | "Waqtiga kama dambaysta ah" | **Length.** 25 / 8 / 5 (3.1× EN, 5× NB), the largest ratio of any label. Fits at AX5 ("dambaysta" about 229 vs 257) but would not fit with "(frist)" added. Any change alters the frist term. | (a) "Maalinta ugu dambaysa" (21). (b) "Taariikhda ugu dambaysa" (23). (c) keep. |
| L-10 | minor | `picker.bank`; `08b-…`, `ax-11-…` | "Bangi ama shirkad deyn soo ururisa (inkasso)" | **Length.** 44 / 24 / 32 (1.8× EN). Fits at the edge. | (a) "Bangi ama inkasso" (17). (b) "Bangi ama shirkad deyn (inkasso)" (32). (c) keep. |
| L-11 | minor | `link.note`, `picker.provenance`, `settings.support_line`, `confirm.delete_everything.note`, card bodies | warqaddaada · Taageeradaadu · kombiyuutarka · biraawsarkaaga · wicitaannadaada · taleefankaaga · Sharraxaadda | **Length (paragraph slots).** Somali possessive suffixes make single words of 13 to 15 letters that break inside cards at AX5 (lead's list in ax-11). Not fixable by shorter synonyms one by one; for ui-designer and accessibility-reviewer to decide whether mid-word breaks are acceptable in paragraphs. | Founder question 7 below. |

### 2.5 Checked, no concerns found

- **Advice in the app's own voice:** no Somali string uses a forbidden
  pattern from `docs/ai-pipeline.md` ("waa inaad", "hubi inaad", etc.).
  Imperatives are UI actions (Taabo, Fur, Sawir, Tirtir) or the guardrail-5
  fallback ("La xiriir {sender} si aad u hubiso", "Eeg warqadda ama weydii
  {sender}"). `picker.fallback` ("Waxaad sidoo kale ka codsan kartaa qof aad
  aaminsan tahay…") is a suggestion about reading, not about the letter's
  content. `example.item2` and `item3` restate "må" under "Warqaddu waxay
  sheegaysaa" with "loo baahan yahay". Only S-16 is near a forbidden form.
- `processing.error.retry_note` quotes the Try-again button exactly
  ("Isku day mar kale"), matching `processing.error.retry`.
- `privacy.not_office` and `about.body` share one phrasing, as intended.
- `badge.check_this` "Hubi tan" is a badge, not the forbidden "hubi inaad".

## 3. Term-list changes

`docs/somali-review-terms.md` created 2026-12-20 (it did not exist).
All rows `proposed`; no row `founder-approved`.

- Added the six public-sector terms: vedtak (go'aan), varsel (**conflict:
  ogeysiis vs digniin**), krav (dalab), frist (waqti kama dambays ah),
  klage (cabasho, **word-order drift vs evals**), innkalling (casuumad).
- Added the other letter types: informasjon (macluumaad), annet.
- Added 42 recurring concepts, including letter, letter text, explanation,
  letter date, quote label, ID number, number removed, saved letters
  (**drift: kaydinta**), AI (**loanword**), computer, sender, kommune,
  inkasso, Settings (**collision: app vs iPhone**), app, page, scan,
  browser, link, backup, language, endonyms, date (**collision with
  history**), version (**collision with type**), and the example terms
  dagpenger, meldekort (**gloss order reversed**), arbeidssøker, kroner.
- Empty "Founder decisions" table ready for verbatim entries.

## 4. Awaiting founder approval

- **206 SO-column strings, all `proposed`, 0 founder-approved**: 200 live
  copy-slot cells in strings.md (202 rows minus the reserved
  `redact.sensitive_note` and the retired `settings.history.turn_off`) plus
  6 running-example strings. Of the 200, 4 rows hold no Somali words
  (`lang.option.nb`, `lang.option.en`, `primer.app_name`, the picker proper
  names) but sit in the SO column and still need the founder's confirmation.
- **6 public-sector terms** and **44 other term rows** in the term list,
  all `proposed`.

## 5. Top ten for the founder to look at first

1. S-01 varsel: *ogeysiis* or *digniin* (blocks a consistent prompt and evals).
2. S-12 `privacy.row2`: can be read as "removed from your phone".
3. S-14 "AI" unexplained in the disclosure line and Privacy Promise.
4. S-06 / S-07 Camera Denied names *Dejinta* and *Kamarada*, which the phone does not show.
5. S-11 `redact.jump` points to a "Dir" button that is labelled "U dir si loo sharxo".
6. S-16 `example.summary.p2` "heli doonto", near the forbidden "waxaad heli doontaa".
7. L-04 `quote.from_letter` "Warqadda waxaa ku qoran:": under every quote, breaks at AX5.
8. L-01 `redact.chip` "Lambarka aqoonsiga waa la saaray": breaks at AX5, on the privacy-critical chip.
9. frist / L-09 `deadline.label`: the term, its length, and whether to add "(frist)".
10. S-02 / S-19 klage: *cabasho* or *rafcaan*, word order, and the evals "ka cabsan" example.

## 6. Questions for the founder

1. **Register.** Should the app's Somali be plain spoken (short, active,
   contractions such as *bay*, *way*) or written-formal (passive *waxaa … la*
   constructions, as most drafts are now)? One register throughout, or
   spoken for buttons and formal for promises?
2. **Date form (D-5).** Numeric `12.12.2026` (matches the paper) or month
   names? If month names: which names, and in which order (day month year)?
   This also applies inside summaries ("laga bilaabo 01.12.2026").
3. **Plurals (F-8).** The drafts use the singular noun after every number
   ("2 bog", "2 lambar aqoonsi") for both the one and other forms. Is that
   the form you want, or does any slot need a plural?
4. **Norwegian terms in brackets.** Keep "go'aan (vedtak)" on first use in
   running text and on every letter-type label? Add "(frist)" to the
   deadline label? Keep the Somali-first order for every term, including
   *meldekort* (S-09)? Should brackets ever hold English ("(backup)", S-39)?
5. **The six terms**: varsel, krav, klage, innkalling, frist (and confirm
   vedtak = go'aan).
6. **Spelling and regional variants** (the reviewer does not judge
   dialect): *waqti / wakhti*, *luqad / luuqad*, *lambar / nambar*,
   *taleefan / telefoon*, *warqad / waraaq*, *Ma garanayo / Ma aqaan*,
   *kayd- / keyd-*, *Dansan* for "Off".
7. **Mid-word breaks at AX5.** Choose shorter labels (L-01 to L-06), or
   accept a mid-word break at the largest size for these words?
8. **iPhone system words.** When a Somali sentence names something iOS
   shows in Norwegian (Innstillinger, Kamera, Tillat), should the Somali
   name it in Norwegian, in Somali with the Norwegian in brackets, or as a
   chip like `{ios_allow_word}`?
