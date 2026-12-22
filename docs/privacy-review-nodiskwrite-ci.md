# Privacy review: no-disk-write test, watched roots on the simulator

Artifact: `DocumentCore/Tests/PipelineTests/NoDiskWriteTests.swift` (diff at
`/private/tmp/claude-501/s/279274118262/scratchpad/nodiskwrite-review.diff`).
Checked against architecture 9.4 (line 877), leak rows L1 to L32 (line 594
onward) and the decisions row for R37, R40 and R42 (decisions.md line 142).
Method: reading only. I did not run the suite and could not run a probe.
Line numbers below are diff lines unless stated.

**PASS WITH NOTES.** No guardrail is broken, and the on-device run is not
weakened. Three Important notes are coverage gaps on the simulator only. They
should be fixed or written down as accepted residuals before Gate 11.

## Findings

| # | Severity | Issue | Required change |
|---|---|---|---|
| F1 | Important | The non-watched search looks for the fresh ID number only (diff 86, `[number]`). The number exists only in pre-redaction text. The request body that leaves the device holds the token, not the number. Page images are compressed bitmaps, so a leaked page image has no searchable bytes. So outside the watched roots, and outside nsurlsessiond, a persisted redacted request body, a cached response or a temporary page image goes unseen. The old whole-home diff caught these. Rows weaker on the simulator: L20, L21, L22 (system temporaries and caches), L5 and L6 (a body or response written outside the watched roots), L7 (cookie or HTTP storage written outside the two named roots). | Search the canary and token as well in every non-watched changed file except `var/db/diagnostics` and `var/db/uuidtext`. That answers question 2 below. Say in 9.4 that image temporaries outside the watched roots are covered on the phone run only (L21). |
| F2 | Important | The watched roots are narrower than an app container in two places. (a) Caches: only `Library/Caches/<bundleID>` is watched (diff 207). A container's Caches folder holds every subfolder, and Vision, VisionKit or CoreML could cache under `Library/Caches/com.apple.*`. Those are now search-only and cover text only. (b) Preferences: only `<bundleID>.plist` is watched (diff 208). `UserDefaults(suiteName:)` writes `Library/Preferences/<suite>.plist`, and `ContainerPurge` uses a named `defaultsDomain` (ContainerPurge.swift:18-20). | Add `Library/Preferences/<defaultsDomain>.plist` to `watchedRoots`. For Caches, either watch the whole `Library/Caches` and accept that the retry rule absorbs daemon noise, or keep the narrow list and record the gap against L21. |
| F3 | Important | Evidence gap: the probe that wrote to `tmp/` shows the watch works. It does not show that this process's `NSTemporaryDirectory()` is `<home>/tmp`. A simulator test tool's `TMPDIR` may point elsewhere. If it does, the root named "NSTemporaryDirectory()" (diff 204) watches the wrong folder. The snapshot never saw it before this change either, so it is not a regression. | Add an assertion that `NSTemporaryDirectory()` standardises to `NSHomeDirectory()/tmp` on the simulator. Or snapshot the real temp directory too. |
| F4 | Minor | `runnerID` falls back silently to `"unknown-runner"` (diff 210). The Caches, Preferences, HTTPStorages and WebKit roots then match nothing, and the diff shrinks without any signal. | `#require` a non-nil bundle identifier on the simulator. Also confirm URLCache's disk folder is named after the bundle ID and not the process name. |
| F5 | Minor | On the phone, nsurlsessiond's folder is not in the app container. A background-session leak (L6) is undetectable there. This was already true before the change, because the old exemption hid the same folder. | State it in 9.4. The L6 control is "never used", and the simulator content search is the only evidence. |
| F6 | Minor | `homeIsContainer` is true for anything that is not the simulator (diff 201-205). A package test run on a macOS host would snapshot the real home folder. | Skip the test on macOS, or require the iOS destination. |
| F7 | Minor | Documents are out of step. Architecture 9.4 and decisions.md line 142 still describe the three old exemptions and a whole-container diff. The founder decision of 2026-12-21 is not recorded as a row, and the R37 Metal exemption text says "in the runner's Caches". | The lead adds a decisions row for the watched-set design and updates 9.4. I do not edit those files. |

## Answers

### 1. Is the watched-root list complete?

Nearly. The roots cover what DocumentCore calls directly.

- `ExplainClient` uses an ephemeral session with `urlCache = nil` and
  `urlCredentialStorage = nil` (ExplainClient.swift:44, 47). The roots
  `Library/Caches/<id>` (L5), `Library/Cookies` and `Library/HTTPStorages/<id>`
  (L7) cover its on-disk footprint.
- `SecureStore` writes under `Application Support/History/` (architecture
  line 499), which is covered by the `Library/Application Support` root. The
  scratch cleanup targets all Caches folders and `tmp` (ContainerPurge.swift:12-13).
- `UserDefaults.standard` is covered. A named suite is not (F2b).
- The roots `tmp`, `Documents`, `Saved Application State` and `WebKit/<id>` are
  fine. State restoration (L15) and WebKit (S7) are never used, so they only add margin.

Missing:

- `Library/Preferences/<defaultsDomain>.plist` (F2b).
- Library/Caches subfolders other than `<bundleID>` (F2a). Vision and VisionKit
  are the frameworks this matters for (L21, L22).
- Minor: `Library/Logs`, `Library/SplashBoard` and `SystemData`. They are not
  written by package code. On a phone they fall under whole-home anyway.

### 2. Is search-instead-of-diff acceptable?

Acceptable for the ID number. The number is fresh each run, so it cannot
match a string literal in the binary that logd copies into `var/db/uuidtext`.
It cannot match old log entries either (R40). That is R40's reason for not
searching the canary everywhere. It applies only to logd's two stores. The
canary is static, so it would false-positive there and nowhere else. Narrowing
the canary and token search to nsurlsessiond alone is wider than R40
needs (F1). The dropped exemptions `var/db/diagnostics` and `var/db/uuidtext`
were already search-only, and logd stores are compressed, so file search was
never real evidence there. `NoContentInLogsTests` through `OSLogStore` remains
the control for L1.

Weaker than before, on the simulator only: L5, L6 and L7 (a redacted body or
response outside the roots), and L20 to L22 (image or cache temporaries).
Unchanged: L1 to L4, L8 to L19, L23 to L32 (no on-disk component, or already
tested elsewhere). The phone run is the compensating control that
architecture 9.4 already requires (L21).

### 3. Regression on the device run?

None found. On a phone `homeIsContainer` is true, so `isWatched` returns true
for every path and the whole container is diffed. Compared with before, the
exemption of `Library/com.apple.nsurlsessiond` and the two logd folders is
gone on the phone. Neither lives in an app container, so nothing is lost. The
Metal exemption is unchanged. The three-attempt retry rule is unchanged, and
`settled()` now waits on watched paths only, which on a phone is everything.
The content search on the phone covers only the Metal files. That is correct,
because every other path is diffed.

## Open questions for the founder or a lawyer

None legal. One product question: is the simulator-only gap in F1 acceptable
until the phone checklist (`docs/verification/phase-8-device.md`, item 1)?
My view is that it is, provided F1 is done and the phone run happens before
any real letter is scanned.
