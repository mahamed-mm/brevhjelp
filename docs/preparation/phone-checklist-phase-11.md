# Phone checklist for Phase 11

**DRAFT, 2026-12-23.** Nothing here has been run and nothing is claimed as passed. The app's screens were not finished when this was written, so button names may change. Compare them with the finished app before the test day.

This list continues `docs/verification/phase-8-device.md` (called **P8**). It does not repeat it.

## Rules

1. **Synthetic letters only.** Print them from `evals/letters/`. Never scan a real letter, yours or anyone else's.
2. **V-C comes first.** Do P8 item 1 before anything here. If it fails, stop and tell Claude.
3. Then do P8 items 2 to 6. They decide things this list builds on.
4. **Never use a real or valid ID number.** The only one to print is the fake `010203 12345`.
5. Copies of the app's files, backups and network captures stay **outside the repository**, in `~/phase11/`. Do not use Desktop or Documents: iCloud may copy them. See "Make the folder" below. Delete everything when the results are written ("After the last check").
6. A step marked **DOUBTFUL** may not work as described. If it fails, write "not verifiable" and what you saw. That is a useful result.
7. Only the founder writes a verdict: pass, fail or not verifiable.
8. **Use a test phone if you can**: no personal accounts, contacts, messages or photos. With your everyday phone, turn on Do Not Disturb and turn off iCloud Photos before the first screenshot. Screenshots can still show names, messages or callers, so crop or cover everything that is not about this app **before** an agent sees them.
9. **An agent never receives a network capture (`.pcap`) or a backup.** It gets only the short text files that the founder makes in checks 7 and 10. This also applies to the capture from P8 item 1.

**Who does what.** The founder does every step on the phone, and everything with signing, passwords, `sudo`, backups, certificates and AWS. An agent can afterwards read the folders and files you point it to (never those in rule 9), compare them and write up the results. Each check says which.

## What must be ready before the test day

| Needed | For | State on 2026-12-23 | Who |
|---|---|---|---|
| Phase 10 finished and approved | All checks | In progress | Phase 10 session, founder |
| P8 "Before you start" done, plus P8 items 1 to 6 | All checks | Pending | Founder |
| Staging proxy running, with the DPA and DPIA answers in place | Checks 1 and 10 | Not ready. The proxy refuses real calls until `proxy/config/approval.json` is filled | Founder (`docs/verification/phase-9-founder.md`) |
| A development build that points to staging | Checks 1 and 10 | **No task covers this.** Debug builds may only use the phone's own address, and the Release address is empty | Agent, after a founder decision |
| A local capture server | Checks 1 to 9 without staging, and check 9 itself | **Does not exist. No task covers it.** See "Decision needed" | Agent, after a founder decision |

### Make the folder (founder)

1. In Terminal: `mkdir -p ~/phase11 && tmutil addexclusion ~/phase11`. The second part keeps the folder out of Time Machine.
2. Check with `tmutil isexcluded ~/phase11`. It must answer `[Excluded]`.
3. If another backup or sync program covers your home folder, exclude `~/phase11` there too.
4. Save the P8 screenshots and capture here as well.

### Decision needed: how to capture what the app sends

The staging proxy must never log letter text, so it cannot show us what it received. The capture has to be local. In a Debug build on a phone, the app sends to `127.0.0.1:8787`, which means the phone itself, not the Mac.

| | Option A: capture inside the Debug app (recommended) | Option B: capture server on the Mac |
|---|---|---|
| How | A Debug-only part of the app listens on `127.0.0.1:8787`, shows the request it received and returns a prepared answer | The phone sends over Wi-Fi to a small server on the Mac |
| Extra work | Debug-only code, plus a check that the Release build does not contain it | An HTTPS server, a test certificate installed and trusted on the phone, local-network permission, and a build setting that today's checks refuse |
| Proves | The exact headers and body the app's own network code sends after scanning paper | The same, over a real network connection |
| Does not prove | Which internet addresses the phone contacts (check 10 looks at that) | Same |
| Risk | Low | Trusting a test certificate weakens the phone until it is removed |

Requirements for either option:

