# Brevhjelp incident runbook

**Status: DRAFT. Not rehearsed. No command here has been run.** Written 2026-12-23 from `proxy/` and the app code on branch `phase-10`, before any deploy. For one person: the founder.

Every command below is marked `not tested`. Check each on staging before you rely on it. Claude does not run them.

## What do I do first

If letter text may have leaked, or you are not sure the service is safe: **switch it off (section 9), then investigate.** Switching off is reversible and costs only downtime.

| Symptom | First action | Section |
|---|---|---|
| Users see "We couldn't reach the service" | Look at `status` and `provider_status` in the log | 2 |
| AWS key, password or GitHub account may be exposed | Deactivate the key / change the password, then switch off | 3 |
| Letter text in a log, a support message, or anywhere it should not be | Write down the time you learned it. Switch off. The 72-hour clock may be running | 4 |
| AWS or Anthropic announces a model is retiring | Note the end-of-life date; start migration on staging | 5 |
| A user says an explanation was wrong or harmful | Ask them to contact the sender now, if a deadline is involved. Do not ask for the letter | 6 |
| Bill or request count jumps | Lower concurrency to 1, or 0 | 7 |
| Broke after a deploy | Roll back to the last good commit | 8 |
| Anything else serious | Switch off | 9 |

**Your contacts (fill in now, not during an incident):** lawyer: ______ · AWS account sign-in and MFA device: ______ (where kept, never the secret) · AWS Support plan: ______ · Apple Developer account: ______

## 1. Before you start

### 1.1 Shell variables used by all commands

```bash
# not tested
export REGION=eu-north-1                  # or eu-central-1, whichever you deployed to
export STACK=brevhjelp-proxy-staging      # no production stack name is defined yet
export FN="$STACK-explain"
export LG="/aws/lambda/$STACK-explain"
```

### 1.2 Read the log

The proxy writes one line per request that reaches it, with exactly these fields: `ts, status, latency_ms, req_kb, resp_kb, provider_status, provider_ms, rate_limit, quote_failures, rid`. No text, no IP, no user. Logs are kept **7 days**, so save counts early.

```bash
# not tested: requests per 5 minutes by result, last 3 hours
QID=$(aws logs start-query --region "$REGION" --log-group-name "$LG" \
  --start-time $(($(date +%s)-10800)) --end-time $(date +%s) \
  --query-string 'stats count(*) by status, provider_status, bin(5m)' \
  --query queryId --output text)
sleep 10
aws logs get-query-results --region "$REGION" --query-id "$QID"
```

| `status` | Meaning |
|---|---|
| 200 | Answered. It can still be a low-confidence fallback |
| 400, 404, 405, 413 | Bad request |
| 429 with `rate_limit` = `deny` | Our per-IP limit (6 a minute, 40 an hour) |
| 500 | Error inside the proxy |
| 502 | The model call failed. `provider_status` says how (429 throttled, 503 unavailable, 403 access denied, 400 request refused) |
| 503 | The proxy could not build the model client: approval file incomplete or configuration wrong |
| 504 | Model call timed out |

Requests refused by Lambda itself (concurrency full or set to 0) leave **no line**.

`/health` returning 200 only proves the function starts. It does **not** prove that explaining works.

### 1.3 Evidence notes: the rule for every incident

Keep a dated note in a private place outside the git repository. **Never put letter text in it: no quotes, no screenshots of letters, no summaries of a letter, no ID numbers, names or case numbers.** Do not paste log content into a chat or AI tool.

Template: time you noticed (with time zone) · how you noticed · what you did and when · counts (requests by status) · commit and model ID live · when it ended · how you confirmed it · who you told · what you will change.

## 2. Provider outage or throttling

**Notice.** No alarm exists. You learn it from a user, your own test, or the log. Signs: 502 or 504; `provider_status` 429 (throttled) or 5xx.

**First 15 minutes.**
1. Run the query in 1.2.
2. Check the AWS Health Dashboard (health.aws.amazon.com/health/status) for Bedrock and Lambda in your Region and the other EU Regions the inference profile routes to.
3. Sort it: 429 = quota or throttling; 503/504 = provider trouble; 403 or 400 on every request = our access or configuration, not an outage (check model access, then section 8).

