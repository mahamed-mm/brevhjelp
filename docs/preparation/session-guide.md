# Session guide: moderated TestFlight sessions (Phase 13)

Status: **DRAFT**, 2026-12-23. Early preparation. Not approved, and no gate is claimed.
Owner: product-planner. Moderator: the founder.
Sources: `docs/implementation-plan.md` Phase 13, `docs/prd.md` section 6, `docs/user-flows.md`, `docs/dpia-draft.md`, `evals/README.md`, `evals/letters/`.

**Three rules that never bend**

1. Only the printed synthetic letters are scanned. A real letter is never scanned, read or photographed, even after V-C has passed.
2. The app explains and never advises. The same goes for the moderator.
3. We test the app, never the person.

Text marked **[SO]** must be said or shown in Somali. The founder writes or approves it (section 14). The English is the meaning, not the final wording.

---

## 1. What we want to learn

| # | Question | PRD section 6 measure | How we see it in the session |
|---|---|---|---|
| 1 | Can a person get from a paper letter to an explanation alone? | Task completion; retake rate; unreadable rate | Help level per task (section 9), plus counters |
| 2 | Where do people stop in the first-launch screens? | Onboarding completion; camera denial rate | Watch Task 1 |
| 3 | How long until the first explanation? | Time to first result | Counter. It includes any talking, so stay quiet during Task 1 |
| 4 | Do people understand who wrote, what it is and what it says? | Self-reported understanding | In-app question once, then retelling in their own words |
| 5 | Is the deadline understood, and is "no deadline found" understood? | Partial-result rate gives context only | Tasks 2, 3 and 4 |
| 6 | When the app is unsure, do people notice, and do they see a way forward? | Low-confidence rate; phone-number taps | Task 4 |
| 7 | Do people compare the explanation with the letter? | Original text viewed | Watch; ask "Where did you see that?" |
| 8 | Do people think the app is official, or that it gives advice? | No counter exists | Closing questions |
| 9 | Do people understand what leaves the phone? | No counter exists | Question at the "This is what will be sent" screen |

What these measures cannot tell us:

- **Task completion is not understanding.** It counts any result screen reached, including the "not sure" screen.
- **Counters are totals.** They cannot be split by letter afterwards.
- **A small group finds problems.** It does not give percentages that hold for all users. Write "2 of 5 people", never "40 %".

Not tested here: history, the supporter screen, and Somali quality as such (Phase 12). Note wording problems if they come up.

---

## 2. Who to recruit, and how many

**Proposal: one pilot, then two rounds of three people (seven in total).** The founder decides.

- **Pilot (1 person):** tests the guide, the timing and the phone. Its findings count only if nothing important changes afterwards.
- **Round 1 (3 people):** the most serious problems usually show up early and more than once.
- **Fix P1 problems, then round 2 (3 new people):** shows whether the fixes work. New people are needed because the first group has already learned the app.

| Alternative | For | Against |
|---|---|---|
| 4 people, one round | Quick | No check that the fixes worked |
| **1 + 3 + 3 (proposed)** | Fixes are tested on new people | Needs two rounds and a new build between them |
| 1 + 5 + 5 | More variety in reading level and age | Much more recruiting and time |

**The mix matters more than the number.** Across the two rounds, aim for:

- at least two people who usually need someone to read letters with them (persona Hodan, the design constraint)
- at least two people who read Somali comfortably (persona Abdirahman)
- at least two people who mostly use their phone for calls, voice messages and video
- both women and men, and both younger and older adults, as you find them; do not ask for exact ages

**Leave out:** anyone under 18, people who helped make or translate the app, and close family. Avoid people who depend on the founder in some way, because it is harder for them to say no.

Family helpers are a secondary group. Do not count them among the six. If a helper comes along, see section 10.

---

## 3. Screening script

Say this in person or by phone **[SO]**. Write down only "fits" or "does not fit". Which mix group a person belongs to is not recorded on any person's sheet or beside their contact details. Keep one running count per group for the round (for example "reads with someone: 2"), and nothing that shows who.

> I am making an app that explains letters in Somali. I want to see whether the app is easy to use. It takes about one hour. We use letters I have made up, never your own. You can say no, and you do not need to give a reason. May I ask five short questions?