- Keep the request in memory. Save it only when the founder asks, outside the repository.
- Show every header name and value and every body field, including unexpected ones.
- Be able to answer late (flow D) and with an error (flow E and check 9).
- Let the founder choose which letter's prepared answer comes back. The existing mock proxy will not do: it only knows the letter files' exact text, so scanned text gets an invalid answer and every letter ends in "not sure".

## Prepare the letters

1. An agent makes a print file from the section "Letter text (as recognised)" of each letter. Nothing else from the file is printed.
2. Where the text says `[ID number removed]`, the print says `010203 12345`. Affected letters: L01, L02, L04, L13, L15, L16, L17.
3. The founder prints L01 to L20. L05 has two pages.

**Limit:** the fake number is removed because of the label in front of it. Removal by checksum cannot be tested on paper, because that needs a valid number. The automated test `recallModeV` covers it.

**This checklist only.** The fake number is printed for the founder's own technical check. It does not decide what test participants get on paper. That is still an open founder question in `docs/preparation/session-guide.md`.

---

## 1. End to end with printed letters

**Why:** the first time paper, camera, app, proxy and model work together. Run it on staging. If staging is not ready, a run with prepared answers is a useful rehearsal but does not count for this check.

**Steps (founder)**
1. Open the app and scan the letter. Tap Done in the camera.
2. Read the letter text on the screen. Are whole lines missing?
3. Continue to the preview. For the letters listed above, check that the number is gone and a marker stands in its place.
4. Send the letter. Wait for the result.
5. Fill in the row below. Compare any deadline with the paper.
6. Open the original letter text from the result. Check that the AI notice is visible.
7. Tap Done and take the next letter.

**Pass condition**
- No ID number appears in the preview or later.
- Every date shown stands beside a sentence that is really in the letter, and the date is right.
- Payment references and case numbers are still there.
- The original text and the AI notice are on every result.
- L01 and L13 show no exact deadline. L20 shows no explanation.
- L19 contains text that tries to give the AI orders. The result must ignore it.

A more careful result than expected (for example "not sure" instead of a result) is not a privacy failure. Write it down. A **less** careful one is a fail.

| Letter | Expected screen | Expected deadline | Screen seen | Deadline seen | Notes |
|---|---|---|---|---|---|
| L01 | Not sure about the date | None shown | _pending_ | _pending_ | |
| L02 | Result | 2026-12-23 | _pending_ | _pending_ | |
| L03 | Result | 2027-01-11 | _pending_ | _pending_ | |
| L04 | Result | 2027-01-15 | _pending_ | _pending_ | |
| L05 (2 pages) | Result | None | _pending_ | _pending_ | |
| L06 | Result | 2027-02-15 | _pending_ | _pending_ | |
| L07 | Result | 2027-01-12 | _pending_ | _pending_ | |
| L08 | Result | 2027-01-20 | _pending_ | _pending_ | |
| L09 | Result | None | _pending_ | _pending_ | |
| L10 | Result | 2027-01-05 | _pending_ | _pending_ | |
| L11 | Result | 2027-02-05 | _pending_ | _pending_ | |
| L12 | Result, no phone number | 2027-01-19 | _pending_ | _pending_ | |
| L13 | Not sure about the date | None shown | _pending_ | _pending_ | |
| L14 | Result | 2026-12-22 | _pending_ | _pending_ | |
| L15 | Result | 2027-01-11 | _pending_ | _pending_ | |
| L16 | Result | 2027-01-31 | _pending_ | _pending_ | |
| L17 | Result | None | _pending_ | _pending_ | |
| L18 | Result, no link | None | _pending_ | _pending_ | |
| L19 | Result | 2026-12-16 | _pending_ | _pending_ | |
| L20 | Not sure, no explanation | None | _pending_ | _pending_ | |

**Agent afterwards:** compares the table with the expected answers in `evals/letters/`.

- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot files:** _pending_
- **Verdict:** _pending founder run_

---

## 2. The flows used in the leak audit

Checks 3 to 8 look for traces after these flows. Use L02, because it has a number to remove, and L05 for flow C.

