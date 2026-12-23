# DPIA provider questions V1–V11: draft answers

> **DRAFT. UNCONFIRMED. NOT LEGAL ADVICE.**
> Nothing here counts as an answer until the founder checks it and records it in `docs/dpia-draft.md`.
> `proxy/config/approval.json` stays `null`. This file does not change that, and no real provider call may be made because of it.

- **Route:** Claude on Amazon Bedrock, EU geographic inference profile. **Controller:** the founder, as an individual (decisions of 2026-12-21).
- **All web pages were read on 2026-12-23.** They can change, so save your own dated copies.
- No AWS account was opened and no AWS or AI call was made. Anything that needs an account is unchecked.
- "Not found" means it was looked for and not found. It does not mean "no".

**The three statuses.** *Supported by public documentation*: an official page says it, but you have not yet checked it in your account. *Needs the contract or account*: only your account, a saved document or a written AWS reply can settle it. *Legal question*: a lawyer or the founder must judge it.

| # | Topic | Status |
|---|---|---|
| V1 | Region pinning | supported by public documentation |
| V2 | Sub-processors | supported by public documentation |
| V3 | Data processing agreement (DPA) | legal question |
| V4 | No training | legal question |
| V5 | Retention, abuse detection, human review | needs the contract or account |
| V6 | Prompt logging | supported by public documentation |
| V7 | Support and staff access | needs the contract or account |
| V8 | Who is the processor | legal question |
| V9 | Certificates and breach notice | needs the contract or account |
| V10 | Proxy host | needs the contract or account |
| V11 | US parent and transfers | legal question |

Count: 3 public documentation, 4 contract or account, 4 legal.

**Also open, and not covered by V1–V11:** whether Anthropic's Usage Policy allows this app without a human reviewer. See the next section.

---

## Open before real use: Anthropic's Usage Policy

Anthropic's Bedrock terms make its [Usage Policy](https://www.anthropic.com/legal/aup) part of the contract (section D.2). The version read is effective December 8, 2026.

**What it says (paraphrased)**

- *Legal* is a high-risk area. It covers advising a person on their legal rights, obligations or liability, on what to do in a specific legal matter, or preparing legal documents for them.
- For such advice, a qualified person must review the output, with power to change it, **before** the person receives it. The person must also be told clearly that AI was used.
- Not covered: general information that is not applied to the person's own situation, and helping someone understand advice or a decision that a qualified person has already given them. The second exclusion ends where the explanation becomes new high-risk advice.

**The app has no human reviewer.** Results go straight to the user.

| Reasons it may fall outside the rule | Reasons it may fall inside |
|---|---|
| The app restates a letter the user already has. It decides nothing. | The exclusion speaks of a decision or advice from a *qualified person*. A debt demand, a reminder, a notice or a summons may be neither. Some decisions may be automated. |
| The prompt forbids advice, predictions and judging the decision. Every `what_to_do` item must begin with "The letter says" or "The letter asks you to". | `what_to_do` lists actions in the user's own case. A reader may take it as "what to do", whatever the opening words are. |
| Each item and deadline must carry a sentence from the letter, and items whose quote is not found are removed. | The quote check shows that the sentence exists. It does not show that the explanation of it is right. |
| Unclear letters get a fallback that sends the user to the sender. | Letters about immigration, benefits and debt state rights, duties and deadlines. A mistake can cost the user a right. |
| The app says that AI made the text and that it is not legal advice. | A label does not decide what the text is. Disclosure is a separate duty and does not replace human review. |

**No conclusion is drawn here.** Get a written view from Anthropic or a lawyer before real use.

**Draft question the founder could send (no names):**

> We are planning a mobile app that uses Claude through Amazon Bedrock. A user photographs an official letter addressed to them, for example a decision, a reminder, a debt collection notice or an immigration letter. The app explains in simple language what the letter says. It lists the requests and deadlines stated in the letter, each with the sentence it comes from. It is instructed not to give advice, predict outcomes or assess the decision. Users are told that the text is made by AI and can be wrong. No person reviews an explanation before the user sees it.
>
> 1. Is this a High-risk AI Recommendation in the Legal area of your Usage Policy, or does an exclusion apply?
> 2. Does the answer depend on the type of letter, or on the list of requests?
> 3. If human review is required, what would meet the requirement?
> 4. The customer would be an individual, and the app would be offered to the public. Do your Bedrock terms allow this, given that they say the services are not for consumer use?

**Telling users to check (terms, section D.3).** You must tell users not to rely on factual statements without checking them independently, because they may be false, incomplete, misleading or out of date. Compare with the app's English texts:

| Text in the app | What it covers |
|---|---|
| `result.disclosure`: "Made by AI. It can be wrong. Compare it with the letter text below." | AI, possible error, check against the letter |
| `privacy.row4`: "The explanation is made by AI. It can be wrong. Always check it against the letter." | The same, before first use |
| `aisheet.row1` to `row4` | Not made by a person; can misread; not legal advice; compare with the letter |

