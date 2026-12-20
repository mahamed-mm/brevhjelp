# Machine-translation APIs for Brevhjelp

**Document date: 2026-12-20.** Every URL below was opened and read on 2026-12-20.
Only the providers' own pages were used (documentation, legal, trust, region and
pricing pages). No blog posts, no third-party summaries, no memory. Nothing
about the project was sent anywhere; this is public research only.

**Status: input to Gate 4 (Phase 4, AI pipeline). The founder decides. This
document ranks for scenario A; it does not choose for scenario B.**

**Why this document exists.** `evals/README.md` (section on scoring
`summary_so`) asks for a machine-translated "literal baseline" of each
Norwegian summary so the founder can see what translated Norwegian sounds like
before scoring the LLM's Somali, and for a back-translation to spot meaning
drift. That is scenario A below. A separate, later question is whether an MT
API should produce `summary_so` in production (scenario B).

**Guardrails that apply** (CLAUDE.md): 2 (EU/EEA processing, signed DPA, no
training on user data, no logging of letter text on our side), 5 (low
confidence → safe fallback), 7 (AI disclosure). Norway is in the EEA, not the
EU, so "EU/EEA" is written throughout; for each provider the question is whether
processing stays inside the EU (which satisfies guardrail 2 for a Norwegian
controller) and whether the contract wording covers an EEA customer.

**Cell convention.** Every cell is a cited fact (URL, then the clause or
sentence paraphrased, with short quotes where wording matters) or the literal
word `verify` in bold. A cell can be a cited fact *plus* a bold `verify` on
one point; those count as verify cells in the tally at the end. The bold word
appears only inside the per-provider table cells so the count is unambiguous.

**Scope of the MT request.** One short text per call: `summary_nb_easy`
(roughly 300–800 characters) translated nb→so, or `summary_so` translated
so→en. No documents, no batch, no stored glossaries unless stated.

---

## 0. At a glance

| | Somali `so` listed? | nb→so / so→nb / so→en / en→so | EU/EEA pin | Default retention of text | Training on customer text by default | Price per 1M chars (USD unless noted) | Custom terms |
|---|---|---|---|---|---|---|---|
| Google Cloud Translation Basic (v2) | Yes (NMT) | all four | **No** (global only) | in-memory only | No | $20 (first 500k/month free) | none |
| Google Cloud Translation Advanced (v3) | Yes (NMT; LLM "experimental") | all four | Yes: `translate-eu.googleapis.com` + EU location | in-memory only | No | $20 NMT; $10 in + $10 out LLM | glossary (us-central1 question open) |
| Microsoft Azure AI Translator | Yes, labelled "Somali (Arabic)" `so` | all four | Yes: `api-eur…` → France Central / West Europe | none ("No Trace") | No | $10 (official page renders "$-") | dynamic dictionary, English must be one side |
| Amazon Translate | Yes | all four | Region endpoint (Stockholm, Frankfurt…) **but** content may be stored outside region unless opted out | may store "to provide and maintain" and to improve | **Yes** unless AWS Organizations opt-out | $15 (2M/month free for 12 months) | custom terminology |
| DeepL API | **Not found** (33-language list, no `so`) | none of the four | not stated for text | temporary, deleted after use (Pro) | No (Pro); Yes (Free) | not retrievable | glossary, formality (no Somali) |
| Apple Translation framework (iOS 18) | Not in Apple's published lists | nb↔en only (if framework list = system list) | n/a: on device | n/a: on device | n/a | free | none |

DeepL and Apple drop out for anything involving Somali. Three real candidates
remain: Google Advanced, Azure, Amazon.

---

## 1. Google Cloud Translation API (v2 Basic and v3 Advanced)