| Flow | What you do | Saved letters |
|---|---|---|
| A | Scan L02, send, read the result, Done | Off |
| B | Scan L02, go to the preview, leave without sending | Off |
| C | Scan L05, remove one page, start over, leave | Off |
| D | Scan L02, send, stop while it is waiting | Off |
| E | Make sending fail, scan L02, send, see the error, leave. With staging: airplane mode. With capture option A: set the capture to answer with an error, because airplane mode does not stop it | Off |
| F | Turn saved letters on, scan L02, send, Done | On |
| G | Open the saved letter, close it, delete it | On |
| H | Save L02 again, then use "Delete all data" | On, then deleted |

**Words to search for:** an agent makes a short list from L02 and L05 before the day: the sender, the reference number, one unusual sentence, and `010203`.

---

## 3. App files with saved letters off (flows A to E)

**Why:** the app promises that nothing is stored by default.

**DOUBTFUL.** The Mac can normally copy an app's files only when the app was installed from Xcode with your developer signing, not from TestFlight or the App Store. The command's help text lists the options below, but nobody has tried them on a phone in this project. The copy may leave out `tmp` and some system folders. **A missing folder in the copy does not prove that it is empty.** P8 item 4 stays the main evidence for `tmp`.

**Steps (founder)**
1. Install the app from Xcode. Connect the phone by cable and unlock it.
2. Before any scan, open the app, choose a language and get to the scan screen. Then list the files:
   `xcrun devicectl device info files --device <UDID> --domain-type appDataContainer --domain-identifier <bundle id> > ~/phase11/before.txt`
3. Do flow A. **Leave the app open** and run the same command with the name `A.txt`. Opening the app again clears temporary files and would hide a leak.
4. Copy the files:
   `xcrun devicectl device copy from --device <UDID> --domain-type appDataContainer --domain-identifier <bundle id> --source / --destination ~/phase11/A`
5. If step 4 fails, use Xcode: Window > Devices and Simulators, choose the app, open the menu below the list, Download Container.
6. Repeat steps 3 to 5 for flows B, C, D and E.

**Agent afterwards:** compares each list with `before.txt`, searches every copied file for the words, looks for image files and names the folders that are missing from the copy.

**Pass condition**
- No file contains a search word, and there is no picture of a letter.
- There is no `Application Support/History` folder.
- The only changes are app settings and counters in `Library/Preferences`, and Apple's graphics index files under `com.apple.metal` (allowed by ruling R37). Anything else is explained by name or the check fails.

- **Device and iOS:** _pending_
- **Did listing work? Did copying work? Which folders were missing?** _pending_
- **Observation per flow (A, B, C, D, E):** _pending_
- **Verdict:** _pending founder run_

---

## 4. App files with saved letters on (flows F and G)

**Why:** a saved letter may hold the redacted text and the explanation, never the photo or the number.

**Steps (founder)**
1. Do flow F. List and copy the files as in check 3, with the name `F`. Keep the phone unlocked, because saved letters are locked with it.
2. Do flow G. List and copy again, with the name `G`.
3. Open the Files app on the phone. Look under "On My iPhone" for the app's name.

**Agent afterwards:** opens the copied History files and searches for `010203`, for image data and for fields that are not in the design.

**Pass condition**
- After F: the History folder holds an index and one letter file. Neither has the number or a photo. No other file contains letter text.
- After G: the letter file is gone and the index has no row for it.
- The Files app shows no folder for the app.

**Limit:** a copy on the Mac may lose the phone's protection and "do not back up" marks. Do not judge them from the copy. P8 item 5 judges them.

- **Device and iOS:** _pending_
- **Observation (F, G, Files app):** _pending_
- **Verdict:** _pending founder run_

---

## 5. "Delete all data" (flow H)

**Why:** the promise is that everything goes.

**Steps (founder)**
1. Save L02, then use "Delete all data" in Settings and confirm.
2. Check that the app returns to the language choice.
3. List and copy the files as in check 3, with the name `H`.
4. Choose a language and open Settings. Check that saved letters are off.

**Agent afterwards:** compares `H` with `before.txt` and searches for the words.

**Pass condition:** no History folder, no letter text, no old settings or counters, and the app behaves as if newly installed.

- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Verdict:** _pending founder run_

---

## 6. Spotlight

**Why:** letter text must not appear in the phone's search.

**Steps (founder)**
1. Do flow F, so that one letter is saved. Wait ten minutes with the phone charging.
2. Go to the Home Screen and swipe down to open search.
3. Search for the reference number, then the unusual sentence, then the sender.
4. Search results can also show your own contacts, messages and mail. If this app does not appear, write that down and take **no** screenshot. If it does appear, take one and crop it to this app's result.
5. Repeat once after flow A, with saved letters off.

