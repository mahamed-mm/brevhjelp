# Phase 9 founder checklist (prerequisites for Part B)

Part A of Phase 9 is built and tested with mocks. Part B (real provider calls, the live eval run, the staging canary) waits on the nine items below. Do them in order.

**Claude does not run any of these.** Claude never deploys, never pushes, and never calls AWS or any AI provider. You run every command here yourself. Claude only edits files in the repository when you ask.

No real letters, ever. Synthetic letters only. Do not put account IDs, email addresses or personal data in the repository. Keep evidence files out of git unless the item says otherwise.

## 1. AWS account in your name, and the Region

- Create or use an AWS account in your own name (you are the data controller).
- Pick the Region. Use `eu-north-1` if it is a source Region of the Claude EU inference profile on the AWS inference-profile page. Otherwise use `eu-central-1`.
- Check: open the Bedrock console in that Region and look at the `eu.` profile for Claude. Its source Regions are listed on the profile page.
- Evidence: write the Region and the date in `docs/decisions.md` (one line). Save a screenshot of the profile page outside git.
- Quota check: Lambda concurrent executions must be at least 21. Reserved concurrency is 10 plus 1, and AWS keeps 10 unreserved. New accounts may start at 10. In Service Quotas, open Lambda, "Concurrent executions", and request an increase if it is below 21. Evidence: a screenshot of the quota value.

## 2. Bedrock model access, terms and DPA

- Enable model access for Claude Sonnet 5.5 and Claude Haiku 5.5 through the `eu.` inference profile. Accept the terms.
- Save a dated PDF of the AWS Service Terms and the AWS DPA (DPIA V3, legal question 18).
- Check: both models show "Access granted" in the Bedrock console.
- Evidence: put the PDF at `docs/legal/dpa-<YYYY-MM-DD>.pdf` (decide with privacy-reviewer whether it is committed). Note the date. You will give this date and path in item 9.

## 3. Bedrock model-invocation logging is off

- Check: Bedrock console, Settings, "Model invocation logging". It must be off, with no S3 bucket and no log group set.
- Or run `aws bedrock get-model-invocation-logging-configuration --region <region>` yourself. The answer must have no `loggingConfig`.
- Evidence: a screenshot or the command output (it holds no letter text), kept with the item 2 PDF.

## 4. DPIA V1–V11 written answers

- Write the V1–V11 answers in `docs/dpia-draft.md`, together with privacy-reviewer.
- Check: every V item has a written answer and a date. No item says "open".
- Evidence: the commit that records them. Note the date for item 9 (`dpia_v1_v11_recorded_on`).

## 5. Somali items

Supply these (pipeline section 10, questions 4 and 6). You approve all Somali text. `somali-language-reviewer` only flags.

- The frame phrase.
- The forbidden list.
- The date form.
- The register.
- The neutral sentence (Somali version of "This part could not be shown.").

Check: each one is written down in full. The system prompt has no `[SO:` placeholder left once Claude fills them in.

When Claude replaces the `[SO:` placeholders, the same commit also updates the release tripwire test (`test_committed_prompt_refuses_while_it_has_placeholders` in `proxy/tests/test_bedrock.py`), which fails on purpose once the placeholders are gone. The header line of the Somali forbidden list in the system prompt must keep its form, `Somali, forbidden:` (today `Somali, forbidden [SO: …]:`), followed by at least one phrase. Otherwise the proxy refuses to start (fail-closed): it reads the lists from the prompt when it loads.
Evidence: the file or message where you gave them, and the date for item 9 (`somali_items_supplied_on`). If you confirm the Somali advice-phrase lists, say so; Claude then sets `somali_lists_confirmed` to true.

## 6. Rate limits and log retention

- Today: 6 requests per minute and 40 per hour per client (P5), and 7-day log retention.
- Confirm them, or give new numbers.
- Evidence: a line in `docs/decisions.md`.

## 7. GitHub OIDC role for the canary

Create an IAM role that GitHub Actions can assume. It may do only the four things below.

Trust policy. Replace `<owner>` with your GitHub user name. Set the OIDC provider to `token.actions.githubusercontent.com` first (IAM, Identity providers).

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::<account-id>:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
          "token.actions.githubusercontent.com:sub": "repo:<owner>/brevhjelp:ref:refs/heads/main"
        }
      }
    }
  ]
}
```

Permission policy. Replace `<region>`, `<account-id>` and `<stack>` (the stack name, `brevhjelp-proxy-staging` unless you changed it).

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["logs:StartQuery", "logs:GetQueryResults"],
      "Resource": [
        "arn:aws:logs:<region>:<account-id>:log-group:/aws/lambda/<stack>-explain:*",
        "arn:aws:logs:<region>:<account-id>:log-group:/aws/lambda/<stack>-canary-fault:*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": "cloudtrail:LookupEvents",
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": "bedrock:GetModelInvocationLoggingConfiguration",
      "Resource": "*"
    }
  ]
}
```