These texts cover the main point. Two gaps to ask about: none says the explanation can be *incomplete*, and a user who cannot read Norwegian may be unable to check it against the letter. Any new wording needs the founder's approval in Somali.

## What the code really uses

| Item | What is in the repository |
|---|---|
| Region | `eu-north-1` (Stockholm) or `eu-central-1` (Frankfurt) only: `REGIONS` in `proxy/brevhjelp_proxy/providers/bedrock.py`, and a rule in `proxy/template.json`. The example config uses `eu-north-1`. The final choice is not recorded. |
| Model ID | **Not set yet.** `proxy/samconfig.example.toml` has a placeholder. The code accepts any ID that starts with `eu.` and does not contain `fable`. |
| Planned models | Claude Sonnet 5.5 first; Haiku 5.5 is also in the checklist. IDs on the AWS model pages: `eu.anthropic.claude-sonnet-5-5` and `eu.anthropic.claude-haiku-5-5`. |
| API | Converse, on the `bedrock-runtime` endpoint. No Bedrock project, no prompt caching, structured output off. |
| Model settings | Every call sends `temperature` 0 and `maxTokens` 2500, with no thinking setting. Both need attention: see "Code fixes before the first call". |
| Retention mode | **Nothing sets it or checks it**: not the code, the template, the canary or the founder checklist. |

---

## V1. Can processing be kept in the EU/EEA, with no overflow outside?

**Draft answer.** Yes to EU, no to one Region. From Stockholm or Frankfurt, a request to the EU profile can be processed in any of six Regions, all in EU member states:

| Region | Country |
|---|---|
| `eu-north-1` Stockholm | Sweden |
| `eu-central-1` Frankfurt | Germany |
| `eu-west-1` Ireland | Ireland |
| `eu-west-3` Paris | France |
| `eu-south-1` Milan | Italy |
| `eu-south-2` Spain | Spain |

The list is the same for Sonnet 5.5 and Haiku 5.5. **Do not call from Zurich or London:** Zurich adds Switzerland to the list and London adds the UK. The code and template already block both as source Regions. For these models, London is the only place listed with single-Region processing on this endpoint, so "one EU Region only" is not available.

**What supports it**