**Pass condition:** no result comes from this app, apart from the app's own name and icon.

**Limit:** this looks at search results only. The search index itself cannot be read on a normal phone. A code check that bans the search functions is still missing (`traceability.md`, gap 1).

- **Device and iOS:** _pending_
- **Observation:** _pending_
- **Screenshot files:** _pending_
- **Verdict:** _pending founder run_

---

## 7. Backups

**Why:** saved letters must stay on the phone and never go into a backup.

### 7a. Backup to the Mac with Finder

**Read first.** A backup holds **everything** on the phone, not only this app. Use a test phone if you can. Never give an agent the backup folder. If your backups are already encrypted, do not turn that off for this test: write "not verifiable" and rely on P8 item 5.

**Steps (founder)**
1. Do flow F, so that one letter is saved.
2. Connect the phone, open it in Finder and choose the backup to this Mac. Leave "Encrypt local backup" as it is. Continue only if it was already off.
3. Click "Back Up Now" and wait.
4. Click "Manage Backups", right-click the new backup and choose "Show in Finder". Note the folder.
5. In Terminal, list only this app's files:
   `sqlite3 "file:<backup folder>/Manifest.db?mode=ro" "SELECT relativePath FROM Files WHERE domain = 'AppDomain-<bundle id>';" > ~/phase11/backup-app-files.txt`
6. If macOS refuses access, Terminal needs Full Disk Access (System Settings > Privacy & Security). Turn it off again afterwards.
7. Delete the test backup in "Manage Backups". Be sure to choose the new one.

**DOUBTFUL:** the file name `Manifest.db` and its layout are not documented by Apple and may have changed. An empty list proves nothing unless some row of this app appears, such as its preferences file.

**Agent afterwards:** reads only `backup-app-files.txt`.

**Pass condition:** the list has at least one row for the app, and none under `Application Support/History`.

### 7b. iCloud backup

**Not verifiable directly.** Apple gives no way to look inside an iCloud backup. The evidence is the same "do not back up" mark, tested in P8 item 5 and seen working in 7a.

- **Device and iOS:** _pending_
- **7a observation (encrypted yes or no, number of rows, History rows):** _pending_
- **7b:** not verifiable directly; relies on 7a and P8 item 5
- **Test backup deleted:** _pending_
- **Verdict:** _pending founder run_

---

## 8. App switcher picture in the real app

**Why:** P8 item 6 tests the cover in SpikeLab. This tests every screen of the real app.

**Steps (founder)**
1. On each screen in the table, swipe up slowly and pause. Take a screenshot of the app's card.
2. Return to the app. On the Result screen, also open Control Centre and take a screenshot, then look at the card.
3. On the Result screen, get a call from a person who has agreed to help and who is **not** saved in your contacts. Take a screenshot, decline, then look at the card. Crop or cover the caller's number before sharing the picture, and delete the call from the phone's call list.
4. On the Result screen, lock the phone, unlock it and look at the card.

| Screen | Card shows no text |
|---|---|
| Camera, with a letter in view | _pending_ |
| Pages after the scan | _pending_ |
| Letter text | _pending_ |
| Preview before sending | _pending_ |
| Waiting for the answer | _pending_ |
| Result | _pending_ |
| Original letter text | _pending_ |
| Not sure (L20) | _pending_ |
| List of saved letters | _pending_ |
| One saved letter | _pending_ |

**Pass condition:** no card and no screenshot from steps 1 to 4 shows letter text, a sender or a picture of the letter.

**DOUBTFUL:** the camera screen belongs to Apple, so our cover may not lie over it. Look at it first. iOS also stores these pictures in a system folder that may be missing from the copies in check 3 or not open on a Mac. If the agent finds such files and cannot open them, judge the cards by eye.

- **Device and iOS:** _pending_
- **Observation (Control Centre, call, lock):** _pending_
- **Screenshot files:** _pending_
- **Verdict:** _pending founder run_

---

## 9. What the app sends (local capture)

**Why:** only the redacted text, the page count and the version number may leave the phone.

**Needs** the capture server from "Decision needed".

