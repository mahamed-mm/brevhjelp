# Somali language review: Phase 10 (the built screens)

Reviewer: somali-language-reviewer. Date: 2026-12-24. Branch `phase-10`, commit 9d60e8d.

**Nothing here is approved.** This is a list of doubts for the founder, who
alone approves Somali. Every Somali word below, also in the questions, is
`[SO: needs founder review]`. No text in the app or in
`design/mockups/strings.md` was changed.

"Largest text" means the pictures `so-light-ax5.png` in
`SnapshotTests/References/<screen>/`.

## 1. Flags

### Could mislead a user (8)

| # | Key or picture | Somali as it stands | What is odd | Question |
|---|---|---|---|---|
| 1 | `low.understood_label`, picture `low.a` | "Waxa aan akhrin karnay" | It stands over the facts the app **did** read. *aan* can be "we" or "not", so it may be heard as "what we could **not** read". The ending *karnay* says "could", but a listener may miss it. | Can this be heard as "what we could not read"? Yes / no |
| 2 | `pageactions.cancel` on the page question, pictures `pages.*` | "Ka noqo" | Here the button ends the letter and all its pages are lost at once, with no question first. "Dib u noqo" is Back and "Ku noqo …" is Back to. In the small dialog for one page, the same "Ka noqo" only closes the dialog. | Will a user take "Ka noqo" for "go back"? Yes / no. If yes: which word says that the letter is dropped? |
| 3 | `privacy.row2`, pictures `promise`, `settings.policy` | "Lambarrada aqoonsiga waxaa laga saaraa taleefankaaga ka hor inta aan waxba la dirin." | From Phase 6 (S-12), still open and now on two screens. It can be read as "removed **from** your phone", not "**on** your phone". It is a privacy promise. | Does it say clearly that the phone itself removes the numbers? Yes / no |
| 4 | `denied.step1`, `denied.step2`, `denied.cta`, pictures `denied.*` | "Fur Dejinta", "Taabo Kamarada" | From Phase 6 (S-06, S-07), still open. The phone has no Somali: it says "Innstillinger" and "Kamera". "Dejinta" is also the app's own settings page, so the user may look there. | Should the phone's own word stand beside the Somali one? Yes / no |
| 5 | Limit words in the code | Not in the list: "aan ka dambayn", "aan ka dambaynin" | If the AI writes "no later than" this way, the app does not see a time limit. A wrong deadline can then pass, if its date is printed somewhere in the letter. | Is this a usual way to say "no later than"? Yes / no. Which spelling? |
| 6 | Limit words in the code | Not in the list: "maalinta ugu dambaysa", "taariikhda ugu dambaysa" | Same risk as 5. The list has "ugu dambayn" but not "ugu dambaysa". Phase 6 also offered these two as a shorter label for "deadline" (L-09). | Do both mean "deadline"? Yes / no |
| 7 | Limit words in the code | Not in the list: the spelling with **n**: "kama danbaysta ah", "ugu danbayn" | Same risk as 5. The list only has the spelling with **m**. | Do people write it with n? Yes / no |
| 8 | Limit words in the code | Not seen: "ka hor inta aan la gaarin 23 Janaayo", "wuxuu ku eg yahay 23 Janaayo" | Same risk as 5. The code wants "ka hor" straight beside the date (only a few words such as "taariikhda" may stand between). "ku eg" is not in the list. | Are both used for a deadline? Yes / no for each |

### Reads oddly (10)

