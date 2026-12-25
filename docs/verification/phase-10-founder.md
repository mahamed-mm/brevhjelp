# Phase 10: what needs your answer

Written for Gate 10, 25 December 2026. You can approve the gate and answer the rest later: each part says when the answer is needed. Every ruling of the phase stands in `docs/decisions.md`.

> **25 December 2026:** Gate 10 is passed ("APPROVED") and the branch is on `main`. No question below was answered by that; each stays open until you answer it.

## 1. Before a real letter is sent

1. **"Sent without your ID number" and "ID numbers are removed" can be untrue.** The app removes every ID number it recognises, but a few rare printed forms are missed. The app needs words like "the ID numbers we found", and one sentence on the preview: what to do if you still see your number. This is also legal question 22 in `docs/dpia-draft.md`.
2. **"Not used for training"** (privacy promise and policy) is only true when the data agreement (DPA) is in force.
3. **Boxed digits (P100):** nine or more digits in boxes near a label are removed. Five or more would catch more, but would also remove boxed deadlines. Is nine right?

## 2. Five things I chose for you on the night of 24 December

| # | I chose | You can change it to |
|---|---|---|
| 1 | iOS 17 stays the minimum; only iOS 27.2 is tested. An older phone is tested at the start of Phase 11 | Download an iOS 26 simulator (about 8 GB), or raise the minimum |
| 2 | Somali words that mean a deadline: "ka hor", "ugu dambayn" / "ugu dambeyn", "waqtiga kama dambaysta ah". The app only recognises them and never shows them | Say which are wrong or missing (part 3) |
| 3 | When the letter does not prove who sent it, no name is shown | Show the name with "Check this" |
| 4 | The button to an office's website comes only when the letter proves the sender | – |
| 5 | "About Brevhjelp" says version 1.0 | Another number |

## 3. Somali

**Words the app does not have yet.** Nothing was invented; today it shows an existing sentence or nothing.

1. Saving failed, deleting failed, and a saved letter that cannot be read.
2. A question before all photos of a letter are dropped (Cancel and "Start over" with two pages or more).
3. "Only pages 1 to N are sent."
4. A phone number that stands in the letter but cannot be called.
5. "1 of 3" for the language choice.

**Does it fit?**

6. "Lama helin" now stands after "From" when the sender is not proven. When nothing else could be read either, the card "What we could read" holds only that line. Should the card go away then?
7. `aisheet.row4`, "You can open it at any time", speaks of a letter, but is also shown from Settings, where there is none.
8. "Sender teksten …" breaks before the dots at the largest text size.
9. The 25 flags in `docs/somali-review-phase10.md`. The eight under "Could mislead a user" come first.

**How it is written** (before the first real answers from the AI, Phase 9 Part B; used only to recognise a date or a deadline):

10. Is "kahor" also written in one word? Are "inta ka horreysa" and "wixii ka horreeya" a deadline too?
11. "Ma heli doontid lacag ka hor 1 Janaayo" is a start, not a deadline. Is that common wording?
12. Does "go'aanka kama dambaysta ah" mean "final decision"? Then it must not count as a deadline.
13. Does "ilaa" mean a deadline? Which words stand between two numbers ("3 ilaa 6", "3 ama 6")?
14. How are the months spelled, and is a month ever shortened to "mar" or "dis"? How are the 11th and 12th month written with numbers?
15. Which number words stand before "toddobaad", "maalmood" and "bilood", and in which spellings?
16. How is "within a month", "a week" or "a day" written without a digit?
17. Are there other words or forms for week, day and month ("todobaad", "toddobaadka", "usbuuc", "sanad", "cisho")?
18. Can digits have an ending before the unit ("14-ka maalmood")? Can the unit stand before the number?
19. How are "every 14 days" and "working days" written?

## 4. How the app works

1. **The deadline before the explanation, at every text size?** In Somali it now begins just below the first screen. At the largest sizes it stands first already. My suggestion: yes. It changes the order you approved in Phase 6.
2. **The support page** asks for support, but its only button is "No thanks". My suggestion: hide it until people can pay.
3. **A letter that is left open** stays in memory with its photo until iOS ends the app. My suggestion: end it after an hour in the background, because phones are often shared. The cost is a new scan.
4. **Counts for each type of letter** are stored, go into the iCloud backup, and nothing reads them. My suggestion: leave them out until the sessions in Phase 13 need them.
5. **A question that deletes** opens half a second after the last tap, so that a quick second tap cannot delete. Does it feel too slow?
6. **A photo in the page prompt** can be tapped, but nothing shows it. Add a sign?
7. **The titles of Settings and Saved letters** stay small at the largest text, as you chose on 20 December. Keep it?

**Changed on 24 December; you can say no:**

8. At the largest text sizes the deadline, "We're not sure" and the scan button come first (P191).
9. "Nothing is saved …" stands above Done (P192).
10. "Not now" is gone from the first start screen (P195).

**Different from Figma:** the list with reasons is in `design/snapshot-coverage.md`. The ones you will notice: one "Cancel" on the page prompt ends the letter (P109), nothing can be copied (P57), the letter viewer shows one page at a time (P108), and "Delete this" on a fresh result leads to the list (P95).

## 5. What the safety rules cost

The app shows "not sure" rather than a wrong deadline. So some correct explanations are lost:

- A date in the explanation must stand in the letter. A deadline must be written there as one, in words the app knows (P123, P132, P199, P203).
- A length such as "6 weeks" must stand in the letter (P200, P213, P214).
- **Still possible:** a right date or length that belongs to something else in the letter passes, and the AI's own sentences can name another office. The first evaluation with the real AI will count both.

How often this happens is not known before that evaluation.

## 6. Practical

1. ~~**Push**~~ Done on 25 December 2026 (pull request 11).
2. **Pictures:** the pictures of the screens were taken several times and make the repository large. ~~Squash when `phase-10` goes to `main`?~~ Merged on 25 December 2026 without squashing, so the older pictures stay in the history.
3. **Before TestFlight:** app icon, privacy manifest (`PrivacyInfo.xcprivacy`) and build number.
4. **Phone checklist:** `phase-8-device.md`, with a part "Added in Phase 10", at the start of Phase 11. No real letter before its item 1.
5. **Three lines proposed for `phase-9-founder.md`**, not added; say yes or no:
   - Item 2: "Set the account's retention mode for Bedrock to `none` (DPIA R-21), and write down the date. A model that needs retention must then fail." How this is set in AWS has not been checked.
   - Item 5: "The words for a time limit in Somali, 'mar' and 'dis' as months, and the questions on lengths" (part 3 above).
   - Before "After items 1–9": "Claude's part before the first call is in `docs/ai-pipeline.md` 9.1, points 1 to 8. Part B does not start before both lists are done."