| Criterion | Finding |
|---|---|
| Somali supported (Latin-script `so`)? | **Yes, NMT.** https://docs.cloud.google.com/translate/docs/languages — the NMT table lists "Somali `so`". The Translation LLM table lists Somali only under "⚠️ Experimental support"; Norwegian Bokmål `nb` and Norwegian `no` have official LLM support. **Code quirk:** the NMT table lists only Norwegian `no`, not `nb`; for NMT requests send `no` as the source. The page does not name a script for Somali; Google's single `so` entry has no "(Arabic)" label, so Latin output is expected, and the first eval call should confirm it. |
| Directions nb→so, so→nb, so→en, en→so | **All four.** Same page, stated for both model lists: "Translations from any language to any language in this list are supported." Custom (AutoML) models exist only for pairs with English and do not include Somali. |
| EU/EEA processing region and how pinned | **Advanced only.** https://docs.cloud.google.com/translate/docs/advanced/endpoints — three hostnames: `translate.googleapis.com` (global, default), `translate-eu.googleapis.com`, `translate-us.googleapis.com`. Pinning = hostname plus a `LOCATION` path segment inside the same continent (`/v3/projects/PROJECT/locations/europe-west1:translateText`): "You must pick a region inside the continental boundary of the regional endpoint." With a multi-regional endpoint "your data at-rest and machine learning processing stays within … the continental boundaries of the EU or US." Limitations: "You can use only the pre-trained NMT model"; "Features that are not GA (still in Preview) are not supported"; resources created through one endpoint are invisible to the other. **Basic (v2):** https://docs.cloud.google.com/translate/data-usage — for Basic, for Advanced on the global endpoint and for AutoML, "data cannot be configured to remain in a specific region for processing." https://docs.cloud.google.com/translate/docs/basic/translating-text — Basic uses `translation.googleapis.com/language/translate/v2`, no location segment. **Contract backing:** https://cloud.google.com/terms/service-terms section 16 "AI/ML Data Location": for services listed at https://cloud.google.com/terms/data-residency the customer may configure "(a) store Customer Data at rest and (b) perform machine learning processing of Customer Data by the Service, in each case in a specific Multi-Region, and Google will perform (a) and (b) only in that Multi-Region"; the data-residency page lists "Cloud Translation" under AI/ML Data Location with no footnote. EEA coverage: EU multi-region means EU member states; no Norwegian location. **verify** — whether the Translation LLM model (`general/translation-llm`) can be called through `translate-eu` at all (endpoints page says only the pre-trained NMT model; https://docs.cloud.google.com/translate/docs/advanced/translate-text-advance names the LLM model but states no location restriction) and whether LLM-based translation carries the Vertex-style abuse-monitoring logging that the data-usage page does not mention. For Brevhjelp this matters little: NMT is the model that lists Somali without the "experimental" flag. |
| DPA availability | https://cloud.google.com/terms/data-processing-addendum — the Cloud Data Processing Addendum "is incorporated into the Agreement(s) … between Google and Customer"; "Google is a processor and Customer is a controller or processor"; Google processes Customer Data only "to provide, secure, and monitor the Services". Effective from "the date on which Customer accepted" it (online acceptance; the page does not describe the click-through). GDPR defined as EU GDPR or UK GDPR; "Adequate Country" includes "the European Economic Area", so EEA customers are addressed. Applies to Basic and Advanced alike. |
| Default logging / retention of submitted text; no-log option | https://docs.cloud.google.com/translate/data-usage — text "is held briefly in-memory in order to perform the translation and return the results to you"; "Google does not use any of your content for any purpose except to provide you with the Cloud Translation API service." No retention period and no request-log statement on the page; there is no separate no-log switch because none is described as needed. Glossaries, by contrast, "are encrypted and stored securely on Google Cloud" (customer-created resources, not letter text). |
| Training on customer data by default | **No.** Same page: "Google does not use the content you send to train and improve our Google Translation features." |
| Pricing per 1M characters (read 2026-12-20) | https://cloud.google.com/translate/pricing — Basic and Advanced NMT text: first 500,000 characters per month free (a $10 credit, shared between editions), then **$20.00 per 1,000,000 characters** ($18 / $16 with 1- and 3-year consumption commitments). Translation LLM text: **$10.00 per 1M input + $10.00 per 1M output characters**. Adaptive translation $25 / 1M in and out. Glossary creation is not charged ("does not charge for other requests such as glossary creation"); no separate per-character glossary surcharge is listed. Currency USD. |
| Formality / glossary support | **No formality parameter.** **Glossary: Advanced only.** https://docs.cloud.google.com/translate/docs/advanced/glossary — "unidirectional glossaries" (one source→target pair, TSV/CSV/TMX) or "equivalent term sets" (CSV, header row of language codes). "Translation LLM, NMT, and customized NMT models can be called in combination with glossary." Basic has no glossaries (basic/translating-text page: use Advanced "for other advanced features like document translation or glossaries"). **verify** — the glossary page's code comments say "Glossaries must be hosted in `us-central1`" (one Node sample also names `global`), while the endpoints page says resources are endpoint-specific; whether a glossary can be created and used through `translate-eu.googleapis.com` with an EU location is not stated anywhere read. Until confirmed, assume **no glossary on the EU endpoint**. |
| Quality notes for Somali | **verify** — nothing published beyond the Translation LLM "Experimental support" flag for `so`; no BLEU/COMET or human-evaluation figures found on Google's pages. |
| Request limits and manual use | https://docs.cloud.google.com/translate/quotas — Advanced: "the maximum number of code points for a single request is 30K"; Basic: 100K bytes per request; 6,000,000 characters per project per minute default. Manual call: REST with a `gcloud` access token (REST examples on translate-text-advance page); needs a Cloud project with the API enabled. |

---

## 2. Microsoft Azure AI Translator (Text translation v3, NMT)