**Fix.**
- Outage: wait. The proxy already retries a 429 or 5xx once. There is **no second provider and no fallback model**. Do not move to a non-EU Region or a non-`eu.` model ID; the code and template refuse both, and that is deliberate.
- Throttling: check Service Quotas for Bedrock and request an increase.
- Long outage: you may switch off (section 9). The user sees the same message either way.

**Over when.** 30 minutes of normal 200s, plus one explain request with made-up text returns 200 (command in 8).

**Write down.** Start and end, counts of 502/504, `provider_status` values, AWS notice link.

**Tell.** Ask your lawyer, ahead of any incident: does downtime oblige you to tell anyone? There is no in-app notice or status page.

## 3. Leaked key or AWS credential

With Bedrock the proxy holds **no API key**: it uses the Lambda's IAM role. What can leak: your AWS root or IAM user sign-in, a CLI access key on your Mac, your GitHub account (it can assume the canary role, which can read both log groups and CloudTrail), your Apple account. The Function URL is not a secret; it ships inside the app.

**Notice.** AWS email about exposed keys, a GitHub secret-scanning alert, an unknown charge, an unknown sign-in. No alarm exists.

**First 15 minutes.**
1. From a device you trust, sign in to AWS. Change the password; confirm MFA.
2. Deactivate the key (do not delete it yet, you need its history):

```bash
# not tested
aws iam list-access-keys --user-name <USER>
aws iam update-access-key --user-name <USER> --access-key-id <KEY_ID> --status Inactive
```

3. If the root account is involved: change its password, remove root access keys, check MFA devices, contact AWS Support.
4. If GitHub is involved: change the password, revoke tokens and sessions, and delete the repository variable `CANARY_ROLE_ARN` (this only stops the workflow from running). Also delete or restrict the IAM role's trust policy in the AWS console, since an attacker can edit workflows.
5. Switch off (section 9).

**Fix.** Look for what the credential did:

```bash
# not tested: run in every Region you can, not only yours
aws cloudtrail lookup-events --region "$REGION" \
  --lookup-attributes AttributeKey=AccessKeyId,AttributeValue=<KEY_ID>
aws lambda list-functions --region "$REGION" --query 'Functions[].[FunctionName,LastModified]'
aws bedrock get-model-invocation-logging-configuration --region "$REGION"
```

Check for: new IAM users, roles or keys; changed Lambda code or settings; Bedrock invocation logging switched on (it would store letter text); new resources running up cost. If code or settings may have changed, redeploy from a commit you trust (section 8). **If an attacker could have changed the code, turned on logging or read logs, treat it as a possible breach: go to section 4.**

If invocation logging is on, record where it writes (bucket or log group), then:

```bash
# not tested
aws bedrock delete-model-invocation-logging-configuration --region "$REGION"
```

This stops new records. It does not delete what was already written.

**Over when.** Old credential inactive, no unknown resources or users, logging off, redeployed, no new unknown events for 24 hours.

**Write down.** Which credential, how exposed, exposure window, what CloudTrail showed (event names and times).

**Tell.** AWS Support. A lawyer if section 4 applies.

## 4. Letter text found in a log or elsewhere (possible personal data breach)

Letters can hold health, immigration and money information. Treat any letter text outside the request path as a possible personal data breach.

**Notice.** A canary run fails with hits; you see text in a log line; a user or third party tells you. No continuous check or alarm exists.

**If a real letter was sent by mistake** (for example in a test session; see `docs/preparation/session-guide.md` section 10): do steps 1 and 3 below the same day. The text went to the proxy and the model, which is the normal request path, so it should be in no log. Check that: run the count in step 4 and the invocation logging command in section 3, and read the retention mode (section 5). If it was stopped before "Send for explanation", nothing left the phone. Pause sessions. Switch off only if a check fails. Note only the time and "real letter sent", nothing about the sender or content. Whether it must be notified is for you and the lawyer.

