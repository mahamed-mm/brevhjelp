# AI provider comparison for Brevhjelp

**Document date: 2026-12-20.** Every URL below was opened and read on 2026-12-20.
Only the providers' own pages were used (documentation, legal, trust and pricing
pages). No blog posts, no third-party summaries, no memory. Nothing about the
project was sent anywhere; this is public research only.

**Status: input to Gate 4. The founder decides. This document ranks; it does not choose.**

**Terminology.** Norway is in the EEA, not the EU, so this document writes
"EU/EEA" throughout (DPIA section 9, privacy review F15). For each route the
"EEA coverage" line says whether the provider's own region or contract wording
covers an EEA customer, or only an EU one. Processing *inside the EU* satisfies
guardrail 2 for a Norwegian controller; the question is only whether the
provider's contract treats a Norwegian customer the same as an EU one.

**Scope.** Brevhjelp sends one request per letter: a system prompt plus the
redacted letter text (about 2k tokens in) and gets a JSON object back (about 1k
tokens out). No files, no batch, no stateful threads, no server-side tools. The
columns below are therefore judged for a plain stateless text request with a
JSON schema. Features that store state (batch, files, threads, code execution)
are out of scope and are noted only when they change the retention picture.

**Cell convention.** Every cell is either a cited fact (URL, then the clause or
sentence paraphrased, with short quotes where the exact wording matters) or the
literal word **verify**. A cell can also be a cited fact *plus* a **verify** on
one point; those count as verify cells in the tally at the end.

**Mapping to the DPIA verification list (docs/dpia-draft.md section 9).**
Region → V1; sub-processors → V2; DPA → V3; training → V4; retention and ZDR →
V5; abuse monitoring → V5/V6; "data stays in region" and staff access → V7;
who is the processor → V8. Certifications (V9) and the proxy host (V10) are not
covered here. V11 (transfer impact assessment) is for the founder/legal.

---

## 0. Summary matrix

| Criterion | 1 Claude API direct | 2 Claude on Bedrock EU | 3 Claude on Vertex EU | 4 OpenAI API EU | 5 Azure OpenAI EU | 6 Mistral EU | 7 Gemini on Vertex EU |
|---|---|---|---|---|---|---|---|
| EU/EEA inference region | **No** (global or US only) | Yes, `eu.` geo profile; **when called from Stockholm (eu-north-1) or Frankfurt (eu-central-1)** the destination set is six EU Regions (Zurich/London join only for Zurich/London callers) | Yes, `eu` multi-region | Yes, `eu.api.openai.com` | Yes, EU Data Zone / Sweden Central | Yes, `api.eu.mistral.ai` | Yes, `eu` multi-region |
| Processing stays in region | n/a | Yes, within the EU geography **for the six-EU-Region set above**; verify the destination list with `GetInferenceProfile` from the chosen source Region | Yes (EU member states) | Yes, with a carve-out | Yes (EU Data Boundary) | Inference yes; control plane no | Yes (EU member states) |
| DPA | Incorporated | Incorporated | Incorporated | Incorporated + self-serve form | Incorporated (Product Terms) | Incorporated | Incorporated |
| Transfer basis | EU SCCs | SCCs in Service Terms | SCCs / adequacy | SCCs / adequacy | **verify** | SCCs (only non-EEA customers) | SCCs / adequacy |
| Default retention of prompts | 30 days | **Sonnet/Haiku 5.5 class only:** nothing retained in any mode; Fable-class requires 30-day retention + AWS human review | None (no abuse log for non-CVP Sonnet/Haiku) | 30 days | Abuse store, duration **verify** | Stored; days **verify** | Cache ≤24 h; prompt abuse log ≤90 days |
| Zero retention | On request, account team | Self-serve: set retention mode `none` (required for any **other** model class; blocks models that need retention) | Not defined; not needed for these models | Approval required | Approval, managed customers only; ends for new models 2027-01-15 | Request, discretionary, pay-as-you-go only | Not available without a Cloud Master Agreement |
| No training by default | Yes | Yes (**verify** exact clause) | Yes for Google; Claude clause **verify** | Yes | Yes | Default unclear → **verify** | Yes |
| Abuse logging can be switched off | No (law/misuse carve-out) | Nothing stored for these models | Nothing stored for these models | Yes, with approval | Yes, with approval (see 2027 change) | Only via ZDR | Only via Master Agreement |
| Sub-processor list public | Yes | Yes | Yes | Yes | Yes (Service Trust Portal) | Yes | Yes |
| JSON schema output | Yes | Yes | Yes | Yes | Yes | Yes (guarantee not stated) | Yes |
| Somali | **verify** | **verify** | **verify** | **verify** | **verify** | **verify** | Listed as supported |
| Price, 2k in / 1k out (mid model) | ≈ $0.014 | **verify** (≈ $0.015) | ≈ $0.015 | ≈ $0.008 | **verify** | ≈ $0.004 | ≈ $0.013 |

**Route 2 fail-closed note (DPIA R-21).** The Bedrock cells hold only under two conditions the proxy must enforce: pin the model IDs to the zero-retention class (`eu.anthropic.claude-sonnet-5-5`, `eu.anthropic.claude-haiku-5-5`) and set the account/project data-retention mode to `none`, so that any other model class (for example a Fable-class model that requires `aws_review`) is rejected by Bedrock instead of silently retaining letter text.

---