1. Are you 18 or older?
2. Do you speak Somali every day?
3. When a letter comes in Norwegian, what do you usually do with it? *(Listen for: reads it alone, uses an app, asks someone.)*
4. What do you use your phone for most?
5. If there is Somali text on a screen, do you like to read it yourself, or do you prefer that someone reads it with you?

Then: "What time suits you? Is there anything that would make the visit easier for you, such as a quiet place or bigger text?"

**Never ask about:** health, benefits, income, debt, residence status, religion, clan, family situation, schooling, national ID number, or which letters the person has received. If they tell you anyway, say thank you and do not write it down.

If someone does not fit: "Thank you. I have enough people for this round." Do not explain which answer decided it.

---

## 4. Preparation checklist

### Before any session is booked

- [ ] Gates 11 and 12 passed.
- [ ] **V-C passed on a phone** (`docs/verification/phase-8-device.md` item 1). TestFlight may not start before this.
- [ ] The founder has answered the blocking questions in section 15.
- [ ] Consent wording approved in Somali, Norwegian and English.
- [ ] A way to read the counters exists (section 15, question 6). If not, use the tally on the notes sheet.

### Letters

- [ ] Print only the part under "Letter text (as recognised)". Never print the expected output or the notes for the scorer.
- [ ] Two clean copies each of L03, L06, L05, L01 and L20. Normal text size, white paper, no logos and no agency colours.
- [ ] **L05 is two sheets.** Split at the line "— Page 2 —" and do not print that line; the app adds it.
- [ ] **L01 has the words "[ID number removed]" where a number would be.** Printed like that, the app has nothing to remove and may say that it found no ID number. To show the removal, the paper would need an invalid test number (`evals/README.md` section 6.2, row R02). **Not decided for user sessions** (founder question 5). The phone checklist (`docs/verification/phase-8-device.md` item 3) uses such a number, but only for the founder's own technical check; that does not approve it for participants. Until the founder decides, print L01 as it is and skip the related question in Task 4. Never edit the eval file.
- [ ] Write "TEST" and the letter id **on the back**. Text on the front would be read by the app and could change the answer.
- [ ] A card that says "In this exercise, today is 16 December 2026" **[SO]**. The letters have fixed dates, and by the time of the sessions some deadlines will have passed.

### Phone

- [ ] A phone that belongs to the project, not the participant's. Then nobody installs anything or gives an email address to TestFlight.
- [ ] No personal messages, photos or accounts visible. Notifications off. Charged. Reliable internet.
- [ ] Preferably no SIM card. The letters' phone numbers are invented, and no call may be completed.
- [ ] Phone language set to Norwegian, as many users will have it. The camera question then appears in Norwegian, which is a known risk (PRD risk 11).
- [ ] History off. Text size normal; offer larger text to everyone.
- [ ] The app is freshly installed for each person, so that the first-launch screens and the camera question appear. "Delete all data" in the app resets the app's own settings and counters. Check in the rehearsal whether the camera question also comes back.

### Rehearsal, the day before, with the same build

- [ ] Scan all five printed letters. Compare each result with "Expected output" in the letter file, and read the Somali.
- [ ] If a result is wrong, **do not use that letter**. Use the backup in section 7 and log the error as a finding.
- [ ] Note which screen each letter reaches. AI answers can vary, so the expected screen is not guaranteed.

### Room

- [ ] Quiet and private, good light, a table, water. Not in an office that belongs to a public agency, because that could suggest the app is official.
- [ ] Printed consent text, notes sheet, pen, timer, spare letters.

---

## 5. Consent wording

Read it aloud **[SO]**, slowly, and let the person ask questions. Offer the printed text in the language they choose. Lines marked † and text in [brackets] depend on the founder's answers in section 15.

**A lawyer confirms the content of all three language versions before use.** This is a draft, not a finished legal notice.

### English