**First 15 minutes.**
1. **Write down the date and time you became aware.** GDPR article 33: the controller notifies the supervisory authority (Datatilsynet) without undue delay and, where feasible, within **72 hours** of becoming aware, unless the breach is unlikely to result in a risk to people. A late notification must give reasons.
2. Switch off (section 9).
3. Contact your lawyer the same day. **You and the lawyer decide** whether it is a breach, whether to notify, and whether to inform the people affected (article 34). This runbook does not decide that.
4. Find the extent **without copying the text**:

```bash
# not tested: counts of lines that are not the normal log line, last 7 days
QID=$(aws logs start-query --region "$REGION" --log-group-name "$LG" \
  --start-time $(($(date +%s)-604800)) --end-time $(date +%s) \
  --query-string 'filter @message not like /"rid"/ or strlen(@message) > 400 | stats count(*) by bin(1h)' \
  --query queryId --output text)
sleep 15
aws logs get-query-results --region "$REGION" --query-id "$QID"
```

A count above zero is not proof: Lambda's own warnings also match. Repeat for `/aws/lambda/$STACK-canary-fault`.

5. Check the other places letter text could sit, and list where you find copies (the place, not the text):
   - Bedrock invocation logging: its S3 bucket or log group (command in 3)
   - CloudTrail
   - your inbox and messages, including sent, trash and attachments
   - screenshots and photos, including synced cloud copies and "recently deleted"
   - files on your Mac, including downloads, notes, terminal output, backups and the trash
   - device logs or screenshots from testers

**Fix.**
- Find the cause (a new print or log call, a changed template setting, a logging option switched on). Fix, test, run the canary on staging (4.1) before switching on.
- Deleting the data: **ask the lawyer first**, then delete **every copy** in the places in step 5, trash included. The 7-day retention covers only the two proxy log groups; nothing else expires because of it. A delete cannot be undone, you may need the facts as evidence, and you must not keep personal data longer than needed. Ask the same day: the log copies are expiring meanwhile.

**4.1 Canary.** GitHub → Actions → "canary" → "Run workflow" (needs the setup in `docs/verification/phase-9-founder.md` item 7; at most 4 runs an hour). It tests **staging only**.

**Over when.** Source stopped, canary green, every copy deleted or expired as decided, decision recorded.

**Write down.** Article 33(5) requires a record of **every** breach, notified or not: facts, effects, action taken. Add: time aware, window of exposure, approximate number of requests (from counts), types of data, who could access it, your decision and reasons. No letter text.

**Tell.** Lawyer; Datatilsynet if you decide to (use the breach notification route on datatilsynet.no; you can send what you know first and complete it later); affected people if you decide to; AWS Support if AWS is involved. Note: the service stores no identifiers, so you probably **cannot identify who was affected**. Raise this with the lawyer.

## 5. Model deprecation

The model is pinned by three deploy parameters in your git-ignored `samconfig.toml`: `ModelId`, `InferenceProfileArn`, `FoundationModelArns`. The plan starts on Claude Sonnet 5.5.

**Notice.** AWS email, or the Legacy state on the Bedrock model card. Bedrock's dates are the ones that count; most models get a 6-month Legacy period, some 45 days. After end of life every request fails (502). Nothing in the project checks this. **Put a monthly reminder in your calendar.**

**First 15 minutes.** Note the end-of-life date. Choose the replacement by this rule: **only a Claude model that has an `eu.` profile and works with data retention mode `none`**, EU Regions only. On 2026-12-23 that rules out Fable models and Opus 5.6 (30-day retention required) and Sonnet 5.6 (no `eu.` profile on `bedrock-runtime`). The code blocks only names containing `fable` or lacking `eu.`, so this check is yours. Never loosen the mode to make a model work.

**Retention mode check.** Before the first call with any model, and again before switching the service back on, read the mode back in **every Region and endpoint you use** (ours is `bedrock-runtime`). It must say `none`. Full steps: step 3a in `docs/preparation/v1-v11-draft.md` (proposed, not yet in the founder checklist).

```bash
# not tested: repeat for each Region used
aws bedrock get-account-data-retention --region "$REGION"
```