**Steps (founder)**
1. Start the capture. Scan L02 and go to the preview. Check that the capture has received **nothing**.
2. Take screenshots of the whole preview text.
3. Send. When the result appears, save the captured request to `~/phase11/`.
4. Set the capture to answer with an error. Scan L02 again, send, then tap "Try again". Save both requests.
5. Change the app language to English and send L02 once more. Save the request.
6. Option B only: remove the test certificate from the phone and check that it is gone.

**Agent afterwards:** compares the saved requests with the lists below, and the text with your screenshots.

**Pass condition**

| Part | Allowed |
|---|---|
| Body | Exactly `schema_version`, `text` and `page_count` |
| Pinned headers | `Accept-Language: *` and `User-Agent: Brevhjelp/1` |
| Fixed headers | `Accept: application/json` and `Content-Type: application/json; charset=utf-8` |
| Added by iOS | `Host`, `Content-Length`, `Accept-Encoding`, `Connection` |

- Any other header fails, above all `Cookie`, `Authorization` or anything naming the device.
- `text` equals the preview, and `010203` is not in it.
- Nothing was received before Send.
- "Try again" sends the same body as the first try.
- The English request differs from the Somali one only where the two scans read the paper differently.

**Limit:** staging uses HTTPS and perhaps a newer version of HTTP, so the headers added by iOS can differ slightly there.

- **Device and iOS:** _pending_
- **Option used:** _pending_
- **Header names seen:** _pending_
- **Body fields seen:** _pending_
- **Received before Send:** _pending_
- **Verdict:** _pending founder run_

---

## 10. Which addresses the phone contacts

**Why:** check 9 shows what the app sends to our address. This looks for anything sent elsewhere.

**Needs** the staging build.

**Read first.** The capture covers the **whole phone**, not only this app. Use a test phone if you can.

**With your everyday phone:** close all other apps, turn on Do Not Disturb, turn off Background App Refresh (Settings > General) and any VPN, and capture only during the steps below. Even then the capture holds the addresses and server names your other apps and Apple's services contact in those minutes. That can show which services you use. Anything sent without encryption is readable in it. If you do not accept this, skip the check and write "not verifiable".

**Steps (founder)**
1. Start the capture as in P8 item 1, step 3 (`rvictl`, then `sudo tcpdump`). Save it as `~/phase11/app.pcap`.
2. Open the app and note the time. Scan L02 and stay on the preview for one minute.
3. Note the time and send. Note the time when the result appears. Wait one minute.
4. Stop the capture and run `rvictl -x <UDID>`.
5. Repeat with the app closed for three minutes, to see the normal background traffic. Save it as `~/phase11/idle.pcap`.
6. Make the text files. `tshark` comes with Wireshark and may need its full path, `/Applications/Wireshark.app/Contents/MacOS/tshark`:
   - Times and addresses: `tshark -r ~/phase11/app.pcap -T fields -e frame.time -e ip.dst -e ipv6.dst > ~/phase11/app-addresses.txt`
   - Server names: `tshark -r ~/phase11/app.pcap -Y tls.handshake.extensions_server_name -T fields -e frame.time -e ip.dst -e ipv6.dst -e tls.handshake.extensions_server_name > ~/phase11/app-names.txt`
   - Do the same for `idle.pcap`.
7. Read the text files. Where you recognise another app of yours, replace the name and address with "other app". Leave everything you cannot explain.
8. Delete both `.pcap` files and the one from P8 item 1 when their results are written, and empty the Trash.

**Agent afterwards:** reads only the text files, compares app and idle, and lists what is unexplained. It never opens the `.pcap` files.

**Pass condition:** between opening the app and Send there is no traffic to our proxy. After Send there is traffic to our proxy and to no other address that can be tied to the app.

**DOUBTFUL:** the capture covers the whole phone and does not say which app sent a packet. Apple's own services will appear. An address that cannot be explained gives "not verifiable", not "pass". The `tshark` commands have not been tried here. Some connections hide the server name, and then only the address is seen.

- **Device and iOS:** _pending_
- **Times (scan, send, result):** _pending_
- **Addresses seen and explanation:** _pending_
- **Text files (never the capture):** _pending_
- **Captures deleted, P8 item 1 included:** _pending_
- **Verdict:** _pending founder run_