| Criterion | Finding |
|---|---|
| Somali supported (Latin-script `so`)? | **Listed, with a script question.** https://learn.microsoft.com/en-us/azure/ai-services/translator/language-support — row "Somali (Arabic) \| `so`": ✔ Cloud text and document translation, ✔ containers, ✗ Custom Translator, ✔ auto-detection, ✗ dictionary, ✗ LLM translation. The scanned-PDF table on the same page lists plain "Somali \| `so`". Norwegian Bokmål `nb` and English `en` have every column. **verify** — the "(Arabic)" label contradicts the standard Latin orthography of Somali; one test call must confirm that `to=so` returns Latin-script Somali before Azure is used for anything. |
| Directions nb→so, so→nb, so→en, en→so | **All four.** Same page: "Cloud translation is available in all languages for the `Translate` operation of Text translation and for Document translation." |
| EU/EEA processing region and how pinned | https://learn.microsoft.com/en-us/azure/ai-services/translator/region-support — NMT endpoints: global `api.cognitive.microsofttranslator.com` → "Closest available datacenter. If a datacenter failure occurs, the request might be processed outside the originating geography"; **"Europe, except Switzerland: `api-eur.cognitive.microsofttranslator.com` → France Central or West Europe"**; Switzerland via a resource-specific endpoint. Pinning = use the `api-eur` hostname; with a regional resource also send `Ocp-Apim-Subscription-Region` (https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/reference/v3/reference). "A resource location and a request processing location aren't always the same." Norway East is not a processing location; processing happens in France or the Netherlands (EU). LLM-based translation (Foundry resource, data-zone/regional deployments) is a different product and out of scope here. |
| DPA availability | https://learn.microsoft.com/en-us/compliance/regulatory/gdpr — Microsoft "processes Customer Data to provide the Online Services in accordance with the controller's documented instructions, as specified in the Product Terms and Products and Services Data Protection Addendum (DPA)"; "Microsoft proactively provides these commitments to all Volume Licensing customers as part of their agreements"; "Microsoft's GDPR Terms reflect the commitments required of processors in Article 28." DPA index: https://www.microsoft.com/licensing/docs/view/Microsoft-Products-and-Services-Data-Protection-Addendum-DPA (current English version dated November 2026). **verify** — that the DPA applies identically to a pay-as-you-go Microsoft Customer Agreement subscription (the only wording read says "Volume Licensing customers"). |
| Default logging / retention of submitted text; no-log option | **None by default.** https://learn.microsoft.com/en-us/azure/foundry/responsible-ai/translator/data-privacy-security — "Text translation processes customer data at REST and doesn't store customer data." https://www.microsoft.com/en-us/translator/business/notrace/ — submitted text is "not written to persistent storage"; "There will be no record of the submitted text or voice, or any portion thereof, in any Microsoft data center." No switch needed. Exceptions named on the No Trace page are the free consumer products (Translator apps, Bing, Edge), not the Azure API. Document translation (not used) stores temporarily and hard-deletes. |
| Training on customer data by default | **No.** No Trace page: "The audio and text will not be used for training purposes either." Custom Translator training data is used only to build the customer's own model. |
| Pricing per 1M characters (read 2026-12-20) | https://azure.microsoft.com/en-us/pricing/details/translator/ (and the older `/cognitive-services/translator/` URL) renders every price as "$-" in the fetched text; only "2 million characters of any combination of standard translation and custom translation training free per month" (F0) and the "max. $300/training" cap are visible. Two Microsoft Learn pages state the list price: https://learn.microsoft.com/en-us/samples/azure/azure-quickstart-templates/cognitive-services-translate/ — S1 "$10 per million chars of standard translation"; https://learn.microsoft.com/en-us/azure/ai-services/speech-service/speech-translation — "The translation list price is $10 per million characters." Currency USD. **verify** — read the live pricing page in a browser; the Learn pages are not the price list. |
| Formality / glossary support | **No formality parameter.** **Dynamic dictionary only, and not for nb→so.** https://learn.microsoft.com/en-us/azure/ai-services/translator/text-translation/how-to/use-dynamic-dictionary — inline markup `<mstrans:dictionary translation="…">phrase</mstrans:dictionary>`, "safe only for compound nouns like proper names and product names"; requirement: "The `From` and `To` languages must include English and another supported language." So custom terms (NAV, vedtak) can be forced only on en→so or so→en, not on nb→so. Custom Translator (trained models) does not list Somali. |
| Quality notes for Somali | **verify** — nothing published; the language-support page is a yes/no matrix. |
| Request limits and manual use | https://learn.microsoft.com/en-us/azure/ai-services/translator/service-limits — 50,000 characters per request across all target languages; F0 2 million characters per hour, S1 40 million per hour; typical response for text under 100 characters "150 milliseconds to 300 milliseconds"; maximum latency 15 seconds. Manual call: curl with `Ocp-Apim-Subscription-Key` (+ region header) against `api-eur`; needs an Azure subscription and a Translator resource. |

---

## 3. Amazon Translate

