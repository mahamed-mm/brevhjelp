# Somali term list

Owner: somali-language-reviewer (maintains), founder (decides).
Created 2026-12-20, Phase 6 first review. Source of the drafts:
`design/mockups/strings.md` (drafted by ui-designer agents, not by a Somali
speaker) and `evals/README.md` section 3.4 (drafted by the lead).

## How this file works

- **Status** is `proposed` or `founder-approved`. Only the founder sets
  `founder-approved`, by telling the lead in chat or by editing the status
  column here (decision 2026-12-20). The reviewer never sets it.
- Every row below is `proposed`. Nothing in this file is approved.
- Every Somali word in this file, including the reviewer's alternatives, is
  `[SO: needs founder review]`.
- When the founder decides, the founder's words go verbatim into
  "Founder decisions" at the bottom, with the date, and the row's status
  changes. A string is ready for Gate 6 only when its row says
  `founder-approved` and the artifact text matches the row exactly.
- **Drift** means the same Norwegian concept with two Somali renderings in
  the repo. Drift is listed in the notes column and in
  `docs/archive/somali-review-phase6.md`; the founder picks which one stays.

## 1. The six public-sector terms

One Somali rendering each, project-wide (strings, AI prompt, evals).

| Norwegian term | Proposed Somali | Status | Where used (slot keys) | Notes / alternatives |
|---|---|---|---|---|
| vedtak | go'aan (go'aanka) | proposed | `type.vedtak` (fills `result.sender_type`), `multipage.softcap`, History row in `09b-history-list.so.html`, `example.summary.p1`, `example.summary.p3`, `example.item1`; evals 3.4 anchor | Same in strings.md and evals: no drift. Note: `aisheet.row3` uses the verb *go'aamiya* ("decide") from the same root, near a screen where *go'aan* means vedtak; see phase6 review S-27. |
| varsel | **CONFLICT:** *ogeysiis* (strings.md term table, `type.varsel`) vs *digniin* (`evals/README.md` 3.4, score-2 anchor: "digniin (varsel)") | proposed (both) | `type.varsel`; evals 3.4 anchor text | **Founder must pick one project-wide.** ui-designer chose *ogeysiis* because a varsel is often a neutral advance notice and *digniin* reads as "warning" and may alarm. Candidates, side by side: (a) *ogeysiis*, neutral "notice / announcement"; (b) *digniin*, "warning", matches the evals anchor; (c) *wargelin*, "informing / notification". Whichever wins, the other file must be changed by its owner, not by the reviewer. |
| krav | dalab; *dalab lacag bixin* when it is a payment | proposed | `type.krav` | ui-designer asks whether *dalab* is too soft for an inkasso krav. Reviewer adds: *dalab* is also used for "order" (as in ordering goods). Candidates: (a) *dalab lacag bixin*; (b) *codsi lacag bixin* (softer, "request"); (c) *lacag lagaa rabo* ("money required of you", plainer, longer). Founder picks. |
| frist | waqti kama dambays ah; label form *Waqtiga kama dambaysta ah* | proposed | `deadline.label`, `deadline.none`, `deadline.period_label`, `low.heading.b`, `deadline.uncertain`; evals 3.4 anchor | Same in strings.md and evals: no drift. Longest ratio of any label (25 chars vs EN "Deadline" 8, NB "Frist" 5). Spelling *waqti* chosen over *wakhti*; founder to confirm. For a period ("6 uker"), *muddo* may be clearer than a point-in-time word; see S-20. Candidates for the label: (a) keep; (b) *Maalinta ugu dambaysa* ("the last day"); (c) *Taariikhda ugu dambaysa* ("the last date"). |
| klage | cabasho; verb *cabasho ka gudbin* | proposed | `example.summary.p3`, `example.item1`; evals 3.4 worked example | **Word-order drift:** strings.md "in aad go'aanka cabasho (klage) ka gudbin karto"; evals score-2 example "in aad go'aanka (vedtak) ka cabasho gudbin karto". Founder to say which order is the model. Evals score-1 example uses "ka cabsan", which a reader may take from *cabsi* (fear) rather than *cabasho* (complaint); founder to check that example says what it is meant to. Candidates for the term: (a) *cabasho*; (b) *rafcaan* ("appeal", closer to klage on a vedtak); (c) *cabasho (rafcaan)*. No UI slot uses klage yet; only the AI-output examples. |
| innkalling | casuumad | proposed | `type.innkalling` ("casuumad kulan ama ballan (innkalling)"), History row in `09b-history-list.so.html` | ui-designer: *casuumad* may sound social (party invitation). Candidates: (a) *casuumad*; (b) *yeedhmo* ("summons / call"); (c) *ballan* ("appointment") for health and NAV meeting letters. Founder picks. The full label reads as a noun chain; see S-18. |