## 1. Anthropic Claude API, direct (api.anthropic.com)

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **No EU/EEA option exists.** https://platform.claude.com/docs/en/manage-claude/data-residency — `inference_geo` accepts only `"global"` ("Inference may run in any available geography") and `"us"` ("Inference runs only in US-based infrastructure"). "Current limitations: Inference geo: Only `us` and `global` are available. Workspace geo: Only `us` is currently available." The marketing page https://claude.com/regional-compliance says European data residency is "Included" only through "AWS Bedrock" and "GCP Vertex" (Microsoft Foundry "Coming soon"), i.e. routes 2 and 3 below. |
| Data stays in region? | https://privacy.claude.com/en/articles/7996890 — by default "we may route customer traffic to select countries in the US, Europe, Asia and Australia" and "data is stored in the US." No EU-only pin is offered. |
| DPA available and how? | https://www.anthropic.com/legal/commercial-terms — Section C: data "will be processed in accordance with the Anthropic Data Processing Addendum ... incorporated into these Terms by reference." No signature needed. Preamble: "Anthropic" means "Anthropic Ireland, Limited if Customer resides in the European Economic Area"; Section M.7: Irish law and courts for EEA customers. https://www.anthropic.com/legal/data-processing-addendum — "incorporated into and forms part of the Anthropic Commercial Terms of Service". **EEA coverage:** the Commercial Terms name the EEA explicitly; the DPA text itself says "EU Member State" / GDPR and does not use the word EEA. |
| SCCs / adequacy basis | DPA clause I.1: "SCCs Module Two (controller to processor)" and/or Module Three "are hereby incorporated by reference"; Schedule 3 adds the UK Addendum and a Swiss Addendum. EU–US Data Privacy Framework is not mentioned. |
| Default retention of prompts/outputs | https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-personal-data — "we automatically delete inputs and outputs on our backend within 30 days of receipt or generation", except under a ZDR agreement, and "We retain inputs and outputs for up to 2 years" for content flagged by automated trust-and-safety systems, with classification scores "for up to 7 years". https://platform.claude.com/docs/en/manage-claude/api-and-data-retention — "Conversation content (your prompts and Claude's outputs) is not retained by default. The exception is Covered Models, which require 30-day retention." (The two pages describe the standard 30-day policy and the ZDR arrangement differently; read both before relying on either.) |
| Zero data retention option? | Same page — "Under a Legacy ZDR arrangement, Anthropic does not store customer prompts or responses at rest after the API response is returned, except where needed to comply with law or combat misuse." Obtained from Anthropic, not self-serve: "ZDR is enabled for each organization. Your Anthropic account team must enable it for each new organization." FAQ: "On the Claude API, contact the Anthropic sales team." Covered Models (Claude Fable 5/5.1/5.2, Mythos 5/5.1/5.2) "require 30-day data retention and are not available under Legacy ZDR unless expressly authorized by Anthropic." Opus, Sonnet and Haiku 5.5 are not Covered Models. |
| Training on API data by default? | https://www.anthropic.com/legal/commercial-terms — Section B: "Anthropic may not train models on Customer Content from Services." Retention page: "Retained data is never used for model training without your express permission." |
| Abuse-monitoring logging; can it be disabled? | Privacy article 7996866: automated trust-and-safety classifiers run; flagged inputs/outputs retained up to 2 years. Under ZDR the carve-out "except where needed to comply with law or combat misuse" remains; the sub-processor list (below) names Sift, Arkose, hCaptcha, Persona, Yoti for "Fraud and abuse detection". Cannot be fully switched off. |
| Sub-processors list published? | https://trust.anthropic.com/subprocessors — public, 22 entries; cloud infrastructure "Google Cloud Platform, Amazon Web Services, Microsoft Azure — Worldwide"; most others "United States". DPA clause C.3: notice before a new sub-processor; object "within fifteen (15) days ... or Customer is deemed to consent". |
| Structured output / JSON schema | https://platform.claude.com/docs/en/build-with-claude/structured-outputs — `output_config.format` with `type: "json_schema"`; "Structured outputs guarantee schema-compliant responses"; parse only when `stop_reason` is `end_turn`. ZDR-eligible (qualified): "Your prompts and Claude's outputs are not stored. Only the JSON schema is cached, for up to 24 hours since last use." Incompatible with citations. |
| Somali capability | **verify.** https://platform.claude.com/docs/en/build-with-claude/multilingual-support — Global-MMLU table lists 15 languages (Arabic 99.6 % of English on Fable 5.2, Swahili 99.2 %, Yoruba 98.5 %); Somali, Norwegian and Tigrinya are not in the table. "Even in languages with fewer digital resources, Claude maintains meaningful capabilities." No Somali figure anywhere. |
| Pricing (2k in / 1k out), read 2026-12-20 | https://platform.claude.com/docs/en/about-claude/pricing — Haiku 5.5 $0.10 / $0.50 per MTok → **≈ $0.0007**; Sonnet 5.5 $2 / $10 → **≈ $0.014**; Opus 5.5 $4 / $20 → **≈ $0.028**. `inference_geo: "us"` adds a 1.1× multiplier; there is no EU multiplier because there is no EU option. Claude 4.7+ tokenizers produce "approximately 30% more tokens for the same text" than Sonnet 4.6 and earlier. |
| Notes / risks | **Fails guardrail 2 today:** no EU/EEA inference pin, storage in the US, US sub-processors. Keep on the list only because Anthropic's own page says Europe is served through Bedrock and Vertex (routes 2 and 3) and an `eu` inference geo could appear. Anthropic's trust centre lists ISO 27001:2022, ISO/IEC 42001:2023 and SOC 2 Type 2 (https://trust.anthropic.com/) — relevant to V9 for routes 2 and 3 as well, since the model developer is the same. |

---

## 2. Anthropic Claude via Amazon Bedrock, EU geographic inference profile

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **Yes.** https://docs.aws.amazon.com/bedrock/latest/userguide/model-card-anthropic-claude-sonnet-5-5.md and ...-haiku-5-5.md — Geo inference IDs `eu.anthropic.claude-sonnet-5-5` and `eu.anthropic.claude-haiku-5-5`. From source Region eu-north-1 (Stockholm) or eu-central-1 (Frankfurt) the destination Regions are "eu-central-1 (Frankfurt), eu-north-1 (Stockholm), eu-south-1 (Milan), eu-south-2 (Spain), eu-west-1 (Ireland), eu-west-3 (Paris)" — all EU. From eu-central-2 (Zurich) the list adds Zurich (Switzerland, not EU/EEA); from eu-west-2 (London) it adds London (UK). "In-Region inference on the bedrock-runtime endpoint with the bare model ID is available only in eu-west-2 (London)" — i.e. the only single-Region option is in the UK. **EEA coverage:** AWS's EU geography is defined by AWS Regions, not by customer location; a Norwegian account can call from Stockholm. No AWS Region exists in Norway. |
| Data stays in region? | https://docs.aws.amazon.com/bedrock/latest/userguide/geographic-cross-region-inference.html — "Cross-Region inference requests to an inference profile tied to a geography (such as US, EU, and APAC) stay within that geography." "To the extent we store data for abuse detection, your input prompts and output results will be stored in the destination region." https://docs.aws.amazon.com/bedrock/latest/userguide/inference-profiles-support.html — "if an inference profile is tied to a geography (such as US, EU, or APAC), its destination Region list will never change", and: "Don't rely on the geographic prefix in an inference profile ID alone to determine where requests can be routed" — call `GetInferenceProfile` from the chosen source Region. https://docs.aws.amazon.com/bedrock/latest/userguide/data-protection.html — model providers "don't have access to Amazon Bedrock logs or to customer prompts and completions." |
| DPA available and how? | https://aws.amazon.com/service-terms/ — Section 1.14: the AWS DPA is incorporated "when you use AWS Services to process Customer Data (as defined in the DPA)"; no signature. https://aws.amazon.com/compliance/gdpr-center/ — "The few customers that have signed an AWS DPA can continue to rely on that AWS DPA". **EEA coverage:** the GDPR Center speaks of transferring "customer data from the EEA to non-EEA countries", so EEA customers are addressed. **Who is the processor:** AWS. https://platform.claude.com/docs/en/manage-claude/api-and-data-retention — "On Claude Models on Google Cloud (Google managed) and Amazon Bedrock, the cloud provider is the data processor." The Anthropic Commercial Terms still apply to the model (https://aws.amazon.com/legal/bedrock/third-party-models/: "Anthropic Services on Amazon Bedrock are sold by Anthropic"). |
| SCCs / adequacy basis | GDPR Center: "The AWS Service Terms include the SCCs adopted by the European Commission (EC) in June 2021" and "the SCCs will apply automatically whenever an AWS customer uses AWS services" to transfer data to third countries. Service Terms 1.14.3: SCCs apply "when: (i) the GDPR applies to your use of the AWS Services to process Customer Data". UK GDPR Addendum "applies automatically". |
| Default retention of prompts/outputs | https://docs.aws.amazon.com/bedrock/latest/userguide/data-retention.html — "Claude models released before Claude Fable 5 don't require data retention." A model whose `allowed_modes` includes `none` (the page's example is Claude Opus 4.8) "permits none, so Amazon Bedrock doesn't retain its data whatever mode you set." Only Claude Fable 5 / 5.1 / 5.2 "require human review" and 30-day retention within AWS. Service Terms 50.12.2: for certain models "Amazon Bedrock stores Service inputs and outputs for up to 30 days (unless otherwise required by law)" solely for abuse detection. https://docs.aws.amazon.com/bedrock/latest/userguide/model-invocation-logging.html — "Model invocation logging is disabled by default" and writes only to the customer's own S3/CloudWatch in the same Region. |
| Zero data retention option? | Same data-retention page — **self-serve**: set the account or project data-retention mode to `none` with `PutAccountDataRetention` / `PUT /v1/data_retention`. "none — Zero data retention. Amazon Bedrock doesn't write your inputs or outputs to durable storage or share them with the model provider, except as the AWS Service Terms describe for content that automated systems flag as potential child sexual abuse material (CSAM)." Mode `none` blocks models that require retention (the Fable class), which is the desired fail-safe. An SCP example on the page enforces `none` organisation-wide. |
| Training on API data by default? | https://docs.aws.amazon.com/bedrock/latest/userguide/abuse-detection.html — "Retained inputs and outputs are stored and processed by AWS and are not shared with third-party model providers." Data-retention page: "Amazon Bedrock doesn't share your content with model providers under any mode." Service Terms Section 50.3 (AI content used for service improvement) does not list Amazon Bedrock. Anthropic Commercial Terms Section B (which apply to the model): "Anthropic may not train models on Customer Content from Services." **verify** — AWS's explicit "not used to train Amazon or third-party models" sentence for Bedrock was not found in the portions of the Service Terms read; locate it (Service Terms §50.12 or the Bedrock FAQ) and quote it before signing. |
| Abuse-monitoring logging; can it be disabled? | abuse-detection.html — "Amazon Bedrock may use automated abuse detection mechanisms"; "Amazon Bedrock uses a zero operator access (ZOA) data security model, subject to the model-specific abuse and CSAM detection"; model-specific storage applies only to OpenAI models and to Claude Fable 5/5.1/5.2 ("Classifier-flagged traffic will be subject to potential human review performed by AWS"). For Sonnet 5.5 and Haiku 5.5 nothing is stored; the detection itself cannot be turned off, but with mode `none` it has nothing to store. CSAM detection applies to "image inputs or outputs" (Brevhjelp sends text only). |
| Sub-processors list published? | https://aws.amazon.com/compliance/sub-processors/ — public, "last updated October 30, 2026"; "AWS will update this page at least 30 days before engaging a new sub-processor"; email subscription available. Which entities apply "depends on the AWS Region selected". |
| Structured output / JSON schema | https://docs.aws.amazon.com/bedrock/latest/userguide/structured-output.html — "ensures model responses conform to user-defined JSON schemas"; for Claude use `output_config.format` (InvokeModel) or `outputConfig.textFormat` (Converse); "every object in your schema must explicitly set additionalProperties to false"; max 12 optional properties; first compile up to ~90 s, cached 24 h. Both model cards list "Structured outputs — Yes". |
| Somali capability | **verify.** Same model as route 1; AWS model cards publish no language list. |
| Pricing (2k in / 1k out), read 2026-12-20 | **verify.** https://aws.amazon.com/bedrock/pricing/ — the Anthropic on-demand table did not render in the fetched text (only an example at $0.008 / $0.024 per 1k tokens for an unnamed Claude model in Oregon). Order of magnitude from two official statements: https://platform.claude.com/docs/en/about-claude/pricing — on Bedrock "Regional and multi-region endpoints include a 10 percent premium over global endpoints"; https://docs.aws.amazon.com/bedrock/latest/userguide/cross-region-inference.html — geographic profiles are "Standard pricing", global "Approximately 10% savings". Expect roughly the Vertex regional figures in route 3 (Sonnet 5.5 ≈ $0.015, Haiku 5.5 ≈ $0.0008 per request). Model cards: Haiku 5.5 has a higher "Long Context" rate above 100k input tokens (not relevant at 2k). |
| Notes / risks | Strongest documented EU pin and the only route where zero retention is a self-serve setting rather than an approval. Watch: (a) the London-only in-Region note means true single-Region EU inference is not available; the EU geo profile is a six-Region EU set; (b) choose Stockholm or Frankfurt as source Region so Zurich and London are not in the destination list; (c) never move to a Fable-class model on this route — it requires `aws_review` (AWS human review, 30-day retention); (d) application-level failover must not include a non-EU profile; (e) Anthropic's DPA/sub-processor list is not what governs here — AWS's is. |

---

## 3. Anthropic Claude via Google Cloud Vertex AI (Google managed), `eu` multi-region

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **Yes, multi-region only.** https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/data-residency — for Claude Haiku 5.5, Sonnet 5.5 and Opus 5.5 "Only the EU multi-region column is checked"; no single European region (not Belgium, Netherlands or Finland). https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/locations — ten European regions exist on the platform (London, Belgium, Netherlands, Zürich, Frankfurt, Finland, Warsaw, Milan, Madrid, Paris) but "Endpoints don't guarantee data residency or in-region ML processing"; the data-residency page is authoritative. **EEA coverage:** "The European Union multi-region (eu) endpoint strictly covers data residency within EU member states." Norway is not a processing location; processing happens inside the EU, which satisfies guardrail 2 but means no Norwegian region. |
| Data stays in region? | data-residency page — "Checkmarks in the following tables indicate the geographic boundary where ML processing occurs"; data "remains at rest in that location". Global endpoint: requests "may be processed in any Google Cloud location around the world" and global endpoints "don't provide regional isolation or data residency guarantees". https://docs.cloud.google.com/vertex-ai/generative-ai/docs/data-governance — "When you use the global endpoint, requests and their cached data can be served from any region." |
| DPA available and how? | https://cloud.google.com/terms/data-processing-addendum — the Cloud Data Processing Addendum "is incorporated into the Agreement(s) ... between Google and Customer"; effective on "the date on which Customer accepted, or the parties otherwise agreed to, this Addendum". No signature step described. **Who is the processor:** Google (Anthropic retention page: "the cloud provider is the data processor"). **EEA coverage:** the Addendum defines Adequate Country for EU GDPR data as "the European Economic Area, or a country or territory recognized as ensuring adequate protection under the EU GDPR". |
| SCCs / adequacy basis | Same page — Google's SCCs (Controller-to-Processor at cloud.google.com/terms/sccs/eu-c2p) or an "Alternative Transfer Solution"; "European Data Protection Law does not require SCCs or an Alternative Transfer Solution in order for Customer Personal Data to be processed in or transferred to an Adequate Country." |
| Default retention of prompts/outputs | data-governance page — Google-managed Claude Opus, Sonnet and Haiku *without* the Cyber Verification Program "are not subject to 30-day abuse-monitoring logging and need no ZDR enrollment." Claude Fable / Mythos and any CVP-enabled Claude: "Google Cloud logs prompts and responses for these models by default. This data is retained for up to 30 days to conduct safety and abuse monitoring." Request-response logging "is disabled by default." https://docs.cloud.google.com/vertex-ai/generative-ai/docs/partner-models/claude/use-claude — "Anthropic recommends that you enable 30-day logging of your prompt and completion activity" (optional, customer-controlled). **verify** whether the 24-hour prompt cache described for "Google's published Gemini models" also applies to partner models, and if so disable it with the documented project-level call. |
| Zero data retention option? | data-governance page — "Google doesn't define ZDR for these models." For Sonnet/Haiku 5.5 without CVP no enrollment is needed because nothing is logged; for Fable/Mythos "you must explicitly enroll your Google Cloud project in Anthropic's Enterprise Frontier Safeguards (EFS) program"; "Existing ZDR approvals for the direct Anthropic API don't apply to the Gemini platform." |
| Training on API data by default? | data-governance page — "Google won't use your data to train or fine-tune any AI/ML models without your prior permission or instruction." The page states that partner models are not covered by the Google-model commitments section; Anthropic Commercial Terms Section B applies to the model. **verify** which document contains the no-training commitment for Claude on Vertex (Google Cloud partner-model terms or Anthropic's terms) and quote it. |
| Abuse-monitoring logging; can it be disabled? | https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/abuse-monitoring — "Advanced AI" logging (prompts and responses, up to 30 days, "Authorized Google employees may assess the flagged prompts") covers "Google-managed Claude Mythos and Claude Fable, plus Opus 4.7+, Sonnet 5+, and Haiku 5.5+ when Cyber Verification Program enablement is set. Other Claude usage is out of scope." So Sonnet 5.5 / Haiku 5.5 without CVP: no abuse logging. For Advanced AI models "As required by Anthropic, you must enable sharing this data with Anthropic." |
| Sub-processors list published? | https://cloud.google.com/terms/subprocessors — public with archive. DPA: Google "will, at least 30 days before the New Subprocessor starts processing any Customer Data, notify Customer"; Customer "may, within 90 days after being notified ... object by immediately terminating the applicable Agreement". |
| Structured output / JSON schema | https://platform.claude.com/docs/en/build-with-claude/structured-outputs — supported platforms include "Claude Models on Google Cloud (Google managed): stable". (Google's own Claude page does not document it; the Anthropic Messages format applies.) |
| Somali capability | **verify.** Same model as route 1; Google's Gemini language list (route 7) does not cover partner models. |
| Pricing (2k in / 1k out), read 2026-12-20 | https://cloud.google.com/model-garden/partner-models/pricing — regional/multi-region: Haiku 5.5 $0.11 / $0.55 → **≈ $0.0008**; Sonnet 5.5 $2.20 / $11.00 → **≈ $0.015**; Opus 5.5 $4.40 / $22.00 → **≈ $0.031**. Global is 10 % lower ($2.00 / $10.00 for Sonnet 5.5) but offers no residency. Haiku 5.5 tier change at 100k input tokens. |
| Notes / risks | Second-strongest EU pin, with pricing published. Weaknesses: Google explicitly declines to "define ZDR" for Claude, so there is no positive statement of zero retention to quote in a Privacy Promise — only the absence of abuse logging for these models; the caching question is open; no single-region option; CVP must stay off; Fable-class models would trigger 30-day logging and Anthropic data sharing. Google's own Claude page is thin on residency, so the DPIA must cite the data-residency and data-governance pages, not the model page. |

---

## 4. OpenAI API, European data residency (`eu.api.openai.com`)

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **Yes.** https://developers.openai.com/api/docs/guides/data-residency — region "Europe (EEA + Switzerland)" at `eu.api.openai.com`, with storage and processing. The project's region is fixed at creation. **EEA coverage:** the region is named "EEA + Switzerland", so an EEA customer is explicitly in scope. No specific country or data centre is named. |
| Data stays in region? | Same page — "If the region supports regional processing, inference for your Customer Content also runs in that region." Carve-out: "OpenAI may also process and temporarily store Customer Content outside of the Region to deliver the services" where regional processing is unsupported. Regional processing in Europe is listed for a limited model set (e.g. GPT-6.3 Astra, GPT-6.1 Terra, GPT-6 Luna). System data, including the "structured output schema", is outside data residency. https://openai.com/policies/sub-processor-list/ — for `eu.api.openai.com` "TLS termination and HTTPS decryption occur within the selected processing region" via Cloudflare Regional Services. |
| DPA available and how? | https://openai.com/policies/data-processing-addendum/ — "incorporated into" the Services Agreement; agreed by "clicking 'I agree,' accepting the Order Form, or using the Services"; a self-serve "Execute Data Processing Agreement" link is provided. For a customer in the EEA or Switzerland the DPA is "entered into with OpenAI Ireland Ltd." https://openai.com/enterprise-privacy/ — "able to execute a Data Processing Addendum (DPA) with customers". |
| SCCs / adequacy basis | DPA Section 4.1: transfers of "EEA and Swiss Data" under "agreements containing SCCs that ensure appropriate safeguards" or "an adequacy decision issued by the European Commission under Article 45 GDPR"; Section 4.2 UK Addendum. EU–US DPF not mentioned. |
| Default retention of prompts/outputs | https://developers.openai.com/api/docs/guides/your-data — "By default, abuse monitoring logs are generated for all API feature usage and retained for up to 30 days". enterprise-privacy: "may securely retain API inputs and outputs for up to 30 days". The `store` parameter "doesn't change abuse monitoring retention." |
| Zero data retention option? | your-data page — "Eligible customers may have their customer content excluded from these abuse monitoring logs"; "these controls are subject to prior approval by OpenAI and acceptance of additional requirements"; "Get in touch with our sales team". ZDR-eligible endpoints include chat completions and responses. Two separate approvals are therefore needed: EU residency eligibility ("Contact sales to discuss your data residency needs and become eligible") and ZDR. |
| Training on API data by default? | your-data page — "data sent to the OpenAI API is not used to train or improve OpenAI models" unless explicitly opted in. enterprise-privacy: same. |
| Abuse-monitoring logging; can it be disabled? | your-data page — 30-day abuse monitoring logs by default. "Modified Abuse Monitoring excludes customer content (other than image and file inputs in rare cases) from abuse monitoring logs across all API endpoints", subject to the same approval. |
| Sub-processors list published? | https://openai.com/policies/sub-processor-list/ — public, "Last updated: December 15, 2026". Cloud infrastructure for the API: Microsoft (locations include Norway, Sweden, Ireland, Netherlands, US ...), CoreWeave (Norway, Spain, Sweden, UK, US), Oracle, Google Cloud (incl. Norway, Finland), AWS (US), Cerebras (US, Canada). Several US tooling vendors are marked "excludes where Zero Data Retention is used". Notification by sign-up form. |
| Structured output / JSON schema | https://developers.openai.com/api/docs/guides/structured-outputs — `text.format` with `type: "json_schema"`, `strict: true`; "constrains completed, non-refusal model output to your supplied JSON Schema"; handle the `refusal` field. Data-residency page: Structured Outputs eligible for storage and processing in the US and Europe, but the schema is system data. |
| Somali capability | **verify.** No official language list was found on developers.openai.com or openai.com. |
| Pricing (2k in / 1k out), read 2026-12-20 | https://developers.openai.com/api/docs/pricing — gpt-6-luna $0.10 / $0.50 → **≈ $0.0007**; gpt-6.1-terra $1.00 / $5.00 → **≈ $0.007**; gpt-6.2-sol $2.00 / $10.00 → **≈ $0.014**. "Regional processing (data residency) adds 10% for models released on or after March 5, 2026" → Terra ≈ $0.0077 in the EU. |
| Notes / risks | Good EEA wording and self-serve DPA, but two sales-gated approvals (EU residency eligibility and ZDR) stand between a solo founder and guardrail 2, and the "temporarily store Customer Content outside of the Region" carve-out must be read against the exact model list on the day of signing. Only some models process in Europe; a model change could silently move processing to the US. |

---

## 5. Azure OpenAI (Foundry Models sold by Azure), EU Data Zone or EU region

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **Yes.** https://learn.microsoft.com/en-us/azure/ai-foundry/openai/how-to/deployment-types — "Data Zone Standard" processes "only within the Microsoft-specified data zone (US, EU, or Asia Pacific)"; "European Union: The service processes data within the Azure EU Data Boundary." Regional "Standard" deployments exist for a smaller model set; https://learn.microsoft.com/en-us/azure/ai-foundry/openai/concepts/models lists Sweden Central as the European Standard region for gpt-4.1, gpt-4o and gpt-5. **EEA coverage:** https://learn.microsoft.com/en-us/privacy/eudb/eu-data-boundary-learn — "The EU Data Boundary consists of the countries in the European Union (EU) and the European Free Trade Association (EFTA)", EFTA being "Liechtenstein, Iceland, Norway, and Switzerland"; Norway is a listed datacenter country. The only provider whose region definition names Norway. |
| Data stays in region? | https://learn.microsoft.com/en-us/legal/cognitive-services/openai/data-privacy — "For any deployment type labeled as 'DataZone,' prompts and responses may be processed in any geography within the specified data zone"; data at rest "including the abuse monitoring data store ... is stored in the customer-designated geography." For Standard: "processed within the customer-specified geography ... but may be processed between regions within the geography". Note the Data Zone includes Switzerland (EFTA, not EEA). |
| DPA available and how? | https://www.microsoft.com/licensing/docs/view/Microsoft-Products-and-Services-Data-Protection-Addendum-DPA — "When you subscribe to a Product under the terms of the Product Terms site, the data processing and security terms are defined in Microsoft Online Services Data Protection Addendum (DPA)." https://www.microsoft.com/licensing/terms/product/PrivacyandSecurityTerms/all — the DPA "shall prevail" over conflicting terms; "Foundry Models sold by Azure" is an Azure Core Service. data-privacy page: "the service is subject to the DPA". Incorporated for all subscribers; no signature. |
| SCCs / adequacy basis | **verify.** The DPA landing page and Product Terms pages read on 2026-12-20 did not expose the SCC clause text (the DPA is a downloadable document). The EU Data Boundary commitment is documented, but the transfer mechanism for the "limited circumstances" of transfer outside the boundary must be read in the DPA itself. |
| Default retention of prompts/outputs | data-privacy page — "The models are stateless: no prompts or completions are stored in the model." Abuse monitoring: "a sample of customer's prompts and completions may be selected for review"; "The abuse monitoring data store where prompts and completions are stored for human review" sits in the customer's geography. **verify** the retention period of that store (the pages read on 2026-12-20 do not state a number of days). |
| Zero data retention option? | https://learn.microsoft.com/en-us/legal/cognitive-services/openai/limited-access — "modified abuse monitoring ... available only to customers and partners managed by a Microsoft account team or under an eligible program", via a registration form. data-privacy page: if approved, "the data storage and human review process described above is not performed." **Change announced:** "For models first made available on or after January 15, 2027, Modified Abuse Monitoring will no longer be available." Verification: resource JSON shows `"ContentLogging": "false"` when storage is off. |
| Training on API data by default? | data-privacy page — prompts and completions "are NOT used to train any generative AI foundation models", "are NOT available to OpenAI or other providers of Models sold by Azure". |
| Abuse-monitoring logging; can it be disabled? | https://learn.microsoft.com/en-us/azure/ai-foundry/openai/concepts/abuse-monitoring — content classification, pattern capture, automated review by default, "human eyes-on review might be introduced"; "For Models sold by Azure deployed in the European Economic Area, the authorized Microsoft employees are located in the European Economic Area." Disabled only via modified abuse monitoring (above). |
| Sub-processors list published? | https://www.microsoft.com/en-us/trust-center/privacy/data-access — the Microsoft Online Services Subprocessor List "identifies subprocessors authorized to subprocess customer or personal data"; Microsoft "publishes the names of any new subprocessors for its online services at least six months in advance"; published on the Service Trust Portal (document download, not a plain web page). |
| Structured output / JSON schema | https://learn.microsoft.com/en-us/azure/ai-foundry/openai/how-to/structured-outputs — `response_format` `json_schema` with `strict: true` (Chat Completions) or `text.format` (Responses); supported on gpt-5.x and gpt-4.1 families; "All fields must be required"; `additionalProperties: false`. |
| Somali capability | **verify.** No official language list. |
| Pricing (2k in / 1k out), read 2026-12-20 | **verify.** https://azure.microsoft.com/en-us/pricing/details/cognitive-services/openai-service/ rendered every per-token field as a placeholder ("$-") in the fetched text; prices depend on the region and currency selectors. Data Zone prices are listed separately from Global. |
| Notes / risks | Best EEA definition (Norway named) and EEA-located reviewers, but zero retention depends on an approval that is "only" for account-managed customers and is being withdrawn for new models from 2027-01-15. For a small developer this likely means human-reviewable abuse storage stays on. Pricing unknown. Microsoft is the processor; OpenAI has no access. |

---

## 6. Mistral AI, La Plateforme, EU regional endpoint (`api.eu.mistral.ai`)

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **Yes, and EU by default.** https://help.mistral.ai/en/articles/347629-where-do-you-store-my-data-or-my-organization-s-data — "By default, your data is hosted in the European Union." https://docs.mistral.ai/inference/regional-inference — EU endpoint `api.eu.mistral.ai`, "Multiple data centers in EU and EFTA countries"; US endpoint `api.us.mistral.ai`; global `api.mistral.ai` makes no location commitment. https://trust.mistral.ai/subprocessors — infrastructure: Microsoft "Sweden, Norway", Google "Netherlands, Belgium", Mistral Compute "France", Scaleway "France", CoreWeave "EEA". **EEA coverage:** "EU and EFTA countries" for inference; Norway is a named infrastructure location. The DPA uses "European Economic Area (EEA)" in §1(h). |
| Data stays in region? | regional-inference page — inference runs in the chosen region, but regional inference "does not make the Mistral control plane regional" (account, keys, billing, usage analytics) and "does not provide regional storage for all control-plane data." Help article 347629: data "can be temporarily transferred outside of the European Union" to listed sub-processors, with "adequate safeguards in compliance with Article 46 of the GDPR"; enterprise customers can switch off some features that move data outside the EU. |
| DPA available and how? | https://legal.mistral.ai/terms/data-processing-addendum — §1(a): "The DPA is hereby incorporated to the Agreement by reference." Party: "Mistral AI, a French limited joint-stock corporation, incorporated in Paris". https://legal.mistral.ai/terms/commercial-terms-of-service — §14.10: French law and Paris courts for customers outside the Americas and APAC. No US parent company. |
| SCCs / adequacy basis | DPA §1(i), §8: SCCs per Implementing Decision 2021/914; §8.2 Module 4 applies only to customers in a "Restricted Country" (outside the EEA without adequacy). For a Norwegian controller no transfer clause is needed between controller and processor; onward transfers to non-EU sub-processors rest on Article 46 safeguards (help article 347629). |
| Default retention of prompts/outputs | DPA §2.3: abuse monitoring applies "except ... when zero data retention has been activated", so inputs/outputs are retained for abuse monitoring by default. **verify the number of days**: the official pages read on 2026-12-20 (help article 347628 "How long do you store my data?", the DPA, the Commercial Terms, the privacy-data-controls doc) do not state a figure for API inputs/outputs; help article 156207 returned 404. |
| Zero data retention option? | https://help.mistral.ai/en/articles/347612-can-i-activate-zero-data-retention-zdr and https://docs.mistral.ai/admin/monitor-comply/zero-data-retention — "available only with pay-as-you-go and only for stateless API calls"; request through the Help Center "with sufficient detail of your legitimate reasons"; Mistral will "at our discretion, approve or deny it"; when enabled "your API inputs and outputs are not retained on our systems beyond what is required to return the response"; covers `/v1/chat/completions`, `/v1/responses`, embeddings, moderations, OCR; excludes agents, batch, files, Labs/Preview models. |
| Training on API data by default? | Commercial Terms §4.2: Mistral will not train on Customer Data or Outputs except in listed cases, including where the customer has "not opted-out of training on a Mistral AI Product set to opt-in by default"; §4.3: Labs and Preview models may be trained on regardless. https://help.mistral.ai/en/articles/455207-can-i-opt-out-of-my-input-or-output-data-being-used-for-training — opt-out toggle in Admin panel → Privacy → "Anonymous improvement data"; "Vibe Enterprise customers are opted out of training by default". https://docs.mistral.ai/admin/monitor-comply/privacy-data-controls — "ZDR and training opt-out are separate controls." **verify** the default state of the API toggle for a pay-as-you-go organisation (the pages describe how to disable it but do not state the default). |
| Abuse-monitoring logging; can it be disabled? | DPA §2.3 (abuse monitoring unless ZDR). No separate abuse-monitoring opt-out is documented; ZDR is the mechanism. |
| Sub-processors list published? | https://trust.mistral.ai/subprocessors — public, 26 entries; includes US-located Stripe, Twilio, Brave Search, Black Forest Labs. DPA §7.2: "reasonable notice"; objection "within ten (10) days" or "deemed approved". |
| Structured output / JSON schema | https://docs.mistral.ai/inference/conversations/structured-output/custom — `response_format: { type: "json_schema", json_schema: { schema, name, strict: true } }`; SDK `chat.parse`. The page says the schema is prepended to the system prompt and recommends iterating on prompts; it does not state a hard adherence guarantee. |
| Somali capability | **verify.** https://docs.mistral.ai/resources/languages — lists Norwegian and Arabic among ~40 languages; Somali and Tigrinya are not listed; "they can also perform well in additional languages not listed here." |
| Pricing (2k in / 1k out), read 2026-12-20 | https://docs.mistral.ai/inference/pricing — Mistral Small 4 $0.15 / $0.60 → **≈ $0.0009**; Mistral Large 4 $0.70 / $2.10 → **≈ $0.0035**; Magistral Medium $2 / $5 → ≈ $0.009. "Regional inference (+10%)": regional-inference page confirms 1.1× on input, output and cache tokens → Large 4 ≈ $0.004 in the EU. |
| Notes / risks | Only EU-headquartered option: no US parent, French law, EU hosting by default, and the cheapest. But three contract points are soft: retention period not stated, ZDR is discretionary and pay-as-you-go-only, and the training default for the API is not stated in writing. Control plane is not regional. Somali not listed. Structured-output guarantee weaker than routes 1–5. Open-weight models of the same family can also be run by other EU hosts, which would widen the hosting choice if Mistral's quality in Somali proves adequate. |

---

## 7. Google Gemini via Vertex AI, `eu` multi-region

Distinct from route 3: same platform, Google's own model, different retention and language facts.

| Column | Finding |
|---|---|
| EU/EEA processing region available? | **Yes.** https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/data-residency — current Gemini Flash/Pro models have the EU multi-region checkmark; Gemini 3.5 Flash additionally Germany (europe-west3) and the UK; Gemini 2.5 Flash (128k) also France. **EEA coverage:** as route 3, "strictly covers data residency within EU member states"; no Norwegian region. |
| Data stays in region? | As route 3 (same pages). |
| DPA available and how? | As route 3: Cloud Data Processing Addendum, incorporated; Google is processor and model developer (no third party). |
| SCCs / adequacy basis | As route 3. |
| Default retention of prompts/outputs | https://docs.cloud.google.com/vertex-ai/generative-ai/docs/data-governance — "By default, Google's published Gemini models cache Customer Data to reduce latency"; in-memory and durable cache each "deleted no later than 24 hours after it's written"; a documented project-level call "disables both in-memory caching and durable caching, and no cached data is retained"; durable cache "stays within the selected location". Request-response logging "disabled by default." Interactions API `store` defaults to `true` (set false). https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/abuse-monitoring — standard Google models: "Google may log customer prompts solely for the purpose of examining whether a violation of the AUP or Prohibited Use Policy has occurred", "stored securely for up to 90 days"; Google Frontier Models: prompts and responses "stored securely inside the customer's environment for up to 30 days". |
| Zero data retention option? | data-governance page — ZDR for Google models is achieved by disabling caching, leaving request-response logging off, `store=false`, and not using Grounding with Google Search ("no way to disable the storage" of grounding data). The abuse-monitoring prompt log is exempted only by contract: "Only customers whose use of Google Cloud is governed by the Google Cloud Terms of Service" are subject to it; customers with a Google Cloud Master Agreement "are exempt from prompt logging by default". A self-serve account is on the online Terms, so the 90-day prompt log applies. |
| Training on API data by default? | data-governance page — "Google won't use your data to train or fine-tune any AI/ML models without your prior permission or instruction." |
| Abuse-monitoring logging; can it be disabled? | abuse-monitoring page — prompts logged up to 90 days (standard) or prompts and responses 30 days (Frontier); "Authorized employees may assess flagged prompts". Disabled only under a Cloud Master Agreement; "Customers are not charged for this logging." |
| Sub-processors list published? | As route 3. |
| Structured output / JSON schema | https://docs.cloud.google.com/vertex-ai/generative-ai/docs/multimodal/control-generated-output — `response_schema` + `response_mime_type: application/json`; "requests must include both a response_schema and response_mime_type" for guaranteed valid JSON; unsupported schema fields are ignored; supported across Gemini 2.5–4 families. |
| Somali capability | **Listed.** https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/models — the Gemini "Language support" list includes "Somali (so)", "Norwegian (no)" and "Arabic (ar)"; Tigrinya is not listed. The only provider in this comparison that names Somali officially. Listing is not a quality measure; Phase 4 evals still decide. |
| Pricing (2k in / 1k out), read 2026-12-20 | https://cloud.google.com/vertex-ai/generative-ai/pricing — Gemini 3.5 Flash $1.50 / $9.00 global → **≈ $0.012**; non-global +10 % ($1.65 input) → ≈ $0.013; Gemini 3.1 Pro $2.00 / $12.00 → ≈ $0.016; Gemini 3.5 Flash-Lite $0.30 / $2.50 → ≈ $0.003. Non-global premium applies to GA Gemini 3+ models from 2026-07-01. |
| Notes / risks | The language-support listing is a real differentiator for a Somali-first product, and the EU pin, DPA and no-training commitments are documented. The blocker is V5/V6: on the online Terms, prompts are logged for abuse monitoring for up to 90 days with possible human review, and the exemption is contractual (Master Agreement), not a setting. Confirm whether a given Gemini model counts as "Frontier" (30 days, customer environment) or "standard" (90 days). Grounding tools must stay off. |

---

## 8. What must be verified before signing (shortlisted routes)

Each item names the DPIA row it closes. The privacy-reviewer will not pass a
comparison that asserts these without a quoted source, so the verification is a
written note with URL and quote, added to this file.

### Route 2 — Claude on Amazon Bedrock, EU geographic profile
1. **V1** Call `GetInferenceProfile` for `eu.anthropic.claude-sonnet-5-5` and `eu.anthropic.claude-haiku-5-5` from the chosen source Region (Stockholm or Frankfurt) and record the destination Region list; confirm it contains no Zurich or London entry.
2. **V4** Find and quote the AWS sentence that Bedrock content is not used to train Amazon or third-party models (Service Terms §50.12 or Bedrock FAQ).
3. **V5** Set the account data-retention mode to `none` in the chosen Region and read back `allowed_modes` for both models; confirm `none` is present.
4. **V3/V8** Confirm which entity contracts with a Norwegian sole proprietorship / AS (AWS EMEA SARL) and that the AWS DPA attaches; confirm Anthropic's Commercial Terms are accepted via the Marketplace subscription and what they add (no training, Anthropic Ireland).
5. **V9** Pull SOC 2 / ISO 27001 for AWS (AWS Artifact) and note Anthropic's certificates from trust.anthropic.com.
6. **Pricing** Read the Anthropic table on aws.amazon.com/bedrock/pricing with the EU Region selected; note the geo-profile price.
7. **Product** Somali eval set run on Sonnet 5.5 and Haiku 5.5 via the EU profile (evals/README.md).

### Route 3 — Claude on Vertex AI, `eu` multi-region
1. **V1** Re-read the data-residency table on signing day; confirm Sonnet 5.5 / Haiku 5.5 still carry the EU multi-region checkmark and that CVP is off on the project.
2. **V5** Determine whether the 24-hour cache applies to partner models; if yes, run the documented caching-disable call and verify.
3. **V4** Quote the no-training commitment that covers Claude on Vertex (Google partner-model terms or Anthropic terms).
4. **V5/V6** Decide and document that the optional "30-day logging" Anthropic recommends is **not** enabled.
5. **V3** Confirm the Cloud DPA attaches to a self-serve billing account and which Google entity (Google Cloud EMEA Ltd) contracts.
6. **Pricing** Confirm multi-region prices on the partner-models pricing page.
7. **Product** Somali eval as above.

### Route 6 — Mistral La Plateforme, EU endpoint
1. **V5** Obtain in writing the retention period for API inputs/outputs when ZDR is not active, and the retention of "API call logs".
2. **V5** Submit the ZDR request and obtain approval **before** build; record that Mistral may revoke it.
3. **V4** Obtain in writing the default state of the training toggle for a pay-as-you-go API organisation, then set it off and screenshot the Admin › Privacy setting.
4. **V1/V7** Ask which EU/EFTA data centres serve `api.eu.mistral.ai` for the chosen models, and which control-plane data leaves the EU.
5. **V2** Map which sub-processors touch request content (not billing/support) and their locations.
6. **Structured output** Test schema adherence on the eval set; the docs do not promise strict conformance.
7. **Product** Somali eval; Mistral's language list omits Somali.

### Cross-cutting (all routes)
- **V7** Ask each provider where incident-response or support staff who could read request content are located, and under what approval.
- **V10** Proxy host region and log retention (separate decision, EU/EEA host).
- **V11** Founder/legal: transfer impact assessment for any US-parented processor (routes 2, 3, 4, 5, 7) even when processing is pinned to the EU.
- **Copy** Only after V5 is closed can the Privacy Promise sentence be finalised (privacy review F2 / S1).

---

## 9. Recommendation (ranking only; the founder decides)

Ranked against Brevhjelp's constraints in order of weight: EU/EEA processing
(V1), signed/incorporated DPA (V3), zero retention of letter text (V5/V6),
no training (V4), structured JSON output. Somali quality is a product criterion
assessed in Phase 4 evals and, per the DPIA, must not outweigh V1–V7.

**1. Anthropic Claude via Amazon Bedrock, EU geographic profile (route 2).**
The only route where zero retention is a self-serve setting (`none`) backed by a
documented statement that these models retain nothing regardless of mode, where
the EU destination list is published per source Region and declared immutable,
where the model provider is documented as having no access to prompts, and where
the DPA and SCCs attach automatically. Structured outputs are supported. Costs:
Bedrock pricing must still be read (expect ~$0.015 per letter on Sonnet 5.5,
~$0.0008 on Haiku 5.5), the single-Region option is London (UK), and Fable-class
models must be excluded because they require AWS human review.

**2. Anthropic Claude via Google Vertex AI, `eu` multi-region (route 3).**
Same model, EU-member-state processing, no abuse logging for non-CVP Sonnet and
Haiku, Cloud DPA incorporated, prices published. Ranked below Bedrock because
Google states it does not "define ZDR" for Claude (no positive zero-retention
clause to quote), the cache question is open, and there is no single-region
option. A good second source for failover *within the EU*.

**3. Mistral La Plateforme, EU endpoint (route 6).**
The only EU-headquartered provider, EU hosting by default, no US parent, the
lowest price, and a DPA incorporated under French law. Ranked third because the
three facts a Privacy Promise depends on (retention days, ZDR approval, training
default) are not stated in the pages read and must be obtained in writing; ZDR is
discretionary; structured output adherence is not guaranteed; Somali is not on
the language list.

**Not shortlisted, with the reason.**
- Route 7, Gemini on Vertex: the only provider that lists Somali, but on
  self-serve terms prompts are logged for abuse monitoring for up to 90 days with
  possible human review, and the exemption requires a Cloud Master Agreement.
  Fails V5 for a small developer today.
- Route 4, OpenAI EU: EEA wording and self-serve DPA are good, but EU residency
  and ZDR are both sales-gated approvals, and the residency page allows
  processing "outside of the Region" for some models.
- Route 5, Azure OpenAI EU: best EEA definition (Norway named, EEA reviewers),
  but turning off abuse storage requires an account-managed customer and is being
  withdrawn for new models from 2027-01-15; pricing could not be read.
- Route 1, Claude API direct: no EU/EEA inference option; storage in the US.
  Fails guardrail 2 as it stands.

**What would change the ranking.**
- Anthropic adds `inference_geo: "eu"` (or an EU workspace geo) to the direct
  API with Legacy ZDR: route 1 would move to first or second, since it removes
  the cloud-provider layer.
- Phase 4 evals show Claude or Mistral Somali output is not acceptable while
  Gemini's is: route 7 rises, **but only if** a contract exempting abuse logging
  can be obtained; otherwise the product would need a different design (for
  example, a two-model pipeline with Gemini only on already-redacted, non-
  letter text), which is a founder decision.
- Mistral confirms in writing a short default retention, grants ZDR and documents
  an off-by-default training setting: route 6 moves to second, possibly first on
  the "no US parent" argument (V11).
- Bedrock pricing turns out materially above the Vertex regional price, or AWS
  changes the retention requirement for the Sonnet/Haiku class: routes 2 and 3
  swap.
- Microsoft's post-2027 "updated approach to data retention" turns out to offer
  zero retention without account management: route 5 becomes a contender because
  of its Norway-inclusive EU Data Boundary.

---

## 10. Legal questions attached (for docs/dpia-draft.md section 10)

Added to the founder/legal list in docs/dpia-draft.md section 10 as questions 18 and 19:

18. **Click-through DPA versus "signed DPA" (guardrail 2).** Every route in this comparison provides its DPA by incorporation into online terms (Anthropic Section C; AWS Service Terms 1.14; Google Cloud DPA; OpenAI click-through with an optional execute form; Microsoft Product Terms; Mistral DPA §1(a)). None requires a wet or e-signature for a customer of Brevhjelp's size. Does an incorporated, click-accepted DPA satisfy guardrail 2's "signed DPA", or must CLAUDE.md be reworded to "DPA in force (incorporated or signed)"? Recommendation to legal: accept incorporation and keep a dated copy of the accepted terms as the evidence (V3).

19. **Transfer impact assessment for US-parented processors even with EU-pinned processing.** Routes 2, 3, 4, 5 and 7 pin processing to the EU/EEA but the processor is a US-parented company (Amazon, Google, OpenAI, Microsoft). Processing location does not by itself remove the Chapter V question of potential access from outside the EU/EEA (support, engineering, lawful-access requests). Legal to decide whether a transfer impact assessment is required for the chosen route and what it must cover (sub-processor locations in V2, staff access in V7, the provider's transparency commitments). Route 6 (Mistral, French parent) would still need the assessment for its US-located sub-processors (Stripe, Twilio, Brave Search).

---

## 11. Tally of "verify" cells

Counting every table cell in sections 1–7 that contains the word **verify**
(cells that cite a fact but flag one point also count):

| Route | verify cells |
|---|---|
| 1 Claude API direct | 1 (Somali) |
| 2 Claude on Bedrock EU | 3 (training clause, Somali, pricing) |
| 3 Claude on Vertex EU | 3 (cache applicability, training clause, Somali) |
| 4 OpenAI API EU | 1 (Somali) |
| 5 Azure OpenAI EU | 4 (SCCs, abuse-store retention period, Somali, pricing) |
| 6 Mistral EU | 3 (retention days, training default, Somali) |
| 7 Gemini on Vertex EU | 0 |
| **Total** | **15** |

Sources were read once each on 2026-12-20; several pages are long and
JavaScript-rendered (AWS and Azure pricing in particular), which is why those
cells are **verify** rather than a number.