| Criterion | Finding |
|---|---|
| Somali supported (Latin-script `so`)? | **Yes.** https://docs.aws.amazon.com/translate/latest/dg/what-is-languages.html — "Somali \| so"; "Norwegian (Bokmål) \| no"; "English \| en". Codes are ISO 639-1; no script qualifier on Somali, so Latin output is expected and the first eval call should confirm it. Note the Norwegian code is `no`, not `nb`. |
| Directions nb→so, so→nb, so→en, en→so | **All four.** Same page: "Amazon Translate supports text translation between the languages listed in the following table." (Only *real-time document* translation is restricted to pairs with English; plain text is not.) |
| EU/EEA processing region and how pinned | https://docs.aws.amazon.com/general/latest/gr/translate-service.html — regional endpoints include Europe (Frankfurt) `translate.eu-central-1.amazonaws.com`, Europe (Ireland) `eu-west-1`, Europe (Paris) `eu-west-3`, Europe (Stockholm) `translate.eu-north-1.amazonaws.com` (and London, UK). Pinning = call the regional endpoint. **However**, pinning alone is not enough: https://aws.amazon.com/translate/faqs/ — content is "encrypted and stored at rest in the AWS region where you are using Amazon Translate" but "Some portion of content processed by Amazon Translate may be stored in another AWS region" for improvement and development; https://aws.amazon.com/service-terms/ section 50.3 — "we may store such AI Content in an AWS region outside of the AWS region where you are using such AI Service" for those purposes, unless you opt out. So EU residency holds only **after** the AI-services opt-out (next rows). No AWS Region in Norway; Stockholm is the nearest EU Region. |
| DPA availability | https://aws.amazon.com/service-terms/ section 1.14.1 — the Service Terms "incorporate the AWS Data Processing Addendum" which applies "when you use AWS Services to process Customer Data"; no signature step. https://aws.amazon.com/compliance/gdpr-center/ — SCCs "will apply automatically whenever an AWS customer uses AWS services to transfer customer data" to third countries; the UK and Swiss addenda also apply automatically. EEA customers are addressed (the page speaks of transfers "from the EEA"). |
| Default logging / retention of submitted text; no-log option | **Stores by default; partial opt-out.** FAQ: Amazon Translate "may store and use text inputs processed by the service solely to provide and maintain the service" and stored content may be used "to improve and develop the quality of Amazon Translate". https://docs.aws.amazon.com/translate/latest/dg/what-is-limits.html — "To continuously improve the quality of its analysis models, Amazon Translate might store your data"; "You can request that we delete your data and that future data associated with your account isn't stored by contacting AWS Support." Opt-out: https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_ai-opt-out.html — "You can opt out of use of your content for service improvement by using the AWS Organizations opt-out policy"; opting out "deletes all of the associated historical content"; Amazon Translate is on the supported list (https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_ai-opt-out_all.html). The policy is set from an AWS Organizations management account ("Member accounts cannot update the policy"), so a standalone account must first create an Organization. https://docs.aws.amazon.com/translate/latest/dg/data-protection.html adds the generic warning that "Any data that you enter into Amazon Translate … might get picked up for inclusion in diagnostic logs." **verify** — whether, after the opt-out, any letter text is still retained under the FAQ's "solely to provide and maintain the service" clause, and for how long; AWS Support's deletion route is the only documented remedy. |
| Training on customer data by default | **Yes, by default.** Service Terms 50.3: AWS "may use and store AI Content" processed by Amazon Translate "to develop and improve" the service and its underlying technologies, and non-personal AI Content to improve AWS's broader ML/AI; opt out "by configuring an AI services opt-out policy using AWS Organizations." FAQ: "You always retain ownership of your content, and we will only use your content with your consent." For Brevhjelp the opt-out is a precondition, not an option. |
| Pricing per 1M characters (read 2026-12-20) | https://aws.amazon.com/translate/pricing/ — Standard real-time text translation **$15.00 per million characters**; batch $15.00; Active Custom Translation $60.00. Free tier: "2 million characters per month for 12 months" for standard text (ACT: 500,000 characters per month for 2 months); unused free usage does not roll over. One price shown; no EU-specific rate on the page. Currency symbol "$" (USD). |
| Formality / glossary support | **Formality: not for Somali or Norwegian.** https://docs.aws.amazon.com/translate/latest/dg/customizing-translations-formality.html — target languages: nl, fr, fr-CA, de, hi, it, ja, ko, pt-PT, es, es-MX only; unsupported targets ignore the setting. **Custom terminology: yes.** https://docs.aws.amazon.com/translate/latest/dg/how-custom-terminology.html — upload a terminology file, choose it per request; "When Amazon Translate finds a match between source text and the terminology file, it uses the translation from the terminology file", but "Amazon Translate doesn't guarantee that it will use the target term for every translation." Quotas (what-is-limits page): 20 MB per file, 100 files per account per Region, 30 target languages per file, 200 bytes per term, 1 file per request. **verify** — the pages read state no language restriction, but whether `so` is accepted as a terminology target language was not confirmed on the file-creation page. |
| Quality notes for Somali | **verify** — nothing published. |
| Request limits and manual use | what-is-limits page — real-time "Maximum input text 10,000 bytes" (UTF-8). Manual call: the formality page documents a console "Real-time translation page" with "Additional settings"; i.e. paste text, pick languages, read result, no code. Also `aws translate translate-text` CLI. |