## 2. Other letter types

| Norwegian term | Proposed Somali | Status | Where used (slot keys) | Notes / alternatives |
|---|---|---|---|---|
| informasjon | macluumaad (informasjon) | proposed | `type.informasjon`, `09b-history-list.so.html` | No concerns found. |
| annet | warqad; ma hubno nooca ay tahay | proposed | `type.annet` | *nooc* ("type") also used for "version" in `about.version`; see S-05. |

## 3. Recurring concepts

| Norwegian term | Proposed Somali | Status | Where used (slot keys) | Notes / alternatives |
|---|---|---|---|---|
| brev (letter) | warqad (warqadda, warqaddan, warqaddaada, warqadaha) | proposed | Almost every screen | Consistent. *waraaq* is a variant some readers use; founder to say whether *warqad* stands. *Warqadda* and *warqaddaada* break mid-word at AX5 in narrow containers (phase6 L-04, L-05). |
| brevtekst (letter text) | qoraalka warqadda | proposed | `original.pill`, `fulltext.heading`, `original.heading`, `a11y.hint.original_pill`, `result.disclosure`, `aisheet.row4`, `hsheet.row2` | Consistent. 17 chars vs EN 11 / NB 11 in the pill; breaks at AX5 (L-06). Shorter: *Qoraalka*, *Asalka* ("the original"). |
| forklaring (explanation) | sharraxaad (sharraxaadda); verb *sharax* / *loo sharxo* | proposed | `privacy.row4`, `result.summary_label`, `result.lang.header`, `a11y.hint.disclosure`, `aisheet.heading`, `aisheet.row1`, `aisheet.row4`, `settings.ai_info`, `hsheet.row2`, `redact.cta`, `a11y.hint.send`, `processing.a11y.progress`, `settings.support_line` | Consistent. *sharraxaadda* (12 letters) breaks at AX5 in the Language Switcher row and the Settings row; any form of the word breaks there (L-02, L-03). |
| frist, as label | Waqtiga kama dambaysta ah | proposed | `deadline.label` | See frist above. Founder question on adding "(frist)". |
| brevets dato (letter date) | taariikhda warqadda | proposed | `review.label.date`, `deadline.anchor_label`, `low.date`, `history.row.letter_date` | Consistent. Breaks at AX5 in the nested quote label (L-05). *taariikh* is also used for "history" (call history, browser history) in `confirm.delete_everything.note`: collision, S-04. |
| Fra brevet (quote label) | Warqadda waxaa ku qoran: | proposed | `quote.from_letter` (under every quote on Result, Low Confidence, Text Review, contact) | 24 chars vs EN 16. *Warqadda* breaks at AX5 (L-04). |
| ID-nummer / fødselsnummer / D-nummer | lambar aqoonsi (Lambarka aqoonsiga, Lambarrada aqoonsiga, lambarkaaga aqoonsi) | proposed | `privacy.row2`, `redact.count.some`, `redact.count.none`, `redact.chip`, `processing.reassure.some`, `processing.reassure.none`, `hsheet.row2` | Root consistent; possessive placement varies (S-25). *lambar* vs *nambar* is a regional/spelling question for the founder. Chip breaks at AX5 (L-01). Candidate short form: *Lambar ID* (uses the "ID" that the NB and EN labels also use). |
| nummer fjernet (generic) | [lambar waa la saaray] | proposed | `result.number_removed` | Intentionally different from the chip (any long number, not only ID). See S-34. |
| lagrede brev / history | Warqadaha la kaydiyay (list, title, setting); *kaydinta* (the on/off switch) | proposed | `primer.link.history`, `history.title`, `settings.history`, `settings.history.on_line`, `hsheet.row1`, `confirm.delete_all.title`, `settings.history.turn_off_button` vs `hsheet.cta`, `confirm.turn_off.title` | **Drift** (S-08), mirrors the EN "history" / "saved letters" split (F-4). Founder picks. |
| lagre (save) | kaydi / kaydin / kaydsan | proposed | `result.keep`, `privacy.row3`, `history.*`, `hsheet.*`, `settings.*` | Spelling drift: `redact.sensitive_note` (reserved, not shown) has *keydiyay*; everywhere else *kaydiyay* (S-10). |
| slette (delete) | tirtir | proposed | `result.delete`, `confirm.*`, `history.delete_all`, `settings.delete_all`, `settings.history.turn_off_button` | Consistent. No concerns found. |
| KI / AI | AI (English loanword, unglossed) ; glossed once as *barnaamij kombiyuutar (AI)* | proposed | `privacy.row4`, `result.disclosure`, `result.summary_label`, `settings.ai_info`, `aisheet.row1` | **Loanword** (S-14). Gloss appears only in the AI sheet, after the user has already seen "AI" twice. Candidates: (a) keep *AI* as a recognised word; (b) *AI (barnaamij kombiyuutar)* on first use; (c) *sirdoon macmal ah (AI)*. Founder decides. |
| datatjeneste / dataprogram (computer service / program) | kombiyuutar (*barnaamij kombiyuutar*, *adeegga kombiyuutarka*, *lagu tababaro kombiyuutar*) | proposed | `aisheet.row1`, `settings.support_line`, `privacy.row3` | Used both for "AI" and for "the service". See S-13. |
| avsender (sender) | cidda soo dirtay; *Waxaa soo diray {sender}*; label *Ka yimid*; question *Yaa soo diray warqadda?* | proposed | `review.label.sender`, `result.sender_type`, `low.from`, `low.subline.a_unknown`, `low.pick_sender`, `picker.heading`, `aisheet.row3` | Label *Ka yimid* ("came from") vs sentence *Waxaa soo diray* ("sent by"): different forms for label and sentence, same meaning. No concerns found. |
| kommune | Kommune (kept as a Norwegian name); *Kommune-kayga* | proposed | `picker.kommune` | **Loanword with Somali possessive** (S-37); ui-designer was unsure. Candidates: (a) *Kommune-kayga*; (b) *Kommunaha aan ku noolahay*; (c) *Degmadayda (kommune)*. |
| inkasso | shirkad deyn soo ururisa (inkasso) | proposed | `picker.bank` | Glossed. Long (L-10). |
| offentlig kontor | xafiis dowladeed | proposed | `privacy.not_office`, `about.body` | Same phrasing in both, as intended. No concerns found. |
| offentlige avsendere | hay'adaha rasmiga ah | proposed | `picker.provenance` | No concerns found. |
| telefon | taleefan (taleefankaaga, taleefankan) | proposed | Many | *taleefan* vs *telefoon*: regional/spelling, founder. |
| kamera | kamarada | proposed | `primer.sentence`, `primer.camera_on`, `denied.sentence`, `denied.step2` | `denied.step2` names the iPhone row, which will read *Kamera* (phone language), not *Kamarada* (S-07). |
| Innstillinger (the app's own settings) | Dejinta | proposed | `primer.link.settings`, `settings.title` | The same word is used for the iPhone's Settings app (next row): collision, S-06. |
| Innstillinger (the iPhone Settings app) | Dejinta; *barnaamijka Dejinta* | proposed | `denied.sentence`, `denied.step1`, `denied.cta`, `denied.manual_heading` | iOS has no Somali; the app the user must find is labelled *Innstillinger* or *Settings* (S-06). |
| app | barnaamij (barnaamijka) | proposed | `denied.manual_heading`, `settings.support`, `settings.support_line`, `settings.delete_all_line` | *barnaamij* is also a TV or radio programme. Candidates: (a) *barnaamij*; (b) *app-ka*; (c) *abka*. Founder (S-41). |
| side (page) | bog (bogga, bogag, bogagga) | proposed | `multipage.*`, `page.*`, `pageactions.remove`, `fulltext.*`, `unread.tip2`, `unread.tip3` | Consistent. "{n} ee {total}" for "n of total": S-28. |
| skanne (scan) | sawir (verb) | proposed | `primer.cta`, `review.no`, `low.scan_again`, `multipage.retake`, `history.empty` | *sawir* is also the noun "photo"; see S-33. |
| nettleser (browser) | biraawsar (biraawsarka, biraawsarkaaga) | proposed | `link.note`, `confirm.delete_everything.note` | **Loanword** (S-35). |
| lenke (link) | link (*linkigan*) | proposed | `picker.provenance` | **Loanword** (S-36). Buttons say *Fur {domain}* and avoid the word. |
| sikkerhetskopi (backup) | kaydka nuqulka (backup) | proposed | `hsheet.row4` | Bracket word is English, while the phone (Norwegian) says *Sikkerhetskopi*; S-39. |
| personvernerklæring | Siyaasadda asturnaanta | proposed | `privacy.policy_link`, `settings.privacy` | No concerns found on consistency; founder to say whether the formal term is familiar to the persona. |
| språk (language) | luqad (Luqadda, luqaddaada) | proposed | `lang.heading`, `lang.a11y.current`, `settings.language`, `result.lang.header`, `settings.delete_all_line` | *luqad* vs *luuqad*: spelling, founder. *Af* ("language", as in *Af-Soomaali*) is a shorter candidate for the switcher (L-03). |
| endonyms | Soomaali · Norsk · English | proposed | `lang.option.*`, `result.lang.*`, Settings value | *Soomaali* breaks at AX5 in the switcher row; no shorter correct form exists (L-07). Founder confirms spelling. |
| dato (date) | taariikh | proposed | see "brevets dato"; `review.label.date_sentence`, `multipage.softcap` | Collides with "history" in `confirm.delete_everything.note` (S-04). |
| versjon | Nooca | proposed | `about.version` | Collides with *nooc* = letter type (S-05). |
| kontakt | La xiriir | proposed | `contact.label`, `low.subline.a`, `low.subline.a_unknown` | *xiriir* also means "connection" in `privacy.not_office`. Both readings fit their context; no concerns found. |
| dagpenger | lacagta shaqo la'aanta (dagpenger) | proposed | `example.summary.p1`, `example.summary.p2` | AI-output example only. Glossed in the Somali-first order. |
| meldekort | meldekort (warbixin) | proposed | `example.item2` | **Gloss order reversed** compared with every other term (S-09). |
| arbeidssøker | qof shaqo raadinaya (arbeidssøker) | proposed | `example.item3` | Glossed in the Somali-first order. No concerns found. |
| kroner | kroon | proposed | `example.summary.p2` | **Loanword** (S-38). Candidates: *kroon*, *karoon*, *kroner*. |
| uke (week) | toddobaad; "6 toddobaad gudahood" | proposed | `example.summary.p3`, `example.item1`; evals 3.4 | Matches the evals score-2 anchor wording. No concerns found. |
| Ikke nå | Hadda maya | proposed | `primer.not_now`, `denied.not_now`, `feedback.skip`, `hsheet.not_now` | S-30. |
| Ferdig | Dhammaatay | proposed | `multipage.done`, `result.done` | S-31. |
| Sjekk dette / Usikker (badges) | Hubi tan / Lama hubo | proposed | `badge.check_this`, `badge.not_sure` | No concerns found. *Hubi tan* is a UI badge, not the forbidden advice pattern *hubi inaad*. |

## 4. Founder decisions

Recorded verbatim, with date. Empty: no Somali term or string has been
decided yet.

| Date | Term or slot | Founder's words (verbatim) | Resulting status |
|---|---|---|---|
| | | | |

## Change log

| Date | Change | By |
|---|---|---|
| 2026-12-20 | File created from strings.md (Phase 6 draft) and evals/README.md 3.4; 6 public-sector terms, 2 other letter types, 42 recurring concepts; all `proposed`; varsel conflict (ogeysiis vs digniin) and klage word-order drift recorded | somali-language-reviewer |