Notes: `logs:GetQueryResults` does not accept a log group resource in some accounts. If AWS refuses the policy or the query is denied, change only that action's `Resource` to `"*"` and say so in `docs/decisions.md`. `cloudtrail:LookupEvents` and the Bedrock action have no resource scope.

Then, in the GitHub repository settings (Variables, not Secrets), set:

- `CANARY_ROLE_ARN`: the role ARN.
- `CANARY_REGION`: the Region from item 1.
- `CANARY_URL`: the `ExplainUrl` stack output (after item 8).
- `CANARY_FAULT_URL`: the `CanaryFaultUrl` stack output.
- `CANARY_LOG_GROUPS`: `/aws/lambda/<stack>-explain,/aws/lambda/<stack>-canary-fault`

Check: the workflow `canary` stays skipped while `CANARY_ROLE_ARN` is empty. Evidence: the role's ARN is not secret, but do not commit it.

## 8. Build and deploy to staging (Stage `staging`)

Do this only after items 1 and 2. The URLs from the deploy go to item 7.

Go to the proxy folder:

```bash
cd proxy
```

Copy the example config. `samconfig.toml` is git-ignored. Edit it: set `region`, `ModelId`, `InferenceProfileArn` and `FoundationModelArns` (they hold your account ID, which stays out of git).

```bash
cp samconfig.example.toml samconfig.toml
```

Build:

```bash
sam build
```

Lint the template before you deploy:

```bash
sam validate --lint
```

Deploy:

```bash
sam deploy --config-file samconfig.toml
```

The deploy asks you to confirm the change set. Read it. Check that it creates only the two functions, their two log groups and two roles, and nothing outside the Region.

After the deploy, from your machine, check that the proxy answers (use the `ExplainUrl` output; do not post it anywhere public):

```bash
curl -i <ExplainUrl>/health
```

It must answer `200`. Evidence: the status line (not the URL).

Until item 9 is done, the proxy still refuses to call Bedrock: `/health` answers `200`, and `POST /v1/explain` answers `503` with `{"error":"upstream_unavailable"}` (one log line each, nothing else). That is correct. After item 9 and the redeploy, the next explain request builds the Bedrock client.

## 9. Fill `proxy/config/approval.json`

- Tell Claude the dates and paths: DPA accepted on (item 2), the terms copy path (item 2), DPIA V1–V11 recorded on (item 4), Somali items supplied on (item 5), and whether the Somali lists are confirmed.
- Claude edits the file and shows you the diff. You commit and push it yourself, then redeploy with the item 8 commands.
- Check: `BedrockProvider` constructs only when the first four fields are filled and the system prompt has no `[SO:` placeholder. The committed file today has every field `null`. The tests never read this file (they use temporary copies), so filling it cannot turn CI red; only the tripwire test in item 5 changes, in the Somali-items commit.
- Evidence: the commit.

## After items 1–9

Part B can start: the first real calls (synthetic letters only), the live eval run, and the staging canary.

The live eval run (you or Claude, from your machine, with your AWS credentials):

```bash
PYTHONPATH=proxy python3 evals/tools/run_evals.py --provider bedrock
```

The canary then runs from GitHub (push to `main` touching `proxy/**`, or Actions, "canary", "Run workflow"). It exits 0 only if every path answered as expected and every search found zero hits.

Read its result with these limits in mind:

- **Rate.** Each run spends 10 counted requests from one IP on the fault function (3 error paths and 7 rate-limit requests; the oversized body is refused before it is counted). The limit is 6 a minute and 40 an hour per IP, so run it at most 4 times an hour and wait at least 60 s between runs. Otherwise a run fails falsely with `429` on a path that expects another status.
- **CloudTrail.** The CloudTrail lookup covers management events only and lags up to about 15 minutes, so "0 hits" there is necessary, not sufficient. The CloudWatch Logs Insights search of both log groups is the main check. A log search that returns the 10 000-line limit fails the run as "log search truncated", because lines past the limit were never searched.
- **Which deployment.** A run on push tests the deployment that is live, which may be older than the push: staging is deployed by hand (item 8). Redeploy first if the push changed the proxy.
- **Permissions.** The `logs:GetQueryResults` fallback in item 7 (`Resource` `"*"` for that one action, recorded in `docs/decisions.md`) still applies.