---

## 4. DeepL API

| Criterion | Finding |
|---|---|
| Somali supported (Latin-script `so`)? | **Not found.** https://developers.deepl.com/api-reference/languages — the `GET /v2/languages` response example lists 33 languages: AR, BG, CS, DA, DE, EL, EN, ES, ET, FI, FR, HE, HU, ID, IT, JA, KO, LT, LV, **NB Norwegian**, NL, PL, PT, RO, RU, SK, SL, SV, TH, TR, UK, VI, ZH. No SO. https://www.deepl.com/en/press-release/deepl-translator-adds-korean-and-norwegian-bokml (31 January 2023) — Norwegian (bokmål) added, "brings the total number of supported languages to 31"; Somali not mentioned. The resources page https://developers.deepl.com/docs/resources/supported-languages renders an empty table and points to `GET /v3/languages` (needs an API key); the support article returned HTTP 403. **verify** — confirm absence via `GET /v3/languages` with a free key. Expected answer: not supported. |
| Directions nb→so, so→nb, so→en, en→so | **None of the four** without Somali. nb↔en available (NB and EN both listed). |
| EU/EEA processing region and how pinned | **Not pinnable; location not stated for text.** https://www.deepl.com/en/pro-license — contracting party "DeepL SE, Maarweg 165, 50825 Cologne, Germany"; section 3.1.3: "DeepL has the right to determine the location of data processing." https://www.deepl.com/en/privacy — *documents* are "processed on our infrastructure in the EEA"; the policy "does not explicitly state the server location for text translation"; sub-processors named include Microsoft and AWS. **verify** — whether API text translation is processed only in the EU/EEA. |
| DPA availability | pro-license section 8.1.5: DeepL's Data Processing Agreement is "available for download in the DeepL Trust Centre" and forms part of the Agreement when it is concluded; privacy policy: a DPA can be requested at privacy@deepl.com. The page https://www.deepl.com/en/pro-data-processing-agreement returned HTTP 404 (moved to the Trust Centre). Section 8.3.11: "If Customer uses DeepL API Developer [the free tier], Customer shall not process any personal data with the API." |
| Default logging / retention of submitted text; no-log option | https://www.deepl.com/en/privacy section 4 (Pro, incl. API Pro): texts "will not be permanently stored and will only be kept temporarily" to produce the result; afterwards "all submitted texts or documents and their translations or improvements will be deleted". https://www.deepl.com/en/pro-api: DeepL "temporarily stores both original content and processed results only as technically needed". Free tier (section 3): processed "for a limited period of time" and used for training. No separate no-log switch; the paid tier is the no-log mode. |
| Training on customer data by default | **Pro/API paid: No** — "your texts will not be used to improve the quality of our services" (privacy §4); pro-api page: "never used to train DeepL's AI models". **Free: Yes** — content processed "to train and improve our neural networks and algorithms" (privacy §3). |
| Pricing per 1M characters (read 2026-12-20) | **verify** — not retrievable from an official page today: https://www.deepl.com/en/pricing and https://www.deepl.com/en/pro#api show only per-user Translator plans (Individual €7.49, Team €24.99, Business €49.99 per month, billed annually; Free 50,000 characters per user per month), the API tab does not render in fetched text, and the support articles on API plans returned HTTP 403. A search-result snippet from deepl.com (not read directly) said API Pro is closed to new purchase and the replacement "Growth" plan is $26.00/month billed annually plus $27.50 per 1,000,000 extra characters; treat as unconfirmed. |
| Formality / glossary support | https://developers.deepl.com/docs/api-reference/translate — `formality` = `default`, `more`, `less`, `prefer_more`, `prefer_less`, "only available for certain target languages" (not listed on the page). `glossary_id` (one) or `glossary_ids` (up to five). https://developers.deepl.com/docs/api-reference/glossaries — "you can create glossaries with any of the languages DeepL supports (with the exception of Thai)"; v3 multilingual glossaries; 10 MiB, 1,000 glossaries per account; NB is a glossary language. None of this reaches Somali. |
| Quality notes for Somali | n/a — language not supported. |
| Request limits and manual use | Web translator UI and curl with `DeepL-Auth-Key`. Irrelevant for Somali. |

---

## 5. Apple Translation framework (on device)