**Fix.**
1. Read the new model's migration guide for request changes. Known today: Anthropic's model page for Sonnet 5.5 confirms that **setting `temperature` returns a 400 error**, and `proxy/brevhjelp_proxy/providers/bedrock.py` sends `temperature: 0`. Behaviour through Bedrock Converse is being checked separately. Thinking is also on by default and the proxy caps output at 2500 tokens, so check for cut-off replies. On Anthropic's own API, Sonnet 5.5 is "Active (legacy)", with retirement not before 2027-09-28; AWS sets its own date for Bedrock.
2. Run the retention mode check above. Enable model access; record the terms (a new model may need a new check by the privacy review).
3. Deploy to staging with the new three values.
4. Run the full evals (rule P17). A separate `--out` folder keeps runs apart:

```bash
# not tested: from the repository root, with BREVHJELP_REGION and BREVHJELP_MODEL_ID set
PYTHONPATH=proxy python3 evals/tools/run_evals.py --provider bedrock --out evals/runs/<date>-<model>
```

5. All hard requirements met, Somali scored by you, canary green. Then deploy to production.

**Over when.** New model live, evals and canary recorded, old model access no longer used.

**Write down.** Old and new model ID, dates, eval run folder, your Somali scores, a row in `docs/decisions.md`.

**Tell.** Users: nothing needed. Update the processor list and DPIA if anything about processing changed.

## 6. Wrong or harmful explanation reported by a user

**Notice.** Only if the person finds a way to reach you. The app has **no report button**, and there is no support address yet.

**First 15 minutes.**
1. If a deadline, payment or immigration matter is involved: tell them to check the original letter and contact the sender now. Do not advise them what to do about the matter itself.
2. **Do not ask for the letter or a photo.** Ask: which sender type, about when (date and time), which language, what was wrong (deadline, sender, meaning, next step, advice given), and whether the letter text shown in the app looked right.
3. If they send the letter anyway: **do not open, forward or copy it.** Ask the lawyer the same day (section 4). Then delete it, trash included, and note that you did.

**Fix.** You cannot look the request up: nothing is stored, and the app never receives the log's `rid`. Recreate the problem with a **made-up** letter of the same shape and add it to the eval set. Changing prompt, schema, allowlist or verification needs the full evals and canary before release. If it is serious and repeatable (wrong deadline, advice, wrong link), **switch off** until fixed.

**Over when.** The made-up case passes, the full set passes, the change is deployed.

**Write down.** The description in your own words, without details from their letter; what you reproduced; the fix.

**Tell.** The person who reported: what you changed. Lawyer if they suffered a loss (for example a missed deadline).

## 7. Cost spike or abuse

**Notice.** **No budget and no alarm exist.** You see it on the bill or in the metrics.

**First 15 minutes.**

```bash
# not tested: invocations per hour, last 24 hours (macOS date syntax)
aws cloudwatch get-metric-statistics --region "$REGION" --namespace AWS/Lambda \
  --metric-name Invocations --dimensions Name=FunctionName,Value="$FN" \
  --start-time $(date -u -v-24H +%Y-%m-%dT%H:%M:%SZ) --end-time $(date -u +%Y-%m-%dT%H:%M:%SZ) \
  --period 3600 --statistics Sum
```

Then run the query in 1.2 and open Billing / Cost Explorer (delayed by hours). Charges for something other than Lambda or Bedrock suggest a stolen credential: section 3.

**Know the limits.** The rate limit is per IP and held in each running copy's memory, so with up to 10 copies one IP can get more than 6 a minute; many IPs are not limited together. The only overall cap is concurrency 10. One request can cause several model calls. There is no IP block (IPs are not logged, and there is no firewall), no app key and no sign-in: anyone with the URL can call it.

**Fix.**

```bash
# not tested: slow it down (1) or stop it (0)
aws lambda put-function-concurrency --region "$REGION" --function-name "$FN" \
  --reserved-concurrent-executions 1
```

Lasting fixes need a code or design change (limits are fixed in `ratelimit.py`). A later deploy sets concurrency back to 10.

**Over when.** Request rate normal for a day after restoring 10, and the next day's charges are normal.

**Write down.** Peak rate, duration, cost, what you changed. **Tell.** AWS Support if you want a billing review. No IPs or personal data.