| # | Key or picture | Somali as it stands | What is odd | Question |
|---|---|---|---|---|
| 9 | `result.sender_type`, `low.from` with a name in it | "Waxaa soo diray NAV." | The verb is masculine for every sender. Elsewhere the sender is feminine: "cidda soo dirtay", and in the example text "NAV ay ka shaqaysay". | Is "soo diray" right for NAV, Skatteetaten, Oslo kommune and a bank alike? Yes / no |
| 10 | `settings.support_line`, picture `settings.support` | "Taageeradaadu waxay bixisaa adeegga kombiyuutarka …" | *bixisaa* is "pays" but also "gives". Without a word for "cost" it may say "your support provides the computer service". | Does it clearly say "pays for"? Yes / no |
| 11 | `primer.dialog_hint`, picture `primer.first` | "Taleefankaagu wuu ku weydiin doonaa. Taabo [Tillat]." | It is the first sentence on the screen. The camera is only named in the text below it, so "will ask you" has no "what about". | Is it clear without the word "camera"? Yes / no |
| 12 | `badge.not_sure`, last card in picture `history.list` | "Lama hubo" and under it "La kaydiyay Oktoobar 12, 2026" | On a letter with no sender the mark stands alone over the saved date. It can be read as "not sure if it was saved". | Is it clear that the letter, not the saving, is unsure? Yes / no |
| 13 | `redact.jump`, pictures `redact.*` | "U bood badhanka Dir" | From Phase 6 (S-11), still open. The button is called "U dir si loo sharxo", so no button is called "Dir". | Should the two use the same name? Yes / no |
| 14 | Largest text: `settings.on`, `settings.off`, `primer.*` | "Taageer-adaadu", "kombiyuutar-ka", "taleefankaa-ga" | These words break in the middle, with a hyphen. "Taageer-adaadu" seems to break inside a syllable. | Can such a break stay at the largest size? Yes / no. Is "Taageer-adaadu" a wrong place? Yes / no |
| 15 | Largest text: `components.deadline_banner`, `history.list`, `review.found` | "Janaayo / 23, 2027", "Noofeembar / 3, 2026" | The line ends after the month, and "3, 2026" stands alone. In `history.list` it also happens at the normal size. | Should the month and the day stay on one line? Yes / no |
| 16 | Picture `result.found` | "01.12.2026" in the explanation, "Janaayo 23, 2027" in the deadline box | Two ways of writing a date on one screen. You accepted the second form; the first is example text for what the AI writes. | Should the AI write dates as the app does? Yes / no |
| 17 | Month words in the code | "mar" is read as a short form of March | *mar* is also "time, occasion". From reading the code (not run): "2 mar" (twice) becomes 2 March, and a correct explanation can turn into "not sure". | Does anyone write March as "mar" in Somali? Yes / no |
| 18 | `history.delete_all` and `settings.delete_all` | "Tirtir dhammaan" and "Tirtir dhammaan xogta" | Almost the same words. The first deletes the saved letters, the second everything in the app. | Should the first one name the letters? Yes / no |

### Small (7)

| # | Key or picture | Somali as it stands | What is odd | Question |
|---|---|---|---|---|
| 19 | Largest text: `result.found` (example text) | "… raadinaya (arbeidssøker) / , oo aad shaqo …" | A line begins with the comma, because the Norwegian word fills the line above. | For the designer, no answer needed |
| 20 | Largest text: `components.deadline_banner`, `result.absolute` | «Dato: 12. / 12.2026», «… 23.01. / 2027.» | The date in the letter's quote is split over two lines. The words are Norwegian, but a Somali reader checks the deadline with them. | For the designer, no answer needed |
| 21 | `primer.sentence`, `redact.stays`, `hsheet.row1`, `redact.jump` | "hadhayaa", "hadhaya", "hadhayaan", "badhanka" | Spelled with **dh**. Others write "harayaa" and "batoonka". A question of region, which I do not judge. | Keep the forms with dh? Yes / no |
| 22 | Month spellings in the code | Not found: "Juulyo", "Ogos", "Sitembar", "Meey" | A month that is not found is not checked. The full list is in section 2. | Which of the four are used? |
| 23 | Weekdays in the code | Not in the list: "Salaasa", "Arbaca" | The list has "Talaado" and "Arbaco". "ka hor Salaasa, 5 Janaayo" is then not seen as a time limit. | Are both used? Yes / no |
| 24 | `result.keep`, `result.delete` | "Kaydi warqaddan", "Tirtir tan" | The same letter is "this letter" on one button and only "this" on the other. | Use "warqaddan" on both? Yes / no |
| 25 | `privacy.footer` | "… dadka waaweyn" | It should mean "adults" (18 and over). It might be heard as "older people". | Does it mean "adults" to you? Yes / no |