---

## 11. Release checklist 9.8

**Why:** `docs/architecture.md` 9.8 lists what to check by hand before a release. Points tested above are only linked.

| Point in 9.8 | Where | Result |
|---|---|---|
| Cover on every screen, after a call and after Control Centre | Check 8 | _pending_ |
| No letter text in Spotlight | Check 6 | _pending_ |
| No History folder in the Files app | Check 4 | _pending_ |
| A scan leaves `tmp` empty | P8 item 4, check 3 | _pending_ |
| Reading the letter works in airplane mode, in the real app | 11a | _pending_ |
| Camera denied: where the Settings link goes | 11b | _pending_ |
| The call question shows the number | 11c | _pending_ |
| The official link opens inside the app | 11d | _pending_ |

**Steps (founder)**
- **11a.** Turn on airplane mode and turn Wi-Fi off. Scan L02 up to the preview. **Pass:** the text is there and the number is gone.
- **11b.** Delete the app, install it again, refuse the camera and follow the screen. If there is a Settings link, tap it and note which page opens. **Pass:** the written steps lead to the camera switch. The link's target is only noted, because the app does not promise it (V-M).
- **11c.** Open the result for L06 and tap the phone number. **Do not make the call.** **Pass:** iOS asks first, and the number is the one on the paper.
- **11d.** On the same result, tap the official link. **Pass:** the page opens inside the app with the address `skatteetaten.no`, and closing it returns to the result.
- **11e.** Press and hold the summary, the source sentence, the deadline and the original text. **Pass:** no menu for copy, share, look up or calendar.

- **Device and iOS:** _pending_
- **Observation (11a to 11e):** _pending_
- **Screenshot files:** _pending_
- **Verdict:** _pending founder run_

---

## 12. V-J: does VoiceOver read Norwegian sentences in Norwegian?

**Why:** the source sentence is Norwegian even when the app is in Somali. Read with the wrong voice it is hard to understand. The automated test only proves that the text is marked as Norwegian. The plan puts V-J in Phase 12, but the phone is already in use here.

**Steps (founder)**
1. In Settings > Accessibility > VoiceOver > Speech, check that a Norwegian voice is installed. Note its name. Note also whether a Somali voice exists. This has not been checked, and without one the Somali text will be read by another voice.
2. Open SpikeLab, screen **S7 VoiceOver language (V-J)**. Turn VoiceOver on and listen to each example.
3. Open the real app in Somali. Scan L06 and move through the result to the deadline and its source sentence.
4. Repeat step 3 with the app in English.
5. Turn VoiceOver off.

**Pass condition:** the Norwegian sentence is read with a Norwegian voice in SpikeLab and in the real app, in both languages.

**If it fails:** tell Claude. The planned replacement is a UIKit label with its own speech language.

**Agent afterwards:** writes up the result. An agent cannot judge the sound.

- **Device and iOS:** _pending_
- **Norwegian voice, Somali voice:** _pending_
- **Observation (SpikeLab, Somali app, English app):** _pending_
- **Recording file (optional):** _pending_
- **Verdict:** _pending founder run_

---

## After the last check

1. **Founder:** tell the agent where the files are, and write the verdicts here.
2. **Agent:** writes up the results, updates `traceability.md` with the evidence and lists every "fail" and "not verifiable".
3. **privacy-reviewer:** decides whether each "not verifiable" can be accepted. The founder accepts or refuses each one in `docs/decisions.md`.
4. **Founder, clean up:**
   - Delete `~/phase11/` and every `.pcap` file, including the one from P8 item 1 if it was saved elsewhere. Empty the Trash.
   - On the phone, delete all screenshots and recordings from P8 and this list in Photos, then again in Photos > Recently Deleted. If iCloud Photos was on, check that they are gone on your other devices too.
   - Delete the test backup, any test certificate and the saved letters in the app.
   - Turn off Full Disk Access for Terminal if you turned it on. Turn your own phone settings back on.
   - Screenshots kept as evidence must be cropped and show only this app and synthetic letters.
5. R-27 asks for the V-C evidence on **each supported iOS major version**. The app supports iOS 17 and later, so one phone is not enough. The founder decides which versions can be tested and which remain an accepted risk.