## 8. Bad proxy deploy (rollback)

**Notice.** Errors start right after a deploy. A deploy that fails partway is normally rolled back by CloudFormation itself; this section is for a deploy that succeeded but behaves badly.

**There are no Lambda versions or aliases, so there is no instant rollback.** Rollback means building and deploying the previous good commit again. Never tried. If letter safety is in doubt, switch off first.

**First 15 minutes.** Note the live commit and the last good one.

```bash
# not tested: from the repository root. Keeps your working copy untouched
git log --oneline -15 -- proxy
git worktree add "$HOME/brevhjelp-rollback" <GOOD_COMMIT>
cp proxy/samconfig.toml "$HOME/brevhjelp-rollback/proxy/samconfig.toml"
cd "$HOME/brevhjelp-rollback/proxy"
sam build
sam validate --lint
sam deploy --config-file samconfig.toml      # read the change set before confirming
```

A deploy switches the service back on, so run the retention mode check (section 5) first. Before deploying also check: `samconfig.toml` values fit that commit, and `config/approval.json` in that commit is filled (otherwise every explain request answers 503). `samconfig.example.toml` defines only staging; **there is no production config yet**.

**Confirm.**

```bash
# not tested: made-up text only. The POST costs one model call
aws cloudformation describe-stacks --region "$REGION" --stack-name "$STACK" --query 'Stacks[0].Outputs'
curl -i <ExplainUrl>/health
curl -i -X POST <ExplainUrl>/v1/explain -H 'Content-Type: application/json' \
  --data '{"schema_version":"1.0","text":"Brev fra NAV. Dette er en oppdiktet testtekst.","page_count":1}'
```

Expected: 200 and 200. Then run the canary (staging).

**Over when.** Both 200, canary green, error counts normal for 30 minutes.

**Write down.** Bad and good commit, times, symptom, cause. **Tell.** Nobody, unless letter data was affected (section 4).

## 9. Switch the service off completely

### 9.1 The switch (preferred)

```bash
# not tested: off
aws lambda put-function-concurrency --region "$REGION" --function-name "$FN" \
  --reserved-concurrent-executions 0
aws lambda get-function-concurrency --region "$REGION" --function-name "$FN"
# not tested: back on
aws lambda put-function-concurrency --region "$REGION" --function-name "$FN" \
  --reserved-concurrent-executions 10
```

**Before switching back on**, read the retention mode (section 5): it must say `none`.

Console: Lambda → the function → Configuration → Concurrency → Reserve 0. Practise this from the console on your phone or a second computer.

While off, AWS refuses calls before our code runs (expected: HTTP 429; **not verified**), so there are no log lines. **Any `sam deploy` turns it back on.** On staging, `$STACK-canary-fault` is a separate public function (no model cost); set it to 0 too if you want everything closed.

**Do not delete the stack or the Function URL.** A new URL is different, and installed apps would point at nothing until an App Store update.

### 9.2 Second switch, if the first is not enough (stops model calls only)

```bash
# not tested: deny the function's role from calling Bedrock
ROLE=$(aws cloudformation describe-stack-resource --region "$REGION" --stack-name "$STACK" \
  --logical-resource-id ExplainRole --query 'StackResourceDetail.PhysicalResourceId' --output text)
aws iam put-role-policy --role-name "$ROLE" --policy-name incident-deny-bedrock \
  --policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Deny","Action":"bedrock:InvokeModel","Resource":"*"}]}'
# not tested: undo
aws iam delete-role-policy --role-name "$ROLE" --policy-name incident-deny-bedrock
```

Letter text still reaches the proxy; requests end in 502. It can take a few minutes to apply.

### 9.3 What the user sees

After tapping send: "We couldn't reach the service. Nothing was saved.", a note that trying again sends the same text, **Try again** and **Back to the letter** (in their chosen language; Somali text is still a draft). Scanning and text recognition on the phone still work. There is **no message saying the service is deliberately off**, no expected return time, and no way to push a notice. The App Store listing stays up unless you remove the app from sale in App Store Connect, which does not affect installed copies. Today the Release build has an empty service address, so it always shows this message.

**Over when (back on).** `/health` 200, one made-up explain request 200.