| Criterion | Finding |
|---|---|
| Somali listed? | **No, in every Apple list read.** https://www.apple.com/ios/feature-availability/ — "Translate App" lists 21 languages (Arabic, Dutch, English UK/US, French, German, Hindi, Indonesian, Italian, Japanese, Korean, Mandarin ×2, Polish, Portuguese BR, Russian, Spanish, Thai, Turkish, Ukrainian, Vietnamese); "System-Wide Translation" lists 27, adding Danish, Finnish, Hebrew, Malay, **Norwegian Bokmål**, Swedish. Somali in neither. The framework docs do not publish a list: https://developer.apple.com/tutorials/data/documentation/translation/languageavailability.json — `supportedLanguages` is "a list of translation languages the framework supports", read at runtime; `status(from:to:)` returns `.installed`, `.supported` or `.unsupported`. **verify** — query `LanguageAvailability().supportedLanguages` on an iOS 18 device to confirm the framework list equals the System-Wide list and that `so` is `.unsupported`. |
| Directions | nb↔en plausible (both in the System-Wide list); nothing to or from Somali. |
| Availability and processing location | https://developer.apple.com/tutorials/data/documentation/translation.json — framework availability iOS 17.4 / iPadOS 17.4 / macOS 14.4; `TranslationSession` and `LanguageAvailability` require iOS 18.0 / macOS 15.0 (translationsession.json, languageavailability.json). https://developer.apple.com/tutorials/data/documentation/translation/translationsession.json — "All translations using the TranslationSession class are processed on the user's device. Apple may collect API usage and performance metrics including the app bundle ID and the original and translated language, but this data does not include the original or translated content." Language packs are downloaded on request (`prepareTranslation()` "Asks for permission to download translation languages"). |
| DPA / logging / training / pricing | n/a — no processor, no text leaves the device, no charge. The only data Apple names is usage metrics without content. |
| Formality / glossary | None documented. |
| Relevance | Attractive privacy posture, but useless for the MVP's primary language. Worth re-checking each iOS release: if Somali ever appears in `supportedLanguages`, an on-device nb→so or so→en pass would add no processor to the DPIA. Keep as a watch item, not a plan. |

---

## 6. LLM providers as translators (not researched further)

`docs/provider-comparison.md` already shortlists Claude on Amazon Bedrock (EU
geographic profile) and Claude on Vertex AI (`eu` multi-region) for the main
explanation call, with zero-retention and no-training findings recorded there.
Two observations only:

- **Scenario A:** an LLM is the wrong tool for the *literal baseline*. The point
  of the baseline is to show what un-adapted, sentence-by-sentence translation
  of the Norwegian sounds like; an LLM asked to translate will paraphrase and
  smooth, which is the behaviour being graded. An LLM back-translation
  (so→en) is possible but, if it is the same model that wrote the Somali, it is
  a self-check and weaker evidence. A dedicated NMT engine is the independent
  second opinion.
- **Scenario B:** routing translation through the same EU LLM route that already
  processes the letter would add **no new processor** to the DPIA, which is the
  main cost of an MT API in production. Whether an LLM produces better Somali
  than NMT is exactly what the Phase 4 evals measure; nothing here pre-empts
  that.

---

## 7. Scenario A — evaluation aid only

**What it is.** During evals, for each synthetic letter: (1) translate
`summary_nb_easy` nb→so with an MT API and show it beside the LLM's
`summary_so` as the "literal baseline" that anchors score 1 in the
`evals/README.md` rubric; (2) translate the LLM's `summary_so` so→en with the
MT API and compare with `summary_en` to spot meaning drift. Synthetic letters
only, no personal data, run by hand or by a small script on the founder's
machine. Nothing touches the app or the proxy.

| Question | Assessment |
|---|---|
| Cost | Negligible. Eval volume is on the order of tens of letters × two passes × under 1,000 characters ≈ 10⁴–10⁵ characters per full run. Google: inside the 500,000-character monthly free credit. Azure F0: inside 2,000,000 characters per month. Amazon: inside 2,000,000 characters per month for the first 12 months. Even at list price a full run costs cents ($20, $10, $15 per million characters respectively). |
| Latency | Irrelevant, as stated. All three return sub-second for short text (Azure documents 150–300 ms for under 100 characters). |
| Easiest to call manually | **Amazon Translate** has a documented console page (paste text, choose languages, read output) and needs no code. Google and Azure are curl calls once a project/resource and key exist; Google additionally needs a `gcloud` access token. A ten-line script is enough for any of them and is the better route once more than a handful of letters are involved, because the baseline and back-translation should be saved next to each eval letter. |
| Privacy for evals | No personal data is involved, so guardrail 2 is not triggered, but habits matter: use only `evals/letters/` content, never a real letter, and still pick the EU endpoint where one exists (Google `translate-eu`, Azure `api-eur`, Amazon `eu-north-1`) so the eval setup is the same one scenario B would be judged on. For Amazon, note that eval text is used for service improvement by default unless an Organizations opt-out is set; synthetic text makes that acceptable but it should be a conscious choice. |
| Is back-translation a meaningful signal? | **Yes for some errors, no for others, and it must be read as a flag, not a score.** It is good at catching *omissions* (a sentence or `what_to_do` item missing), *additions* (advice or facts not in the letter), and *hard-fact drift* (wrong date, amount, sender, negation flipped), because those survive a round trip. It is bad at the thing the rubric cares most about, *register and naturalness*: a stiff, translationese Somali summary back-translates to perfectly clean English, so back-translation cannot distinguish a 1 from a 2. It also adds its own noise: Somali is a low-resource language for every engine, so a back-translation error can look like an LLM error (false alarm) or can "repair" an LLM error by guessing the intended meaning (missed alarm). Practical rule: when the back-translation disagrees with `summary_en`, the founder reads the Somali; when they agree, that is weak evidence only. The *literal baseline* is the more valuable half of scenario A, because it gives the founder a concrete worst-acceptable reference for score 1 without having to imagine it. Also: use the NMT model for the baseline, not Google's Translation LLM, since the baseline is supposed to be literal and the LLM path marks Somali "experimental". |