## 2. What the code knows today

File: `DocumentCore/Sources/LetterSchema/WrittenDates.swift`. These words are
only recognised, never shown.

**Time limit (provisional):**
- "ka hor", "ugu dambayn", "ugu dambeyn", straight before or after the date.
- "kama dambaysta", "kama dambays", with or without "waqtiga" or "waqti".
- No time limit when one of these stands before "ka hor": bil, bilood,
  toddobaad, maalmood, saacadood, daqiiqo, sano.

A word too many costs a correct explanation. A **missing** word is the
greater risk: a wrong deadline may not be stopped. The five questions in
`night-decisions.md` ("kahor", "inta ka horreysa" and so on) are still open
and are not repeated here.

**Months** (single or double letters count as the same, endings such as -ka
and -da are allowed, and a long name may have one wrong letter or two swapped):

| Month | Somali spellings in the list |
|---|---|
| 1 | janaayo, jannaayo, janwari, janaweri, jannawari, jenaayo |
| 2 | febraayo, feebraayo, febarwari, feebarwari, febraweri |
| 3 | maarso, maarij, maarsi; short: mar |
| 4 | abriil, abriile; short: abr |
| 5 | maayo, maajo, mey (*maayo* and *mey* only beside a day or a year, or after a word such as *bisha*) |
| 6 | juun, juunyo, juuno |
| 7 | luulyo, luuliyo, julaay, juulaay; short: lul |
| 8 | agosto, agoost, ogosto, ogost; short: ogs |
| 9 | sebtembar, sebtember, septembar, sebtambar, sibtambar; short: seb |
| 10 | oktoobar, oktoober |
| 11 | nofembar, nofember, novembar; short: nof |
| 12 | disembar, disember, desembar, dicembar; short: dis |

I doubt the short forms most (see 17). Question: does anyone shorten months
in Somali at all? Yes / no.

**Days:** 23-ka, 23ka, 23-keeda, bisha koowaad, bisha 1-aad, and numbers in
words such as "labaatan iyo saddexda".
**Weekdays:** isniin, talaado, arbaco, khamiis, jimco or jimce, sabti, axad,
most also with an ending.

## 3. Looked at, no concerns found

- **Counts.** The app writes "1 bog", "3 bog", "7 bog" and "1 lambar aqoonsi".
  You accepted this form at Gate 7, so I do not ask again.
- **Buttons at the largest text.** In the pictures I opened, no word on a
  button is cut or broken.
- **Phase 6 length flags L-01 to L-10.** These words are whole in the pictures
  I opened. The pictures are 402 points wide; a narrower phone is not shown.

## 4. The rest, as a count

- Phase 6 made 52 flags (S-01 to S-41, L-01 to L-11). The term list records no
  founder decision on any of them.
- Shown again above: S-06, S-07, S-11, S-12 and L-11 (rows 3, 4, 13, 14).
- L-01 to L-10: see section 3.
- That leaves **37** wording flags in `docs/archive/somali-review-phase6.md`, open and
  not repeated here. The first to decide: S-01 (*ogeysiis* or *digniin*) and
  S-14 ("AI" without an explanation).
- Every Somali string in the app is still `proposed`. None is founder-approved.

## 5. What this review did not cover

- I opened 59 of the 87 Somali pictures at the largest text, and 4 at the
  normal size. The other 28 are single components and variants of screens I did
  open. I did not open the dark ones.
- The long Result pictures are shown to me much reduced, so a small break may
  have been missed there.
- The questions before deleting have no picture of their own that I saw. I read
  their text only.