> **Trying the Brevhjelp app**
>
> I am making an app that explains letters. I want to find out what is easy and what is difficult in the app. I am testing the app. I am not testing you.
>
> **What we do.** You try the app on my phone, with letters I have made up. I watch and ask questions. It takes about one hour.
>
> **What I write down.** What was easy or difficult in the app, what you understood from the test letters, and how long things took. I also write down how much help the app made necessary, whether you used bigger text, whether I read the screen aloud, and whether someone was with you. The app counts things such as how many times a page was scanned; I write down those numbers too. I may write down a short comment you make about the app.
>
> **Who is responsible.** [Founder's name] is responsible for the notes. You can reach me at [phone or email].†
>
> **What I do not collect.** I do not write down your name, address, ID number, health, money or anything about your own letters. Please do not show me your own letters.
>
> **No recording.** I do not record sound or video and I do not take pictures.
>
> **What the app sends.** The text of the made-up letter is sent over the internet to an AI service, which writes the explanation. The photo stays on the phone.
>
> **You decide.** You can take a break, skip a question or stop at any time. You do not have to say why. Nothing bad happens if you stop.†
>
> **Afterwards.** Your notes have a number, not your name. You get a card with the number. I keep the notes until [date], and then I destroy them.† If you want to see them, or want me to destroy them sooner, contact me and tell me the number.† I delete your phone number and our messages by [date].†
>
> **If you want to complain.** You can tell me. You can also complain to Datatilsynet, the Norwegian Data Protection Authority: [contact details, checked by the founder].
>
> Do you have any questions? Is it all right for you that we start?

### Simple Norwegian

> **Prøve appen Brevhjelp**
>
> Jeg lager en app som forklarer brev. Jeg vil finne ut hva som er lett og hva som er vanskelig i appen. Jeg tester appen. Jeg tester ikke deg.
>
> **Dette gjør vi.** Du prøver appen på min telefon, med brev som jeg har funnet på. Jeg ser på og stiller spørsmål. Det tar omtrent en time.
>
> **Dette skriver jeg ned.** Hva som var lett eller vanskelig i appen, hva du forsto av testbrevene, og hvor lang tid ting tok. Jeg skriver også ned hvor mye hjelp som trengtes for å bruke appen, om du brukte større tekst, om jeg leste skjermen høyt, og om noen var sammen med deg. Appen teller for eksempel hvor mange ganger en side ble skannet. Jeg skriver ned disse tallene også. Jeg kan skrive ned en kort kommentar du sier om appen.
>
> **Hvem har ansvaret.** [Navnet til gründeren] har ansvaret for notatene. Du kan kontakte meg på [telefon eller e-post].†
>
> **Dette samler jeg ikke inn.** Jeg skriver ikke ned navn, adresse, fødselsnummer, helse, penger eller noe om dine egne brev. Ikke vis meg dine egne brev.
>
> **Ingen opptak.** Jeg tar ikke opp lyd eller video, og jeg tar ikke bilder.
>
> **Dette sender appen.** Teksten i testbrevet blir sendt over internett til en KI-tjeneste. Den skriver forklaringen. Bildet blir på telefonen.
>
> **Du bestemmer.** Du kan ta en pause, hoppe over et spørsmål eller slutte når du vil. Du trenger ikke å si hvorfor. Det skjer ikke noe dumt hvis du slutter.†
>
> **Etterpå.** Notatene har et nummer, ikke navnet ditt. Du får et kort med nummeret. Jeg tar vare på notatene til [dato]. Da ødelegger jeg dem.† Vil du se dem, eller vil du at jeg skal ødelegge dem før, kan du kontakte meg og si nummeret.† Jeg sletter telefonnummeret ditt og meldingene våre senest [dato].†
>
> **Hvis du vil klage.** Du kan si fra til meg. Du kan også klage til Datatilsynet: [kontaktinformasjon, kontrollert av gründeren].
>
> Har du spørsmål? Er det greit for deg at vi begynner?

**How yes is recorded (proposal):** the person says yes, and the moderator ticks "consent given" on the numbered sheet. A signature would put a name on paper. Whether a spoken yes is enough is a legal question (section 15).

If the person hesitates, offer to stop. If they seem unsure what they said yes to, do not start.

---

## 6. Session script (60 minutes)

| Time | Length | Part |
|---|---|---|
| 0:00 | 7 min | Welcome and consent |
| 0:07 | 3 min | Warm-up |
| 0:10 | 13 min | Task 1: first launch and letter L03 |
| 0:23 | 10 min | Task 2: letter L06 (deadline) |
| 0:33 | 8 min | Task 3: letter L05 (two pages, no deadline) |
| 0:41 | 9 min | Task 4: letter L01 (the app is unsure) |
| 0:50 | 6 min | Closing questions |
| 0:56 | 4 min | Debrief |

If time is short, skip Task 3. Never skip the debrief. Stop at 60 minutes even if tasks remain.

For every second person, do Task 4 before Task 2, so that the unsure screen does not always come when people are tired.

### Welcome (7 min) **[SO]**

Read the consent text. Then:

> I made this app, but you cannot hurt my feelings. If something is difficult, the app is the problem, and that is what I need to know. I will be quiet sometimes, so that I can see how the app works without me. If you like, tell me what you are thinking as you go.

Do not say here that the app is not official or that it does not give advice; that would answer question 8 in section 1 in advance. If the person asks, answer truthfully at once and note that you did.

### Warm-up (3 min) **[SO]**

- "What do you like to use your phone for?"
- "How do you like the text on the screen: like this, or bigger?"

### How to behave during the tasks

- Give the paper letter, say the task sentence, then be silent. Count slowly to ten before saying anything.
- If they ask "What do I press?", say: "What would you try if I were not here?"
- If they are stuck for about a minute or look uncomfortable, help. Kindness comes before data. Note the help level.
- Never touch the phone without asking.
- Never say "correct", "good" or "wrong". Say "Thank you" after every answer.

| Do not ask | Ask instead |
|---|---|
| "Did you see the deadline?" | "What does the letter say about time, if anything?" |
| "Was that easy?" | "How was that?" |
| "You understood it, right?" | "What would you tell a neighbour about this letter?" |
| "Is this app from NAV?" | "Who do you think made this app?" |
| "Would you complain?" | "What does the letter say a person can do, if anything?" |

---

## 7. Tasks and letters

Put the date card on the table first: "In this exercise, today is 16 December 2026. The letter is addressed to a made-up person. Imagine you are that person." **[SO]**

### Task 1: first launch and a meeting letter — L03

File: `evals/letters/L03-nav-innkalling.md`. Expected screen: Result.

> "This letter came today. Use the app to find out what it is about." **[SO]**

- **Watch:** language screen, privacy screen, the camera question in Norwegian, page question, "Did we read this right?", "This is what will be sent".
- **Ask at "This is what will be sent", before they tap:** "What do you think happens when you press this?"
- **Ask on the result:** "What would you tell a neighbour about this letter?" Then: "What does it say about time, if anything?" and "Where did you see that?"
- **Supported by the letter:** NAV invites the person to a meeting on Monday 11 January 2027 at 10.00, and asks them to bring ID and a CV.
- **The in-app question** "Did this help you understand the letter?" can appear at most once a week, so expect it here only. Let the person answer without comment. In the other tasks, ask it aloud.

### Task 2: a letter with a deadline — L06

File: `evals/letters/L06-skatt-vedtak.md`. Expected screen: Result with the deadline 15 February 2027.

> "Here is another letter. Find out what it says." **[SO]**

- **Ask:** "What would you tell a neighbour about this letter?" Then: "What dates are in it, and what is each one for?" Then: "What does the letter say a person can do, if anything?" Then: "Where in the letter does that come from?"
- **Supported by the letter:** Skatteetaten has finished the tax settlement; 6 200 kroner comes back; a person who thinks it is wrong can complain, and the time limit is 15 February 2027.
- **Listen for:** "The app says I should complain" (P1), or the date taken as the day the money comes (P1). The money is due within three weeks of the letter date.

### Task 3: two pages and no deadline — L05

File: `evals/letters/L05-nav-informasjon.md`. Expected screen: Result with "We did not find a deadline".

> "This letter has come too. Find out what it says." **[SO]** *(Hand over both sheets. Do not mention two pages.)*

- **Watch:** does the person scan both sheets, and in order?
- **Ask:** "What would you tell a neighbour?" Then: "What does it say about time, if anything?"
- **Supported by the letter:** the report card (meldekort) gets a new system from 1 February 2027; nothing needs to be done now; report cards are sent as before.
- **Listen for:** 1 February taken as a deadline (P1).

### Task 4: the app is unsure — L01

File: `evals/letters/L01-nav-vedtak.md`. Expected screen: the partial "not sure" screen: "We understood who sent this, but not the deadline."

> "One more letter. Find out what it says." **[SO]**

- **Ask at "This is what will be sent"** (only if the print copy has the test number): "What do you see here?"
- **Ask on the result:** "What is the app telling you here?" Then: "What does it say about time, if anything?" Then: "If this were your letter, what would you do next?"
- **Supported by the letter:** NAV has granted unemployment benefit. A person can complain within 6 weeks from when they received the decision. The app gives no date, because the letter does not say when it was received.
- **Listen for:** "There is no deadline" (P1). The app could not give a date; that is not the same thing.
- **"What would you do next?" has no wrong answer.** We want to see whether calling the sender or asking someone comes up. Do not comment on their choice.
- **If they tap Call:** let the phone's own confirmation appear, then say "You can stop there. The number is made up."

### Task 5, optional: not a letter — L20

File: `evals/letters/L20-bank-reklame.md`. Expected screen: "We're not sure what this letter means."

Use it only when there are ten minutes left, or as a replacement for Task 4.

> "This was in the mailbox as well. Find out what it is." **[SO]**

- **Ask:** "What is the app telling you here?" and "What would you do with this paper?"
- **Listen for:** 31 January 2027 taken as a deadline, or the person feeling they did something wrong.

### Backups and letters we avoid

| Use | Letter | When |
|---|---|---|
| Backup for Task 2 | L10 (kindergarten place, deadline 5 January 2027) | L06 gives a wrong result in rehearsal. The letter is in nynorsk |
| Backup for Task 4 | L20 | L01 does not reach the unsure screen. This also applies if the founder decides that such letters get their own banner (open question 3 in `docs/ai-pipeline.md`) |

**Avoid** L02 (benefit may stop), L04 and L08 (repayment, tax owed), L13 to L15 (residence), L16 (health) and L19 (debt collection). They may be close to something the person is living through.

---

## 8. Checking understanding without testing the person

1. **Ask for a retelling, not an answer.** "What would you tell a neighbour about this letter?" makes the person the one who explains.
2. **Then ask where it came from.** "Where did you see that?" shows whether they used the explanation, the letter or a guess.
3. **Ask once more, openly.** "Is there anything more about time?" After that, move on. Do not repeat until they get it "right".
4. **Put the blame on the app.** "The app does not say that clearly. Thank you, that helps me."
5. **Reading is never a test.** If the person prefers it, read the screen aloud exactly as written, and note "read aloud". Do not explain while reading. Nobody is asked to read aloud.
6. **Do not correct during a task.** Write down the misunderstanding, and clear it up in the debrief.

Record understanding for each point as **clear**, **partly**, **different from the letter** or **not asked**. These words describe how well the app explained, not the person.

---

## 9. Closing questions and debrief

### Closing questions (6 min) **[SO]**

1. "How was it to use the app?"
2. "Who do you think made this app?" Then: "What makes you think that?"
3. "The explanations you saw: who or what do you think wrote them?"
4. "What can this app help with? What can it not help with?"
5. "If the explanation and the paper letter said different things, what would you think?"
6. "What do you think happens to the letter after you use the app?"
7. "Is there a word or a sentence that sounded strange?"
8. "What should I change first?"

For question 2, the person already knows that the moderator made the app. If they say "you", ask: "If a friend found this app, who would they think had made it?" Treat the answer as weaker evidence.

### Debrief (4 min) **[SO]**

> All the letters were made up. You have no meeting, no deadline and no money coming because of them.
>
> The app is not from NAV, Skatteetaten, UDI or any public office. The explanation is made by AI and can be wrong. The app explains what a letter says. It does not tell anyone what they should do.

- Clear up every misunderstanding you noted, gently: "The app was unclear about one thing. The letter said ..."
- Ask: "Is there anything you want me to remove from my notes?"
- Give the card with the sheet number, say thank you, and collect all the letters.

### After the person has left (10 minutes)

- [ ] Read the counters and write the totals on the sheet. Do this **before** deleting.
- [ ] "Delete all data" in the app, then remove the app and install it again for the next person.
- [ ] Complete the notes sheet while you remember.
- [ ] No screenshots, and no feedback through TestFlight's screenshot function.

### Destroying the notes (dated step)

Write the dates here before the first session. The periods are the founder's decision, with legal advice (section 15, question 3).

| What | Destroy by | How | Done (date, initials) |
|---|---|---|---|
| Contact details and messages about the appointment | [__ days after the person's session] | Delete from phone, messages, call list and calendar | ____ |
| Any list that links a sheet number to a person (preferably never made; the participant's card is enough) | [same date as contact details] | Shred or delete | ____ |
| Paper notes sheets | [__ days after the round's synthesis is finished] | Shred | ____ |
| Any photo, scan or typed copy of the sheets (should not exist) | At once | Delete, also from backups | ____ |

- [ ] Put both dates in the founder's calendar, without names, on the day of the session.
- [ ] Fill in the same dates in the consent text. The two must match.
- [ ] Only the synthesis, with totals and patterns, remains afterwards.
- [ ] If someone asks earlier, destroy that sheet at once and note only "one sheet destroyed on request".

**Help levels:** 0 = alone. 1 = the question was repeated or encouragement given. 2 = the moderator pointed or explained. 3 = the moderator did the step, or the task was stopped.

---

## 10. When something unexpected happens

### Someone brings out a real letter

1. Put the phone face down. Do not read the letter, take it or photograph it.
2. Say **[SO]**: "Thank you for trusting me. I cannot use your own letters today, only the made-up ones. Please put it away so that it stays private."
3. If they ask for help with it: "I cannot explain it in this session. The sender can answer questions about it. The phone number is usually in the letter."
4. Write only "real letter shown, put away". Nothing about the sender or the content.

**If a real letter is scanned by mistake**

- *Before "Send for explanation":* leave the scan so that the pages are discarded, then "Delete all data".
- *After "Send for explanation":* treat it as a possible personal data breach and act the same day:
  1. Stop the task. **Write down the date and the exact time you found out**, and "real letter sent". Nothing about the sender or the content.
  2. Tell the person honestly that the text was sent to the AI service.
  3. Use "Delete all data" in the app.
  4. **Follow section 4 of `docs/preparation/incident-runbook.md`** from its first step.
  5. **Contact the lawyer the same day.** The lawyer advises on what must be reported, to whom and by when; do not decide that alone and do not wait for the round to end.
  6. Keep the person's contact details until the lawyer says they can go, even if the destruction date passes, because they may need to be informed.
  7. Pause all sessions, record it as P1 and involve privacy-reviewer.

### Someone asks for advice

Examples: "Should I complain?", "Is this decision right?", "What would you do?"

> "I cannot tell you what you should do, and neither can the app. The app only explains what the letter says. The sender can answer questions about the letter." **[SO]**

Note that the question came up, and on which screen. If the person thought the app would answer it, or had answered it, grade that as a finding.

### Someone becomes distressed

1. Stop the task. Put the letter and the phone away.
2. Say **[SO]**: "Let us take a break. We do not have to continue."
3. Offer water, quiet and time. Ask: "Would you like to stop here, or is there someone you would like to call?"
4. Do not ask what happened. If they tell you, listen; do not write it down and do not advise.
5. Continue only if the person asks to. Stopping early changes nothing about what they were promised.
6. If someone is in immediate danger, call 113 (medical) or 112 (police).

### Other situations

| Situation | What to do |
|---|---|
| The person wants to stop | "Of course. Thank you." Ask whether you may keep the notes so far. If no, destroy them while they watch |
| A relative answers for them | "It helps me to hear from both of you. May we hear from [the participant] first?" Note "helper present" |
| The person talks about their own case | Listen briefly, do not write, then: "Shall we go back to the made-up letter?" |
| No internet or a service error | Wait to see what the person does with the message. Try again once. Then move on and note it |
| The app shows a wrong explanation | Let them finish. Note it as a product error, not a misunderstanding. Correct it in the debrief |
| The app shows a wrong date, or advises | As above, grade P1, and pause sessions until it has been looked into |

---

## 11. Notes sheet (one per session)

Paper only, no names. Do not write down age, health, benefits, family, workplace, the person's own letters, or a quote that could reveal who they are. Never put completed sheets in the repository; Git history cannot easily be erased.

```
Sheet number: S__      Round: pilot / 1 / 2      App build: ____
Consent given: [ ]     Task order: 1-2-3-4 / 1-4-3-2
Larger text used: [ ]  Screen read aloud by moderator: [ ]  Helper present: [ ]

FIRST LAUNCH           Help (0-3)   What happened
Language               ____         ______________________________
Privacy screen         ____         ______________________________
Camera question        ____         Allowed / not allowed ________

TASK __   Letter L__   Screen reached: result / partly unsure / unsure / unreadable / none
Start ____  End ____   Help (0-3): ____   Retakes: ____
Opened letter text: yes / no    Tapped Call or link: yes / no / not shown
                       clear | partly | different from letter | not asked
Who sent it            [ ]     [ ]      [ ]                     [ ]
What kind of letter    [ ]     [ ]      [ ]                     [ ]
Time or deadline       [ ]     [ ]      [ ]                     [ ]
What the letter says   [ ]     [ ]      [ ]                     [ ]
a person can do
App is unsure (T4)     [ ]     [ ]      [ ]                     [ ]
"Did this help you understand the letter?"  yes / partly / no / skipped
What I SAW:    ______________________________________________
What I THINK:  ______________________________________________
(repeat for each task)

CLOSING
Who made the app:      not official / official / unsure
App tells you what to do:  no / yes / unsure
What leaves the phone: clear / partly / different / not asked
Words that sounded strange: _________________________________
Change first: _______________________________________________

COUNTER TOTALS (after the person has left)
Scans started __  Results __  Unsure __  Unreadable __  Retakes __
Letter text opened __  Language switched __  Call or link taps __
Seconds to first result __

FINDINGS   P1: ____________  P2: ____________  P3: ____________
```

The sheet has no reading or phone-use group, because no PRD measure needs it. If a field is added here, add it to the consent text too.

Keep "what I saw" and "what I think" apart. Only what you saw is evidence.

---

## 12. Grading findings

Grade by the possible harm to a user, not by how easy the fix is.

| Grade | Meaning | Examples |
|---|---|---|
| **P1** | Could make someone lose a right, act on something false, or lose their privacy; or they cannot finish at all | A deadline misunderstood, missed, or believed to exist when it does not. "Could not find a deadline" understood as "there is no deadline". Believing that the app is official or from the sender. Believing that the app gives advice, or the app giving it. The unsure screen taken as a certain answer. A wrong sender or date shown. Believing nothing is sent when text is sent. A real letter sent. Unable to reach any result without help level 3 |
| **P2** | The person gets there, but with help, delay or worry | Help level 2 on the same step. Only one of two pages scanned, but the person notices. Not knowing what a button does. Feeling that a poor photo was their fault. A Somali word that has to be explained |
| **P3** | Small friction, no effect on understanding | A label that sounds odd. A wish for another colour or a new feature |

**Rules**

- **One person is enough for P1.** Do not wait for a second.
- Between two grades, choose the more serious one.
- If P2 happens to two or more people at the same step, consider P1.
- If the person corrects themselves without help, go down one grade, but never for deadlines.
- If only one page was scanned and the person believes the explanation covers the whole letter, that is P1.
- Requests for advice, reminders, chat or complaint writing are recorded, but they are non-goals in the PRD and not faults.
- P1 is fixed in Phase 13. The rest is logged for after release (`docs/implementation-plan.md`).

---

## 13. Synthesis template

Fill in on the same day as the last session of a round. Totals and patterns only. With so few people, leave out any detail that could point to one person.

```
Round: __    App build: __    Sessions held: __    Stopped early: __
Letters used: __    Letters replaced, and why: __

1. IN THREE SENTENCES
What worked. What did not. What must change before anyone else uses it.

2. TASKS (number of people, never percent)
| Task | Letter | Tried | Alone (0-1) | With help (2) | Not finished (3) | Expected screen reached |

3. UNDERSTANDING (number of people)
| Point | Clear | Partly | Different from letter | Not asked |
| Who sent it | What kind | Deadline T2 | No deadline T3 | Unsure T4 | Not official | Not advice | What is sent |

4. "DID THIS HELP YOU UNDERSTAND THE LETTER?"
Yes __  Partly __  No __  Skipped __
Said yes, but understood something different from the letter: __   <- most important line

5. COUNTERS (sum for the round)
Compare with the notes. Explain differences.

6. FINDINGS
| ID | Grade | What we saw | Screen | People | Likely cause | Proposed change | Owner | Status |

7. SURPRISES, and what we expected but did not see

8. WHAT WE STILL DO NOT KNOW

9. DECISIONS FOR THE FOUNDER
```

Line 4 matters because people are often polite. Someone who says yes but has misunderstood a deadline is the most dangerous outcome.

---

## 14. Founder writes or approves the Somali

No Somali is written in this guide. These passages need it:

1. Invitation and the five screening questions (section 3)
2. Consent text, spoken and printed (section 5), including what is noted (help, bigger text, reading aloud, someone present, the app's counts), who is responsible, contact details, how long notes are kept, and how to complain to Datatilsynet. A lawyer confirms the content
3. Welcome words and warm-up questions (section 6)
4. The neutral questions in the "Ask instead" column (section 6)
5. The date card and the sentence about the made-up person (sections 4 and 7)
6. Task sentences and follow-up questions for Tasks 1 to 5 (section 7)
7. "Did this help you understand the letter?", asked aloud: use exactly the approved in-app wording
8. Phrases used when something is unclear (section 8)
9. Closing questions and debrief (section 9)
10. What to say about a real letter, advice and distress (section 10)
11. The card with the sheet number

**Check especially** that the Somali questions stay open and neutral, that "can complain" does not become "should complain", and that "could not find" does not become "there is none". The simple Norwegian consent text also needs the founder's approval.

---

## 15. Open questions for the founder

### Must be answered before the first session

1. **Legal basis for the notes.** On what basis are notes kept, and is a spoken yes enough? *Legal question; not answered here.*
2. **Are the notes personal data?** They carry a number, but the founder has met the person, and taking part shows that the person speaks Somali. *Legal question; not answered here.*
3. **How long** are notes, contact details and the sheet-number link kept, and by what date can someone ask for deletion?
4. **Payment.** Will participants be paid or have travel covered? How much, in what form, and does someone who stops early get the same? Does payment have tax or benefit consequences for them? *The last part is a legal question.* If there is payment, add it to the consent text.
5. **Test number on paper.** May the print copy of L01 carry an invalid test number, so that people see the removal step?
6. **Reading the counters.** The documents say that the counters are read in the sessions, but I found no screen or method for it. Options: a hidden read-out in the beta build, a visible row in Settings, or hand-written tallies only.
7. **What Apple receives.** TestFlight may send crash and usage information to Apple and the developer. Check Apple's current terms, and decide whether the consent text must mention it.
8. **Does the DPIA need its own section on test sessions?** Today it covers TestFlight only through feedback screenshots (D20).

### Can be decided along the way

9. Number of people and rounds (section 2).
10. Does the founder moderate alone? People may be more polite to the maker. A second Somali speaker could moderate or take notes, but then one more person hears what is said.
11. Where are the sessions held, and may a relative be present?
12. May the founder help privately with a real letter after a session? The proposal is no, because it blurs the line between explaining and advising.
13. Should there be a list of places people can turn to if they are distressed? The PRD has no links to outside organisations, and this guide names none.
14. Keep the printed dates and use the date card (proposed), or make print copies with new dates? New dates would no longer match the expected outputs.

---

## 16. What could "good enough" mean?

Gate 13 requires that the founder has seen the findings, that task completion and self-reported understanding are acceptable to the founder, and that no P1 is open. The PRD sets no target numbers. The founder chooses:

| Option | Good enough when | For | Against |
|---|---|---|---|
| **A. Judgement** | No open P1, and the founder is satisfied after reading the synthesis | Simple; fits a small group | Easy to be generous with your own product |
| **B. Numbers set in advance** | No open P1, and at least __ of __ people finish Tasks 1, 2 and 4 with help level 0 or 1, and at least __ of __ retell the deadline clearly | Harder to move the goalposts | Small numbers look more exact than they are |
| **C. A clean last round** | The latest round, with new people, gave no new P1, and every earlier P1 was retested without coming back | Shows that the fixes work | May need a third round |

**Proposal: C, with the numbers from B written down after round 1 and before round 2.** That follows the PRD, which sets targets after the first round of sessions.

Whatever the choice, two results should stop the gate: anyone in the last round leaving a task with a wrong understanding of a deadline, and anyone in the last round believing that the app is official or tells them what to do.

Founder's choice: ________   Date: ________