**Known pitfalls for the script.** Google NMT and Amazon want `no`, not `nb`,
as the Norwegian code; Azure wants `nb`. Confirm Latin-script Somali on the
first call for every provider (Azure's row is labelled "Somali (Arabic)").
Save provider, model, endpoint and date with every baseline so later
re-runs are comparable.

---

## 8. Scenario B — production component

**What it would be.** The proxy, after the LLM returns the JSON, sends
`summary_nb_easy` to an MT API and writes the result into `summary_so` instead
of (or as a fallback to) the LLM's own Somali. Variant: a **hybrid** where the
LLM writes `summary_so` and the proxy back-translates it so→en with the MT API,
compares with `summary_en`, and lowers `confidence` / sets `needs_human_help`
when they diverge.

| Question | Assessment |
|---|---|
| A second processor in the DPIA | Unavoidable in both the direct and the hybrid variant. `summary_nb_easy` and `summary_so` are derived from the letter and will routinely contain the sender, amounts, dates, case references and sometimes a name or address (on-device redaction removes fødselsnummer/D-numbers, not everything). That is personal data of the user, so the MT provider becomes a processor: new entry in `docs/dpia-draft.md` (section 9 V1–V5 for the new vendor), its DPA on file, its sub-processor list reviewed, EU/EEA processing evidenced, and the data-flow diagram updated. `privacy-reviewer` can block on this. The hybrid variant sends *more* (the Somali text as well) and so does not reduce the privacy cost; it adds a check, not a saving. |
| EU/EEA pinning and no-log terms per provider | **Google Advanced:** pin with `translate-eu.googleapis.com` + an EU location; in-memory processing, no training; contract backing in Service Terms §16 via the data-residency list. Open points: LLM model and glossaries on the EU endpoint (both are verify cells in section 1). **Azure:** pin with `api-eur…` (France Central / West Europe); strongest no-storage wording ("no record of the submitted text … in any Microsoft data center"); no training. Open points: the Somali script label and the DPA under a pay-as-you-go agreement. **Amazon:** regional endpoint alone does **not** keep content in region; the Organizations AI-services opt-out is mandatory first, and even then the FAQ's "store … solely to provide and maintain the service" clause leaves a retention question open (a verify cell in section 3). Amazon is therefore the weakest fit for guardrail 2 as documented today. |
| Risk of literal bureaucratic translation | High, and it is exactly the failure the evals rubric scores as 1: "Norwegian sentence order, bureaucratic noun chains carried over word for word, a concept word left untranslated with no gloss". NMT translates the sentence it is given; it will not add the gloss ("klagefrist — the last day you can complain") that the pipeline prompt asks the LLM to add, and it has no notion of the register the founder wants. Translating `summary_nb_easy` (already simplified) rather than the letter softens this but does not remove it. Expect MT Somali to score 1 often and 2 rarely; the evals can confirm or refute this cheaply using the scenario A baselines, which *are* the scenario B output. |
| How glossaries could help | They can fix *terms*, not *style*. A unidirectional no→so glossary (Google) or custom terminology file (Amazon) can pin NAV → NAV, Skatteetaten → Skatteetaten, vedtak → a founder-approved Somali rendering, klagefrist → an approved phrase, and keep sender names and acronyms untouched. Azure's dynamic dictionary cannot be used on nb→so at all (English must be one side), so Azure would need an en→so pivot, which is a second machine translation on top of the first. Glossary content is Somali copy and therefore goes through the founder's approval like every other Somali string; `somali-language-reviewer` flags, it never approves. Glossaries do nothing for sentence order, length or tone. |
| Is the hybrid viable? | Technically, yes: one extra so→en call per letter (~600 characters ≈ $0.006–0.012 at list price, ~0.3 s), compare the English back-translation with `summary_en` using a similarity check or a short LLM judgement, and gate `confidence` on the result. The useful part is catching omissions, additions and flipped facts in the Somali, which no other step checks today. The costs are the second processor (above), the false-alarm rate from MT noise on a low-resource language (it would push letters into the "we're not sure" fallback that a human would have passed), and engineering time in the proxy. A cheaper alternative with no new processor is the same LLM route judging its own `summary_so` against `summary_en`; weaker as evidence, zero DPIA cost. Which trade-off is right is the founder's call after the Phase 4 evals show how often the LLM's Somali actually drifts. |
| Plain statement of the privacy implications | Scenario B means a second company, in addition to the LLM provider, receives a summary of every letter a user scans. With Google or Azure, documentation says that text is processed in the EU, not stored and not used for training; with Amazon it says text is stored and used for improvement unless the account opts out, and may leave the region until it does. Whatever the provider, the AI disclosure (guardrail 7) and the privacy text must then name two processors instead of one, and the DPIA must be reopened. None of this is decided here. |

---

## 9. Ranked recommendation for scenario A (evals, synthetic letters only)

1. **Google Cloud Translation Advanced (v3), NMT model, via `translate-eu.googleapis.com`.** Somali is listed under the model that is not flagged experimental; no training and in-memory-only processing are stated on a dedicated data-usage page; the EU pin is a hostname plus a location string; the 500,000-character monthly credit covers every eval run; it is the only candidate whose glossary mechanism could later carry NAV/vedtak terms for nb→so. Cost of entry: a Cloud project, the API enabled, a `gcloud` token. Send `no`, not `nb`, as the source code.
2. **Amazon Translate, `eu-north-1` (Stockholm).** Somali listed; the console "Real-time translation" page is the only no-code route of the three and the fastest way for the founder to look at a handful of baselines today; 2 million free characters per month for a year. Ranked second because content is stored and used for service improvement by default and may leave the region until an AWS Organizations opt-out is in place, which is acceptable for synthetic text but is friction and the wrong habit for a project whose production path must fail closed.
3. **Azure AI Translator, `api-eur.cognitive.microsofttranslator.com`.** Strongest no-storage wording and 2 million free characters per month, but the "Somali (Arabic)" label must be cleared by a test call before any baseline from Azure is trusted, and its dynamic dictionary cannot help nb→so. A good second opinion once that check passes: running two engines on the same summary gives the founder a sense of which "literal" artefacts are engine-specific and which are inherent to translating Norwegian bureaucratic prose into Somali.

Not ranked: **DeepL** (no Somali) and **Apple Translation** (no Somali;
re-check `supportedLanguages` each iOS release).

Suggested first step: produce baselines for the existing `evals/letters/` set
with provider 1, spot-check five with provider 2, and record provider, model
and date beside each baseline. This is an eval artefact, not implementation,
and stays inside Phase 4.

---

## 10. What must be verified before scenario B is even considered

Before any MT provider is proposed as a production processor:

1. **Script.** One test call per candidate confirming Latin-script Somali output (Azure especially).
2. **Quality.** Score MT nb→so output for at least the full eval letter set with the `evals/README.md` rubric; if it does not beat the LLM's `summary_so` on meaning *and* reach the register bar, scenario B is moot and the only live question is the hybrid check.
3. **EU/EEA evidence in contract, not just documentation.** Google: confirm Cloud Translation's listing at cloud.google.com/terms/data-residency covers the NMT text path used, and that the EU multi-region satisfies the DPIA's EEA wording for a Norwegian controller. Azure: confirm the DPA applies under the pay-as-you-go agreement; confirm France Central / West Europe processing is contractual. Amazon: confirm the Organizations opt-out is in place *before* any call, and get a written answer on residual retention under "provide and maintain the service".
4. **No-log in practice.** Google: whether any request logging or caching exists beyond the in-memory statement, and the Translation LLM's status if that model were ever used. Azure: whether the No Trace commitment is contractual for the F0 and S1 tiers. Amazon: see 3.
5. **Glossary on the EU endpoint** (Google) or custom terminology with `so` as target (Amazon); Azure has no nb→so option.
6. **Sub-processor lists** for the chosen provider, and whether any sub-processor is outside the EU/EEA for this service.
7. **DPIA update** (`docs/dpia-draft.md`): new processor entry, data-flow diagram, V1–V5 for the vendor, and `privacy-reviewer` sign-off; AI-disclosure copy and privacy text updated to name two processors; decision recorded in `docs/decisions.md`.
8. **Fallback behaviour.** What the app shows if the MT call fails or times out (presumably the LLM's `summary_so` or the guardrail 5 fallback), so that adding a processor never removes a result the user would otherwise have had.
9. **The 14 verify cells below**, each closed with a quote and a URL.

---

## 11. Verify tally

| Provider | verify cells | Points |
|---|---|---|
| Google Cloud Translation | 3 | Translation LLM on the EU endpoint and its logging; glossaries on the EU endpoint; Somali quality |
| Microsoft Azure AI Translator | 4 | "Somali (Arabic)" script label; DPA under pay-as-you-go agreement; live S1 price; Somali quality |
| Amazon Translate | 3 | residual retention after opt-out; custom terminology with `so`; Somali quality |
| DeepL API | 3 | confirm no Somali via `/v3/languages`; EU/EEA processing for text; API pricing |
| Apple Translation framework | 1 | runtime `supportedLanguages` check |
| **Total** | **14** | |

**STOP.** Founder decision requested: (a) approve provider 1 (Google Advanced,
EU endpoint, NMT) for eval baselines, with Amazon as the no-code fallback;
(b) note whether scenario B should stay on the Phase 4 agenda at all or be
parked until the evals show the LLM's Somali drift rate.