**Write down.** Off and on times, reason. **Tell.** No channel exists for telling users.

## 10. Missing today

Phases are proposals. "P11" etc. are the phases in `docs/implementation-plan.md`.

| Missing | Effect | Proposed fix | Phase |
|---|---|---|---|
| Proxy sends `temperature: 0`, which Sonnet 5.5 rejects on Anthropic's model page (Bedrock Converse being checked separately); thinking is on by default with a 2500-token cap | The first real calls may all fail | Check on Bedrock; adjust the request and evals | 9 Part B |
| Planned model (Sonnet 5.5) is "Active (legacy)" on Anthropic's API; AWS date not checked | A migration to plan; Sonnet 5.6 has no `eu.` profile | Decide the model before the first eval | 9 Part B |
| Retention mode `none` is not set or checked by code, template, canary or founder checklist | Letter text could be kept by the provider side | Add step 3a to the checklist; consider a canary check | 9 Part B |
| No alarms or notifications | You learn of outages from users | CloudWatch alarms on errors, throttles, 5xx counts, sent to your phone; outside the proxy stack or with its template tests updated | 11 |
| No budget alert or cost cap | Spend noticed late | AWS Budgets alert and Cost Anomaly Detection | 9 Part B (before first real call) |
| No switch in the repository; off switch never tried | Slow or wrong under stress | Rehearse 9.1 and 9.2 on staging; optionally a small script | 11 |
| No tested rollback; no versions or aliases | Rollback takes a full rebuild | Lambda version + alias (changes the URL setup, so decide before the app ships); rehearse section 8 | 11, before 14 |
| No production config, stack name or deploy record | Unclear what is live | Production entry in `samconfig`; record commit and model per deploy | 14 |
| App has no "service is down/paused" message and no remote notice | Users retry and do not know why | Decide on a distinct maintenance response and copy (Somali by you) | 12 |
| Function URL is fixed inside the app; no custom domain | Cannot move the service without an app update | Decide before release (a domain usually adds an edge processor; needs privacy review) | before 14 |
| No report-a-problem path or support address | Harmful explanations go unheard | Support URL (already required) plus an in-app entry that warns not to send the letter | 13–14 |
| Canary covers staging only, runs on push or by hand | Production logs never checked | Production log search procedure without the fault function; scheduled run | 14 |
| Proxy log has no model, version or advice-fallback field | Hard to link errors to a change | Consider a commit field (needs a decision: the log has a fixed field list) | 12 |
| Per-IP limit is per running copy; no global limit | Abuse costs money | Revisit after TestFlight data | 14 |
| No second provider or fallback model | Outage means no service | Accept and write it down, or evaluate one | 14 |
| No model lifecycle check | Surprise end of life | Monthly calendar reminder | 14 |
| No breach procedure agreed with a lawyer; DPIA question Q-L3 open; AWS breach-notice time (V9) open | Decisions made under time pressure | Name the lawyer; answer both; keep a breach register | 9 Part B (V9), 11 |
| This runbook is not rehearsed | Commands may be wrong | Dry run of sections 4, 8 and 9 on staging | 14 |

## Sources

Project: `proxy/template.json`, `proxy/samconfig.example.toml`, `proxy/brevhjelp_proxy/`, `proxy/canary/run_canary.py`, `proxy/config/approval.json`, `.github/workflows/canary.yml`, `DocumentCore/Sources/ExplainClient/`, `Config/App-Release.plist`, `docs/ai-pipeline.md` section 9, `docs/dpia-draft.md`, `docs/plans/phase-9.md` Part B, `docs/verification/phase-9-founder.md`.

Public: gdpr-info.eu/art-33-gdpr · docs.aws.amazon.com/lambda/latest/dg/configuration-concurrency.html · docs.aws.amazon.com/bedrock/latest/userguide/model-lifecycle.html · platform.claude.com/docs/en/models/sonnet-5-5/overview · platform.claude.com/docs/en/build-with-claude/claude-on-amazon-bedrock-legacy

Draft inputs: `docs/preparation/v1-v11-draft.md` (step 3a), `docs/preparation/session-guide.md`.