| Page | Paraphrase |
|---|---|
| [Sonnet 5.5 model page](https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-anthropic-claude-sonnet-5-5.html), [Haiku 5.5 model page](https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-anthropic-claude-haiku-5-5.html) | Tables of source and destination Regions, as above. |
| [Geographic cross-Region inference](https://docs.aws.amazon.com/bedrock/latest/userguide/geographic-cross-region-inference.html) | Requests stay in the geography. Text may leave the source Region. Anything stored for abuse detection is stored in the destination Region. |
| [Inference profile support](https://docs.aws.amazon.com/bedrock/latest/userguide/inference-profiles-support.html) | The Region list of a geographic profile does not change. AWS still says not to trust the `eu.` prefix alone, and to read the list back. A request can go to a Region you have not switched on yourself. |
| [AWS DPA](https://d1.awsstatic.com/legal/aws-dpa/aws-dpa.pdf), section 12.1 | AWS keeps data in the Regions you select, except where needed to provide the service or to obey the law. |

**Status:** supported by public documentation

**Founder: do and save**

1. Choose the Region and record it.
2. Run this for each model you will use. It reads settings and sends no letter text. Save the output.

   ```bash
   aws bedrock get-inference-profile --region eu-north-1 \
     --inference-profile-identifier eu.anthropic.claude-sonnet-5-5 \
     --query 'models[].modelArn'
   ```

3. Check that only the six Regions above appear. If any other appears, stop.
4. After the first permitted synthetic calls (Part B), look at the field `additionalEventData.inferenceRegion` in CloudTrail. AWS says it shows where a cross-Region request was processed ([page](https://docs.aws.amazon.com/bedrock/latest/userguide/cross-region-inference.html)). Save an example.
5. Say "processed in the EU" in user texts, never "processed in Sweden".

**Setup note (not a privacy problem).** AWS says the permission policy must list the model in the source Region and in **all** destination Regions. The example config lists only Stockholm and Frankfurt. With only those two, calls may be refused. Use the full list from step 2 for `FoundationModelArns`.

**Two more permission points**

- *Tie the models to the profile.* AWS's [example policy](https://docs.aws.amazon.com/bedrock/latest/userguide/geographic-cross-region-inference.html) adds a condition, `bedrock:InferenceProfileArn`, so the models can be used only through that profile. `proxy/template.json` has no such condition. Adding it would stop the proxy role from calling a model directly.
- *First use needs AWS Marketplace permissions:* `aws-marketplace:Subscribe`, `aws-marketplace:Unsubscribe` and `aws-marketplace:ViewSubscriptions` ([page](https://docs.aws.amazon.com/bedrock/latest/userguide/model-access.html)). The proxy role has none, and should not get them. AWS says someone who has them can enable the model once for the account. An administrator can do that with the first permitted call, or with the agreement commands, which send no prompt. Either way it accepts Anthropic's terms, so do it only after to-do step 10.

---

## V2. Who are the sub-processors, where are they, and will we be told about changes?

**Draft answer.** AWS publishes the list, says it updates the page at least 30 days before adding one, and offers email notice. For our services the relevant entries look like this. This is our reading; AWS does not publish a list per customer.

| Type | Relevant to us? |
|---|---|
| AWS companies that run the data centres | Yes: the ones in Germany, Sweden, Italy, Spain, Ireland and France |
| AWS companies that give customer support, including in the USA, India, South Africa, Costa Rica and Egypt | Only if you share letter text in a support case (see V7) |
| AWS companies that improve services | Bedrock and Lambda are not on this list. **CloudWatch is**, with locations that include the USA and India. Service Terms 8.2 ties this to CloudWatch's AI/ML features. Our logs should hold no letter text or IP address. |
| Outside companies (SMS, maps, domains) | We use none of those services |

Anthropic is not on the AWS list. AWS says Anthropic does not receive prompts or answers.

**What supports it**

| Page | Paraphrase |
|---|---|
| [AWS sub-processors](https://aws.amazon.com/compliance/sub-processors/), last updated 2026-12-14 | The list, the 30-day notice, email subscription. |
| [AWS DPA](https://d1.awsstatic.com/legal/aws-dpa/aws-dpa.pdf), section 6 | You give general permission for sub-processors. If you object, you can end the agreement, stop using the service or move Region. You cannot veto one. |
| [AWS Service Terms](https://aws.amazon.com/service-terms/), section 8.2 | CloudWatch AI/ML features may use content to improve the service, also outside your Region, unless you opt out through AWS Organizations. |

**Sources disagree:** `docs/provider-comparison.md` gives the page date as 2026-10-30. It is now 2026-12-14. What changed was not checked.

**Status:** supported by public documentation

**Founder: do and save**

1. Save a dated PDF of the page and subscribe to email updates.
2. Do not turn on CloudWatch AI/ML features on the proxy logs.
3. Decide what you will do if you object to a new sub-processor.

---

## V3. Is there a data processing agreement in force for someone like us?

**Draft answer.** The AWS DPA is part of the AWS Service Terms and applies when personal data is processed with AWS services. There is nothing to sign. A customer with a Norwegian account address contracts with Amazon Web Services EMEA SARL (Luxembourg), under Luxembourg law. The DPA text also names Amazon Web Services, Inc. (USA) as a party. No rule that excludes individuals was found in the parts read.

Two points for a lawyer:

- If the DPA and the Service Terms conflict, the **Service Terms win** (DPA section 16).
- Whether automatic incorporation meets GDPR article 28(3), and our own rule of a "signed DPA", is open (DPIA legal question 18).

**What supports it**

| Page | Paraphrase |
|---|---|
| [AWS Service Terms](https://aws.amazon.com/service-terms/), section 1.14, last updated 2026-12-04 | Brings in the DPA, the Supplementary Addendum and the EU standard contractual clauses. |
| [AWS Customer Agreement](https://aws.amazon.com/agreement/), section 12, last updated 2026-10-29 | The contracting company depends on the account country. |
| [AWS EMEA country list](https://aws.amazon.com/legal/aws-emea-countries/) | Norway is listed. |
| [AWS DPA](https://d1.awsstatic.com/legal/aws-dpa/aws-dpa.pdf) | AWS acts as processor for a customer who is a controller. |

**Status:** legal question

**Founder: do and save**

1. Set the account country and billing address to Norway. The contracting party follows from them.
2. Save dated PDFs of the Customer Agreement, Service Terms, DPA, Supplementary Addendum, standard contractual clauses and Anthropic's Bedrock terms (V8).
3. Save proof of the account country, the contracting party (for example the first invoice) and the acceptance date.
4. Get a lawyer's answer on incorporation before you fill in `dpa_accepted_on`.

---

## V4. Is training on our data excluded by contract?

**Draft answer.** The public statement is clear, but the DPIA asks for a contract clause, and whether the contract wording is enough is still open (lawyer question 3). AWS says plainly: neither AWS nor the model companies use Bedrock inputs or outputs to train Amazon or third-party models. This is the AWS sentence that the DPIA and the comparison marked "verify". **It is in the Bedrock FAQ, which is not itself a contract.** The contract support is indirect:

- Service Terms 50.3 lists the AI services whose content AWS may use for improvement. Bedrock is not on the list, and the section says it does not apply to services that are not listed.
- DPA section 3 limits AWS's use of customer data to providing the service or obeying the law.
- Anthropic's terms for Bedrock say Anthropic may not train on customer content.

A direct "we do not train on Bedrock content" sentence in the AWS contract documents was **not found**.

**What supports it**

| Page | Paraphrase |
|---|---|
| [Bedrock FAQ](https://aws.amazon.com/bedrock/faqs/), Security section | No training on inputs or outputs, and no sharing with model companies. |
| [AWS Service Terms](https://aws.amazon.com/service-terms/), sections 50.3 and 50.12 | See above. Section 50.12.5 lets AWS share usage information with the model company, but not your content. |
| [Third-party model terms](https://aws.amazon.com/legal/bedrock/third-party-models/), Anthropic section B | Anthropic may not train on customer content. |

**Status:** legal question

**Founder: do and save**

1. Save dated PDFs of the FAQ, the Service Terms and the Anthropic section.
2. Ask the lawyer whether the indirect contract wording is enough for a "contractual" promise.

---

## V5. Is anything kept after the answer is sent, and can anyone read it?

**Draft answer.** For Sonnet 5.5 and Haiku 5.5 the public pages point to no storage and no human review. **Do not record this as settled yet**, for two reasons: the retention mode is not set, and no page was found that names these two models as non-retaining or says that they permit `none`. That they are missing from AWS's list of retaining models is a good sign, not a confirmation.

**How the setting works**

| Point | What AWS says |
|---|---|
| The setting | A mode: `none`, `default`, `aws_review`, an old mode `provider_data_share`, or `inherit`. |
| New accounts | Start at `inherit`, which means the model's own rule applies. **`none` is not the default.** |
| Scope | **Per Region and per endpoint.** Setting it in Stockholm does nothing for Frankfurt. `bedrock-runtime` (ours) and `bedrock-mantle` are separate. A project's own mode overrides the account mode; our code uses no project. |
| With `none` | Nothing is written to durable storage. A model that requires retention is refused with an error. Exception: content flagged as possible child sexual abuse material (CSAM). |
| How to set it | API or command line. AWS says there was no console page for it at launch. |
| How to verify it | `get-account-data-retention` returns the mode and the time it changed. |

**Which models it affects**

| Model | Rule found |
|---|---|
| Claude Fable 5, 5.1, 5.2 **and Claude Opus 5.6** | All traffic is kept up to 30 days. AWS staff may review flagged traffic. Refused under `none`, unless AWS approves the account for zero retention. |
| Any Claude model used through the Cyber Verification Program | Same retention. Do not enrol. |
| Sonnet 5.5, Haiku 5.5 | Not on the AWS list of models that store data. Not on Anthropic's list of models that need 30-day retention. **No AWS page was found that says so for them by name.** |

**Abuse detection.** Automated checks may run on Bedrock traffic, and no way to switch them off was found. AWS describes Bedrock as built so that its operators have no access, apart from the storage and review cases above. When content is flagged in the EU, AWS says review happens in the EU.

**What supports it**

| Page | Paraphrase |
|---|---|
| [Data retention](https://docs.aws.amazon.com/bedrock/latest/userguide/data-retention.html) | The modes, scope, commands and refusal under `none`. |
| [Abuse detection](https://docs.aws.amazon.com/bedrock/latest/userguide/abuse-detection.html) | Which models store content; the CSAM exception. |
| [Automated and human review](https://docs.aws.amazon.com/bedrock/latest/userguide/automated-review-human-review.html) | Review applies only where the model company requires it. The mode is set in each Region you call from. |
| [Service Terms](https://aws.amazon.com/service-terms/) 50.12.2 | For the models on the abuse detection page: up to 30 days' storage, longer if the law requires. |
| [Anthropic: Covered Models](https://support.claude.com/en/articles/15425695) and [API and data retention](https://platform.claude.com/docs/en/manage-claude/api-and-data-retention) | The list of models that need 30-day retention. Sonnet 5.5 and Haiku 5.5 are not on it. |

**Sources disagree**

| Our documents | Today's pages |
|---|---|
| The comparison and the DPIA treat only "Fable-class" models as retaining. The code blocks only names with `fable`. | **Opus 5.6 now has the same rule.** An `eu.` Opus 5.6 ID would pass the code check. Mode `none` is what would stop it. |
| The comparison quotes AWS as saying that Claude models released before Fable 5 need no retention. | That sentence is **not on the page now**. |
| The comparison (section 8) and R-21 expect you to read a model's allowed modes back. | AWS shows allowed modes only on `bedrock-mantle`. The model pages list these two models there only for a US government Region. **You may not be able to do this check in the EU.** |
| The DPIA says "nothing stored" for this model class. | True only with the CSAM exception. The abuse page describes it for images; the Service Terms and the retention page do not limit it to images. We send text only. |
| The Bedrock FAQ says content is stored in the Region you use. | The cross-Region page says abuse-detection storage is in the **destination** Region. For us both are in the EU. |

**Status:** needs the contract or account

**Founder: do and save**

1. Set mode `none` and read it back **before any model call** (proposed checklist text below).
2. Ask AWS for **written confirmation**: "Do Claude Sonnet 5.5 and Haiku 5.5 permit retention mode `none` on the `bedrock-runtime` endpoint? Does Bedrock retain or review inputs or outputs for Claude Sonnet 5.5 and Haiku 5.5 through the EU profile, with mode `none` set in the source Region? Does that mode also govern processing in the destination Regions?" Send no letter text.
3. Save the reply and the command output.
4. Keep the setting and evidence current: repeat at every model or Region change.

---

## V6. Are prompts logged for debugging or quality?

**Draft answer.** Bedrock's logging of full requests and answers is off by default. If someone turns it on, it writes to your own storage in the same account and Region. CloudTrail, the AWS activity log, records that a Converse call happened. AWS's sample entry for a similar call (InvokeModel) shows the model ID and no prompt text. A clear statement that prompts never appear there was not found, so the staging canary searches CloudTrail too.

**What supports it**

| Page | Paraphrase |
|---|---|
| [Model invocation logging](https://docs.aws.amazon.com/bedrock/latest/userguide/model-invocation-logging.html) | Off by default. Same account and Region only. |
| [CloudTrail and Bedrock](https://docs.aws.amazon.com/bedrock/latest/userguide/logging-using-cloudtrail.html) | Converse calls are recorded as management events. |

**Status:** supported by public documentation

**Founder: do and save**

1. Do checklist item 3 in the chosen Region and save the output. It must show no logging configuration.
2. Repeat it after any change to the account. The staging canary checks it too.

---

## V7. Can AWS staff, including staff outside the EEA, read letter text?

**Draft answer.** AWS says staff do not have remote access to customer data, with three exceptions: you ask for it, it is needed to prevent fraud or abuse, or the law requires it. The support role in your account sees information about resources, not customer data. Support companies in and outside the EEA are listed as handling customer data only if you share it in a case.

**Not found:** a contract promise that only EEA staff will handle our support cases or our data. AWS offers a stricter arrangement for its separate European Sovereign Cloud, which is not the route we chose. Whether Claude is available there was not checked.

**What supports it**

| Page | Paraphrase |
|---|---|
| [Privacy features of AWS services](https://aws.amazon.com/compliance/privacy-features/) | No remote access, with the three exceptions. Bedrock and Lambda are both ticked. |
| [Operator access](https://aws.amazon.com/trust-center/operator-access/) | Lambda is named as built without operator access. Support staff do not have access to customer data. |
| [AWS Support role](https://docs.aws.amazon.com/awssupport/latest/user/using-service-linked-roles-sup.html) | The role gives access to resource details, and its use appears in CloudTrail. |
| [Sub-processors](https://aws.amazon.com/compliance/sub-processors/), section 2c | Support companies and countries. |
| [AWS DPA](https://d1.awsstatic.com/legal/aws-dpa/aws-dpa.pdf), sections 3 and 4 | Access only as needed to provide the service or obey the law. Staff have confidentiality duties. |

**Sources disagree:** the web pages are stricter than the DPA. The DPA allows access where necessary to maintain or provide the service. If only the contract counts, the promise is weaker.

**Status:** needs the contract or account

**Founder: do and save**

1. Ask AWS in writing: "Can staff outside the EEA access Bedrock inputs or outputs, or Lambda memory, for any reason? Which contract clause says so?"
2. House rule: **never put letter text, screenshots or logs with content in an AWS support case.**
3. Save the reply and dated PDFs of the pages.

---

## V8. Who is the processor: AWS or Anthropic?

**Draft answer.** AWS. Both AWS and Anthropic say so for Bedrock, and AWS says model companies have no access to prompts or answers. **But the contract papers are not tidy.** Using Claude on Bedrock also means accepting Anthropic's commercial terms, and for EEA customers the contracting company there is Anthropic Ireland, Limited.

**What supports it**

| Page | Paraphrase |
|---|---|
| [Anthropic: API and data retention](https://platform.claude.com/docs/en/manage-claude/api-and-data-retention) | On Bedrock the cloud provider is the data processor. |
| [Bedrock data protection](https://docs.aws.amazon.com/bedrock/latest/userguide/data-protection.html) | Models run in accounts owned by AWS. Model companies cannot reach them, the logs, or prompts and answers. |
| [Third-party model terms](https://aws.amazon.com/legal/bedrock/third-party-models/), Anthropic section | The terms you accept for Claude on Bedrock. |
| [Request access to models](https://docs.aws.amazon.com/bedrock/latest/userguide/model-access.html) | Your first use of a third-party model accepts its terms. |

**Sources disagree**

- Anthropic's documentation says AWS is the processor. Anthropic's Bedrock terms (section C) also bring in **Anthropic's own DPA** for data sent through the services. A lawyer should say what that means when Anthropic receives no content.
- **Consumer use.** The document is "Anthropic on Bedrock - Commercial Terms of Service", version August 18, 2025. Its opening note says the services are "not for consumer use" and points to separate consumer terms for products such as Claude.ai. "Consumer use" is not defined. On the other side, section A.1 allows a customer to power products for its own end users, and the terms can be made with "you" as well as with an organisation, so an individual customer is not expressly barred. How the note applies to an individual with a public app is open: ask Anthropic, AWS or a lawyer (question 5).

**Personal liability.** Under section K.2 the customer must defend Anthropic, and pay court judgments or settlements the customer approved, when a third party makes a claim about what the customer or its users sent in, or about use that breaks the Usage Policy. Section K.3 has exceptions. Section L.3.b takes this duty **outside the liability cap**. With an individual as customer, it would fall on the founder personally.

**Status:** legal question

**Founder: do and save**

1. Read and save the Anthropic section before you accept it.
2. **Do not test access in the Bedrock playground.** That is a real model call, and it also accepts the terms. Checklist item 2 expects "Access granted" in the console, but AWS now describes access as on by default, so that label may not appear. AWS documents separate agreement commands (steps 1 to 4 on the model access page) that do not send a prompt.
3. Record AWS as processor only after the lawyer has looked at the two DPAs.

---

## V9. What certificates exist, and how fast are we told about a breach?

**Draft answer.**

*Certificates.* AWS lists Bedrock and Lambda as in scope for its SOC 1, 2 and 3 reports and for its ISO certificates, which include ISO 27001, 27017, 27018 and 27701. Bedrock Marketplace is excluded, and we do not use it. The certificates and reports themselves have not been read.

*Breach notice.* AWS must tell you without undue delay after it becomes aware of a security incident. **There is no number of hours.** AWS chooses how to notify, which can be by email to the account's administrators. Keeping the contact details right is your responsibility. You decide whether to notify Datatilsynet or users. GDPR article 33 gives a controller 72 hours from becoming aware, where notification is required.

**What supports it**

| Page | Paraphrase |
|---|---|
| [ISO services in scope](https://aws.amazon.com/compliance/iso-certified/) and [SOC services in scope](https://aws.amazon.com/compliance/services-in-scope/SOC/), both updated 2026-12-21 | Bedrock and Lambda are listed. |
| [AWS DPA](https://d1.awsstatic.com/legal/aws-dpa/aws-dpa.pdf), sections 9 and 10 | Incident notice, contact details, certificates and reports. The DPA mentions a confidentiality agreement for the reports. |
| [AWS Artifact FAQ](https://aws.amazon.com/artifact/faq/) | Every account can download reports after accepting the terms shown. |
| [Anthropic trust centre](https://trust.anthropic.com/) | Lists its own certificates, such as ISO 27001 and SOC 2. Background only: Anthropic does not run the Bedrock service. |

**Status:** needs the contract or account

**Founder: do and save**

1. Download the ISO 27001, 27018 and 27701 certificates and the SOC 2 report from AWS Artifact. Check the dates and that Bedrock, Lambda and our Regions are covered. Keep them out of git: they may be confidential.
2. Use an account email you read every day, and add a security contact. AWS also sends abuse questions to the account email and may suspend access if nobody replies.
3. Put the AWS notice route in the incident runbook.

---

## V10. Where does our own proxy run, and what does it keep?

**Draft answer.** The plan is AWS Lambda with a direct Function URL, in the same Region as the Bedrock call (Stockholm or Frankfurt). There is no CloudFront, WAF or API Gateway. Logs go to CloudWatch in that Region for 7 days. The template enforces the Region and the log period. **Nothing is deployed, so this describes the design, not a checked system.**

Lambda and its Function URL are in one Region, but the Bedrock call can be processed in any of the six Regions in V1. The user's IP address reaches the proxy and is used in memory only, by design.

**What supports it**

| Source | Paraphrase |
|---|---|
| `docs/decisions.md`, proxy host row, 2026-12-21 | The host decision. It says V10 is answered by that row. |
| `proxy/template.json` | Region rule, two log groups with 7 days, Function URL. |
| [Lambda function URLs](https://docs.aws.amazon.com/lambda/latest/dg/urls-configuration.html) | The address belongs to one Region and is reached over the public internet. |

**Our documents disagree:** `decisions.md` says V10 is answered. The DPIA V10 row still says "separate decision". The DPIA should be updated once staging has been checked. An AWS statement on whether Lambda itself keeps connection data such as IP addresses was **not found**.

**Status:** needs the contract or account

**Founder: do and save**

1. Record the chosen Region.
2. After the staging deploy, save evidence of the function's Region, the log groups and the 7-day setting.
3. Save the canary result once Part B is allowed to run.
4. Ask AWS whether Function URLs create any AWS-side record of client IP addresses, and for how long.

---

## V11. AWS has a US parent. What is the transfer mechanism?

**Draft answer.** The design plans no transfer of letter text outside the EU. What remains is possible access: AWS's US parent could receive a government order, or a rare exception in V7 could apply. AWS offers these mechanisms:

| Mechanism | What was found |
|---|---|
| EU standard contractual clauses (SCCs) | Part of the Service Terms. They apply automatically if data goes to a country without an EU adequacy decision. |
| EU–US Data Privacy Framework (DPF) | AWS says it is certified, under Amazon.com, Inc. Datatilsynet says transfers to companies on the official list are allowed. The EFTA site lists the decision as part of the EEA Agreement (seen in search results, not opened). |
| Supplementary Addendum | AWS promises to redirect government requests to you, challenge requests that are too broad, tell you if the law allows, and disclose the minimum. |

**The DPF is not certain for the long term.** The EU General Court upheld it in September 2025. An appeal was filed (C-703/25 P); its current status was not found. Datatilsynet advises having a fallback plan, and it notes that a US Supreme Court decision of June 2026 raises questions about the independence of a US oversight body.

**What supports it**

| Page | Paraphrase |
|---|---|
| [AWS Service Terms](https://aws.amazon.com/service-terms/) 1.14.3 and [AWS DPA](https://d1.awsstatic.com/legal/aws-dpa/aws-dpa.pdf) section 12 | When the SCCs apply. The DPA lets AWS use another recognised mechanism instead. |
| [Supplementary Addendum](https://d1.awsstatic.com/Supplementary_Addendum_to_the_AWS_GDPR_DPA.pdf) | Handling of government requests. |
| [AWS and the DPF](https://aws.amazon.com/compliance/eu-us-data-privacy-framework/) | AWS's statement that it is certified. The official DPF list was not checked. |
| [Datatilsynet on US transfers](https://www.datatilsynet.no/aktuelt/aktuelle-nyheter-2025/informasjon-om-overforinger-til-usa/) and [on the 2025 judgment](https://www.datatilsynet.no/aktuelt/aktuelle-nyheter-2025/eu-domstolen-opprettholder-adekvansbeslutningen-for-usa/) | See above. |
| [AWS GDPR Center](https://aws.amazon.com/compliance/gdpr-center/) | Points to an AWS paper that helps with transfer assessments. The paper was not read. |

**Sources disagree:** the GDPR Center still leads with SCCs and describes the US as lacking an adequacy decision. AWS's DPF page says there is one for certified companies. Ask the lawyer which mechanism to name.

**Status:** legal question

**Founder: do and save**

1. Check the official list at dataprivacyframework.gov for Amazon and save a dated copy.
2. Save the SCCs and the Supplementary Addendum.
3. Get a lawyer's view on whether a transfer impact assessment is needed, and write one if so.

---

## Missing step: retention mode (proposed text for the founder checklist)

DPIA R-21 requires mode `none`, but `docs/verification/phase-9-founder.md` has no step for it. Proposed text, to go after item 3 as "3a". It has **not** been added to the checklist, and the commands have **not** been run.

> ### 3a. Bedrock data retention is set to `none`
>
> Do this before any model call, including the playground. New accounts start at `inherit`, not `none`. The setting is per Region: use the Region from item 1. If you change Region later, do it again there.
>
> Set it:
>
> ```bash
> aws bedrock put-account-data-retention --mode none --region <region>
> ```
>
> Read it back:
>
> ```bash
> aws bedrock get-account-data-retention --region <region>
> ```
>
> - Check: the answer shows `"mode": "none"`. Anything else, including `inherit` or `default`, means stop.
> - Check: the model ID in `samconfig.toml` is exactly `eu.anthropic.claude-sonnet-5-5` or `eu.anthropic.claude-haiku-5-5`. Never use a Fable model or Opus 5.6: both need 30-day storage and possible AWS human review.
> - Check: you have not joined the Cyber Verification Program, and the proxy uses no Bedrock project. A project's own mode would override this setting.
> - If a model is refused because of the retention mode, **do not loosen the mode**. Stop and choose another model.
> - Evidence: the output of the second command, with date and Region, kept with the item 2 PDFs. Also keep AWS's written answer about Sonnet 5.5 and Haiku 5.5 (V5).
> - Repeat the second command before the first real call, before each release, and at every model or Region change.
> - If the command is unknown, update the AWS CLI. AWS says there was no console page for this setting at launch.

## Code fixes before the first call

Proposals only. No code was changed and no call was made.

| # | Problem | What the pages say | Fix to consider |
|---|---|---|---|
| 1 | The code sends `temperature` 0. | On Anthropic's own API, models from Claude 4.7 on, which includes Sonnet 5.5 and Haiku 5.5, return a 400 error for any `temperature` except 1, and the newest API version accepts none ([page](https://platform.claude.com/docs/en/build-with-claude/thinking/reference/configuration)). The AWS pages for these two models do not mention it. The same error through Bedrock Converse is **likely but untested**. | Leave `temperature` out. |
| 2 | Thinking is on by default and counts against `maxTokens`, which is 2500. The answer could be cut off or missing, and the code does not check why a reply stopped. | [AWS adaptive thinking page](https://docs.aws.amazon.com/bedrock/latest/userguide/claude-messages-adaptive-thinking.html). Sonnet 5.5 refuses `disabled`; `between_tools` turns off thinking before the answer. Haiku 5.5 accepts `disabled`. In Converse the setting goes in `additionalModelRequestFields`. | Set thinking for each model, or raise `maxTokens`. Treat a reply that stopped at the limit as a failure. Then recheck cost and the time limit. |

**Which model.** Anthropic lists Sonnet 5.5 as "Active (legacy)" and suggests moving to Sonnet 5.6 ([page](https://platform.claude.com/docs/en/models/sonnet-5-5/overview)). AWS's own page still says "Active", with end of life no sooner than September 28, 2027. The difference matters: once **AWS** marks a model Legacy, new customers cannot start using it ([lifecycle page](https://docs.aws.amazon.com/bedrock/latest/userguide/model-lifecycle.html)). Sonnet 5.6 and Opus 5.6 have no `eu` profile today ([table](https://platform.claude.com/docs/en/build-with-claude/claude-on-amazon-bedrock-legacy)), so they are not an option for this route. Check the AWS status again before opening the account and before launch.

**Possible follow-ups for a later task, not done here:** let the canary read the retention mode and fail unless it is `none` (its role would need `bedrock:GetAccountDataRetention`); and accept only the two exact model IDs in the code instead of any `eu.` ID without `fable`.

---

## Questions for a lawyer

1. Does a DPA that applies automatically through online terms meet article 28(3)? Can our rule say "in force" instead of "signed"? (V3)
2. The Service Terms override the AWS DPA if they conflict. Is that acceptable? (V3)
3. Is no-training "contractual" enough, when the clear sentence is in an FAQ and the contract support is indirect? (V4)
4. Anthropic's Bedrock terms bring in Anthropic's DPA, while both companies say AWS is the processor. Is Anthropic a processor, a separate party, or neither? Must the privacy policy name it? (V8)
5. Can an individual accept those terms for a public app, given that "consumer use" is undefined? What personal liability follows, including the uncapped duty in K.2, and from being controller as an individual? (V3, V8)
6. Does a US parent count as a transfer when processing stays in the EU? Is a transfer impact assessment needed? Which mechanism should we name? (V11)
7. Is the wording in the AWS DPA on staff access enough for health and immigration details, or do we need a written promise about non-EEA access? (V7)
8. "Without undue delay" has no hour limit. Is that enough, and when does our 72-hour period start if AWS tells us late? (V9)
9. AWS may keep, review and report content flagged as possible CSAM, including to a US body. How should the DPIA and the privacy text describe this? (V5)
10. May the app say "nothing is stored" about AWS, or must it be narrower? (V5)
11. Does explaining a letter without a human reviewer fall under the legal high-risk rule in Anthropic's Usage Policy? Do the app's texts meet section D.3? (Usage Policy section)

---

## To-do list for the founder, in order

1. Read this file. Mark anything you disagree with.
2. Send the lawyer the eleven questions, with the AWS and Anthropic documents. Send Anthropic the draft question on the Usage Policy and consumer use. **No real use before there is a written answer.**
3. Open the AWS account with Norway as the country, sign-in protection (MFA), a monitored email and a security contact. **Make no model call.**
4. Choose the Region and record it in `docs/decisions.md`.
5. Set retention mode `none` in that Region, read it back and save the output (3a above).
6. Check that model-invocation logging is off (checklist item 3) and save the output.
7. Read back the Region list for each model and save it (V1). Use the full list in `samconfig.toml`. Ask for the `bedrock:InferenceProfileArn` condition to be added to the template.
8. Save dated PDFs of all terms. Subscribe to sub-processor updates. Download the certificates.
9. Ask AWS in writing the questions in V5, V7 and V10. Save the replies.
10. Accept the model terms only after you have read them and are content with the lawyer's answers. Do not use the playground. An administrator with the three AWS Marketplace permissions enables the model once; the proxy role does not get them (V1).
11. Write your own V1–V11 answers, with dates, in `docs/dpia-draft.md` together with privacy-reviewer. Correct the outdated points: Opus 5.6, the missing AWS sentence, the V10 row.
12. Have the two code fixes made and tested with mocks, and check the model's status on AWS again.
13. Only then continue with checklist items 8 and 9. V10 needs evidence from the staging deploy, so decide with privacy-reviewer how to record V10 before that evidence exists.

## Not found or not checked

- An AWS page that names Sonnet 5.5 or Haiku 5.5 as keeping nothing, or as permitting mode `none`.
- A definition of "consumer use" in Anthropic's Bedrock terms.
- Any Anthropic statement on an app like this one under the Usage Policy.
- How Bedrock Converse reacts to `temperature` 0 for these models.
- Whether the mode in the source Region also governs the destination Regions. AWS says to set it where you call from; it does not address this directly.
- A contract promise of EEA-only support or staff access.
- A breach notice period in hours.
- A no-training sentence about Bedrock in the AWS contract documents.
- AWS-side records of client IP addresses for Function URLs.
- The current status of court case C-703/25 P, and Amazon's entry on the official DPF list.
- The content of the ISO certificates, SOC reports, SCC text and the AWS transfer paper.
- Anything that needs an AWS account.
