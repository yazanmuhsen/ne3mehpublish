# Ne3meh — Developer Requirements

Version 2.0 · 2026-11-09 · Consolidated and complete (Modules 2.1–2.16, NFRs)

The single working specification for building Ne3meh: it integrates finalized Modules 2.1–2.5, completes Modules 2.6–2.16, and resolves every open issue. The original FRS (`Ne3meh_FRS_detailed.docx`) is unchanged; earlier module files and change register v1.7 are historical sources, and this document prevails over them.

**How to read.** Part I applies everywhere and is not repeated. Original FRS IDs are kept. **[C]** changed, **[N]** new, **[R]** removed (ID never reused); unmarked = original meaning. `PFR-` new requirement without original parent; `BR-` business rule; `D-` decision (Part IV); `CR-` change entry (Part V). Every requirement row is a mandatory "shall".

## Contents
Part I System-wide (§1–7) · Part II Modules 2.1–2.16 · Part III Non-functional requirements · Part IV Decision log · Part V Traceability and change register · Part VI External validation

---

# Part I — System-wide

## 1. Purpose and principles

Ne3meh is a bilingual (Arabic/English) mobile platform connecting approved businesses (restaurants, supermarkets, hotels) with approved charities so that surplus food and essential goods are donated rather than wasted, and connecting charities with volunteer providers.

| # | Principle |
|---|---|
| P1 | **Donation only.** No prices, sales, discounts or in-app payments. "Sponsored" placements are created by administrators without payment (D-31). |
| P2 | **Closed membership.** Every organization account is approved by an administrator; administrator accounts are created by the system owner outside the app (D-03). |
| P3 | **One account per organization** (D-01). No employees, sub-users, representatives or per-person accounts. |
| P4 | **Drivers are not users.** The two parties arrange transport; a driver appears only as a party's handoff contact and vehicle note (§2.6). |
| P5 | **AI assists, never decides, never invents** (D-09): it extracts items, judges item-type similarity and writes display-only explanations; unclear values stay empty; the backend applies every rule and people confirm. |
| P6 | **Privacy before acceptance.** Contact details, addresses and pins of the other party stay hidden until both parties accept (D-06, D-07). |

## 2. Accounts and permissions

| Category | Organization type | Kind | Registration number + document | Map pin |
|---|---|---|---|---|
| Business | Donator | — | Required | Required |
| Charity | Receiver | — | Required | Required |
| School / University | Volunteer Provider | Institutional | Required | Optional |
| Independent Volunteer (person or group) | Volunteer Provider | Independent | Not required | Optional |

Roles: `ORG` and `ADMIN` only. Account statuses: Pending Approval, Approved, Rejected, Suspended, Deactivated (§2.1).

| Capability | Donator | Receiver | Volunteer Provider | Administrator |
|---|---|---|---|---|
| Offers and AI Drafts (2.2, 2.3) | Own | — | — | Read (not Drafts) |
| Requests (2.4) | — | Own | — | Read |
| Browse Available offers (2.5) | — | Yes | — | — |
| Accept/reject proposals (2.5) | Own offers | Own requests | — | — |
| Messages, arrangement, handoff (2.6, 2.7) | As party | As party | — | Per GR-16 |
| Reviews (2.13) | Rates charities | Rates donors | — | Moderates |
| Volunteer opportunities (2.16) | — | Publishes | Applies | Read |
| Report a donation problem (2.6) | Yes | Yes | — | Resolves |
| Impact statistics (2.10) | Own | Own | — | Platform |

## 3. Architecture

- **Mobile app** (Android and iOS) holds every user and administrator function (D-13). It talks only to the backend.
- **Backend**: one deployable application with modules as code areas (NFR-MAIN-01); the only component that reads the database, calls the AI, sends push and email, and runs scheduled processes; the sole authority for permissions, rules and status changes.
- **AI service**: an external provider chosen by the developers (D-16). It receives only the data listed in §2.3 and §2.5.
- **Background work** uses job rows written in the triggering transaction (`AiExtraction`, `MatchingRun`), picked up by workers after commit, so a crash loses nothing.

- **Scheduled processes** (correctness never depends on their timing, GR-09): every minute — proposal expiry and window end, deferred-pair retry, handoff timers and reminders, push retries; after midnight Asia/Amman — offer, request and placement expiry; every few minutes — stuck extractions; monthly by default — tag reassessment.

## 4. Global rules

| ID | Rule |
|---|---|
| GR-01 | **Status gate.** Only Approved accounts use platform features (SR-01). Pending/Rejected → status screen only (`ACCOUNT_NOT_APPROVED`); Suspended/Deactivated → refused at authentication, session ended. |
| GR-02 | **Check order on every endpoint:** authenticate → role → status gate → organization type (`FORBIDDEN`) → ownership or involvement (`NOT_FOUND`, never 403, so existence is not revealed) → target state (`INVALID_STATUS` with `current_status`). The backend enforces; the app only hides buttons (SR-02). |
| GR-03 | Account status is read at query time, never copied (SR-08), and re-read inside every state-changing transaction. |
| GR-04 | **API contract:** base path `/api/v1`, JSON UTF-8, UUID IDs, ISO-8601 UTC timestamps, dates `YYYY-MM-DD`, times `HH:MM`. Errors: `{"error":{"code","message","fields":[{"field","code"}]}}`; the app shows its own Arabic/English text per code (SR-05). |
| GR-05 | **Time:** all calendar logic uses Asia/Amman and the backend clock; the device clock is never used. Timestamps are stored in UTC. |
| GR-06 | **Atomicity:** an operation that changes several records commits fully or not at all (NFR-REL-04). Lock order: account → offer → request → match → other rows by ascending ID. |
| GR-07 | **After commit:** notifications, matching requests and AI calls start only after the transaction commits; failures are retried and never undo the change. |
| GR-08 | **Repeats and races:** creates carry a `client_request_id` (unique per owner; a repeat returns the existing record); edits carry `expected_version` (stale → `<ENTITY>_CHANGED`); status changes are conditional updates, so exactly one competing action wins; repeats return the current state or `INVALID_STATUS`; no-op edits change nothing. |
| GR-09 | **Effective status:** time-based outcomes (offer/request expiry, proposal expiry, collection-window end, placement end) apply immediately on every read and action; scheduled processes only record them and notify. |
| GR-10 | **Audit:** every status change is logged with from/to status, event, reason, `actor_type` (ADMIN, ORGANIZATION, SYSTEM), `actor_id` (null for SYSTEM) and time (SR-04, NFR-DATA-02). Edit records keep each changed field's old and new value. Every administrator write also writes one `AdminActionLog` row (§2.11). Logs are append-only (NFR-DATA-03). |
| GR-11 | **Retention:** business records and logs are never deleted (SR-03, NFR-DATA-01); only Drafts, discarded extractions, device tokens and finished job rows may be. |
| GR-12 | **Files:** type from content, size checked while receiving, visible only once fully stored and committed; failures keep the previous file (NFR-SEC-06). Documents PDF/JPG/PNG, images JPG/PNG, each ≤ 5 MB. |
| GR-13 | Lists return 20 items per page, newest first unless stated. |
| GR-14 | User-entered text is never translated (SR-06). Free text is trimmed; a required reason is not blank; reasons and notes are ≤ 500 characters unless stated. |
| GR-15 | **Email** is used only for account events and password reset (SR-07). All other notifications are push plus in-app (§2.8). |
| GR-16 | **Privacy:** nothing identifying is sent to the AI (NFR-PRIV-04). Administrators see all records; message threads only with an open report or Under Review (A-05). |

## 5. Shared lists and formats

- **Categories (9, fixed):** Cooked food, Packaged food, Fresh produce, Clothing, Cleaning supplies, Furniture, School supplies, Hygiene products, Other. **Food** = the first three.
- **Units (4, fixed):** kg, pieces, boxes, litres. Any unit may be used with any category. Units are never converted, except pieces/boxes → kg in impact estimates (§2.10). Litres are never converted to kg.
- **Quantity:** greater than 0 and at most 100000; whole numbers for pieces and boxes; up to 2 decimals for kg and litres; stored as exact decimals.
- **Location:** address text (≤ 200 characters) plus a map pin (latitude −90..90, longitude −180..180) (A-01). Offer and request forms are prefilled from the profile; a change applies only to that record.
- **Collection windows:** 1–10 per record; each has a date, start and end time (minute precision) on the same date, with end after start; windows of one record do not overlap (touching is allowed); a new or changed window must not have ended (one in progress is accepted); an unchanged window that has ended is kept.

## 6. Settings and defaults

Administrator-configurable in the in-app **Settings** unless *fixed*; version-checked, logged with old and new values, applied to records created afterwards.

| Setting | Default | Allowed |
|---|---|---|
| Login lockout | 5 failures (*fixed*) → 15 min | 5–60 min |
| Session idle timeout | 30 min (*fixed*, NFR-SEC-04) | — |
| Password-reset link validity | 1 h | 15 min–24 h |
| Match weights Ws/Wq/Wl/Wa/Wu | 30/20/20/15/15 | Whole numbers, total 100 |
| Near / maximum distance | 10 km / 50 km | 1–100 / 2–200, near < max |
| Minimum handoff overlap | 30 min | 5–240 |
| Minimum match score | 50 | 1–100 |
| Proposal response window | 24 h | 1–168 h |
| Collection reminders | 24 h and 2 h before the agreed time | 1–72 h each |
| Second-confirmation reminder / Under Review limit | 24 h / 48 h after the first confirmation | 1–168 h; limit > reminder |
| No-confirmation limit | 48 h after the agreed time; 7 days after confirmation when no arrangement is agreed | 24 h–30 days |
| Under Review highlight | 5 days | 1–30 days |
| kg per meal | 0.5 | > 0 |
| Carbon/waste factors; average kg per piece/box | None seeded (A-10) | > 0 |
| Top contributors N / ranking weights | 10 / 30-30-20-20 | 1–50 / total 100 |
| Maximum active placements | 5 | 1–20 |
| Tag criteria and reassessment | §2.15 | §2.15 |
| Minimum participants for an independent application | 5 (*fixed*, D-04) | — |

## 7. Core entities

| Module | Entities |
|---|---|
| 2.1 | Account, AccountStatusLog, ProfileChangeRequest, PasswordResetToken |
| 2.2 | Offer (one item, quantity, unit, category, dates, pickup location, handling answers, status, version, origin MANUAL/AI, `ai_source_id`), OfferWindow, OfferPhoto, OfferStatusLog, OfferEdit(+Change) |
| 2.3 | AiExtraction, DraftItem, DraftFieldHint |
| 2.4 | Request (one item, requested/matched quantity, urgency, needed-by, open-until, handling requirements, location, status), RequestWindow, RequestMatchEntry, RequestStatusLog, RequestEdit(+Change) |
| 2.5 | Match (status, stored components and weights, best overlap, `expires_at`, `viable_until`, `confirmed_at`, counted quantity), MatchStatusLog, MatchingRun, MatchingSettings(+Log), DeferredPair, MatchingRetryState |
| 2.6–2.8 | Message, Arrangement(+Log), HandoffContact, HandoffConfirmation, DonationOutcome, Notification, DeviceToken |
| 2.10–2.16 | Report(+Note), ImpactFactor, GeneratedReport, AdminActionLog, Review, Placement, Tag, TagAssignment, Opportunity, Application |

---

# Part II — Modules

## 2.1 Organization Verification and Account Management (OVAM)

Registration, approval, login, profile and account status. Status gates every other module.

| ID | Requirement |
|---|---|
| PFR-OVAM-01 [N] | Two account kinds: organization and administrator. **.1** One login per organization, no sub-users. **.2** Administrators are created and removed by the system owner outside the app; all have equal rights. **.3** An email belongs to at most one account (case-insensitive) and stays reserved forever, including after deactivation (FR-OVAM-06.5). **.4** Administrators are never listed, shown as public profiles or status-changed in the app (`NOT_FOUND`). |
| FR-OVAM-01 [C] | One registration screen; fields per category (Part I §2). Required: name, category, address, contact person, email, phone, password; plus registration number and document, pin, or participant count per category. Invalid or taken email → no account. New accounts are Pending Approval, logged in, shown "under review"; type and kind derive from the category. |
| FR-OVAM-02 [C] | Administrators review Pending registrations (oldest first) with data and document; approve, or reject with a reason, only while Pending (`INVALID_STATUS` otherwise); notify by email, in-app and push. A Rejected account may edit everything, including category and document, and resubmit (→ Pending); history is kept. |
| FR-OVAM-03 [C] | Only Approved accounts use features (GR-01), with a message explaining a refusal. Only Donators create offers; only Receivers create requests and volunteer opportunities; only Volunteer Providers apply to opportunities. |
| FR-OVAM-04 [C] | Email and password login for organizations and administrators. Lock for 15 min after 5 consecutive failures (only a wrong password on an existing email counts; unknown email and wrong password give the same `INVALID_CREDENTIALS`; success resets the count). Reset by a single-use emailed link valid 1 h (newer request invalidates older; same response whether the email exists; clears the lock). Logout; 30-min idle expiry. Routing after login by role and status; Suspended/Deactivated refused, and their live sessions ended on the next request. |
| FR-OVAM-05 [C] | An Approved account edits description (≤ 500), address and pin, phone, contact person and logo; an Independent account also its name and participant count. Name or registration-number changes by Business/Charity/School/University are **change requests**: one pending at a time, cancellable, a new document required with a new registration number; current values stay in force until an administrator approves, or rejects with a reason (in-app + push). Email cannot change. Other Approved accounts see only the public profile: name, type, kind, description, logo, tags, rating. |
| FR-OVAM-06 [C] | Suspend (from Approved), deactivate (from Approved or Suspended; permanent) and reactivate (Suspended only); a reason is required except for reactivation; disallowed moves → `INVALID_STATUS` with the current status. In the same transaction as suspension or deactivation: cancel the account's open proposals (P1) and pending change request. Confirmed donations continue. The account's offers, requests and opportunities are hidden from browsing and matching without changing their status. After commit, counterparties receive `COUNTERPARTY_UNAVAILABLE`; on reactivation matching runs for the account (TR8). Status changes are emailed; approve, reject and reactivate also go in-app and by push. |
| FR-OVAM-07 [R] | Owner/employee/representative permissions — removed by D-01. |

**BR-OVAM-02 Transitions:** new → Pending (register); Pending → Approved / Rejected; Rejected → Pending (resubmit); Approved → Suspended; Suspended → Approved; Approved/Suspended → Deactivated.
**BR-OVAM-04 Validation:** name 2–100; contact person 2–100; phone optional "+" and 8–15 digits; registration number 3–50, no format or uniqueness check (external validation, Part VI); password ≥ 8 with a letter and a digit, stored hashed and salted; participant count integer ≥ 1.

**Key acceptance criteria**
- AC-OVAM-16: 5 wrong passwords → `ACCOUNT_LOCKED`; the correct password within 15 min is refused; after 15 min it works; 4 failures then a success resets the count.
- AC-OVAM-37: suspending an account with open proposals and a pending change request saves all three changes together; if cancelling the proposals fails, the account stays Approved.
- AC-OVAM-38: a logged-in account that is suspended gets `ACCOUNT_SUSPENDED` on its next request and lands on the login screen.

## 2.2 Donation Creation and Management (DCM)

One-item offers by Approved Donators; owns the offer status machine.

| ID | Requirement |
|---|---|
| FR-DCM-01 [C] | Only an Approved Donator creates an offer. It is created directly as Available, with a unique ID and timestamp and a confirmation message. A repeated `client_request_id` returns the same offer (01.4). |
| FR-DCM-02 [C] | Exactly one item per offer; no splitting (02.7). Required: item name (2–100), category, unit, quantity (Part I §5; zero, negative or non-numeric refused, 02.2, 02.8). Food requires an expiry date not in the past (02.4). Availability start not before today (when set or changed); end after start and not before today; for food, end on or before the expiry date (02.5, 02.9). Notes ≤ 500 (02.6). **[N]** Three optional Yes/No handling answers: refrigerated, sealed packaging, fits a passenger car (unanswered = No for matching; CR-082). |
| FR-DCM-03 [C] | Pickup location (Part I §5). 1–10 collection windows (Part I §5), each dated inside the availability period. |
| FR-DCM-04 [C] | Edit only while Available (04.1, 04.5). One transaction saves the edit and edit record (04.4) and cancels all open proposals (P2); after commit counterparties are notified and matching re-runs (04.6). No-op and stale-version rules per GR-08 (`OFFER_CHANGED`; 04.10, 04.11). Cancel from Available (proposals cancelled in the same transaction) or Matched (confirmed match cancelled through P4, which restores the request quantity); optional reason ≤ 500 sent to the matched charity (04.3, 04.7–04.9). **04.2 [R]** (re-confirm after match): to change a Matched offer, cancel it and create a new one. |
| FR-DCM-05 [C] | Statuses and transitions per BR-DCM-09 only; Completed, Cancelled and Expired are final; every change is logged (GR-10). A Draft becomes Available only through confirmation with all creation rules passing. Status visible to owner, administrators and counterparties. |
| FR-DCM-06 [C] | An Available offer past its end date is Expired at once (GR-09); the process records it, cancels open proposals in that transaction and notifies the donor (if Approved) and counterparties. Matchable only when Available, end date not passed and owner Approved; a restricted owner's offers are hidden without status change. Expired is final (no re-list or date edit). |
| FR-DCM-07 [C] | Optional photos: 0–5, JPG/PNG ≤ 5 MB, added or removed one at a time by the owner while Available (GR-12); logged in edit history without changing the version or cancelling proposals. |
| PFR-DCM-01 [N] | Own offers list (no Drafts; status filter on effective status); detail with fields, windows, photos, status, allowed actions and open-proposal count; status and edit history. Other organizations' offers → `NOT_FOUND`; administrators read any non-Draft. |
| PFR-DCM-02 [N] | Public fields (item, quantity, unit, category, expiry, availability, notes, windows, handling answers, photos) are visible to an Approved Receiver for an effectively Available offer of an Approved donor, or for an offer on which it has or had a proposal or match. Pickup text and pin are visible only to the owner, administrators, and the matched charity while the match is CONFIRMED or COMPLETED. |

**BR-DCM-09 Offer transitions**

| # | From → To | Trigger · actor |
|---|---|---|
| T1 | new → Available | Donor creates · ORGANIZATION |
| T2 / T3 / T4 | new → Draft / Draft → Available / Draft deleted | AI extraction (not logged) / donor confirms / donor deletes (not logged) |
| T5 | Available → Matched | Both parties accept (2.5) · the accepting account |
| T6 / T9 | Available / Matched → Cancelled | Donor cancels · optional reason |
| T7 | Available → Expired | End date passed · SYSTEM |
| T8 | Matched → Collected | Donor confirms handover (2.7) |
| T10 / T12 | Matched / Collected → Under Review | Time limit or conflict · SYSTEM; or an administrator handling a report · ADMIN, reason required **[C] D-25** |
| T11 | Collected → Completed | Charity confirms receipt (2.7) |
| T13 | Under Review → Completed | Missing confirmation without conflict · SYSTEM; or administrator · reason required |
| T14 | Under Review → Cancelled | Administrator · reason required (outcome Failed collection) |

All other moves are refused (for example Collected → Cancelled, Under Review → Matched, anything out of a final status).

**Key acceptance criteria**
- AC-DCM-22: editing an Available offer with two open proposals saves the edit and cancels both proposals together; the charities are notified only after commit.
- AC-DCM-27: an edit and a final acceptance at the same moment → exactly one wins.
- AC-DCM-40: an Available offer past its end date is excluded from matching and refused for edit (`EXPIRED`) before the scheduled process runs.

## 2.3 AI-Powered Donation Information Extraction (AIDIE)

Free-text descriptions become Draft offers, one per item, which the donor confirms one by one.

| ID | Requirement |
|---|---|
| FR-AIDIE-01 [C] | An Approved Donator submits a description of 1–1000 characters (Arabic, English or mixed; spaces only = empty → `DESCRIPTION_REQUIRED`; over 1000 → `DESCRIPTION_TOO_LONG`). It is stored verbatim and immutable, answered at once with Processing (202), idempotent per `client_request_id`. The backend masks emails and phone-like numbers (BR-AIDIE-04) and sends only: a fixed instruction, the category codes, the unit codes and the masked text. |
| FR-AIDIE-02 [C] | Per item the AI returns item name, quantity, unit, category, expiry date, notes and a list of ambiguous fields. Unit and category only from the fixed lists; expiry only as a complete calendar date (no relative dates); never availability dates, location, windows or handling answers. The backend validates every value (BR-AIDIE-06); an invalid, unstated or ambiguous value stays empty and nothing is guessed. One Draft per valid item, in order of appearance, at most 10 (`more_items_found` flag shown to the donor). All Drafts and their field hints are created in one transaction. No valid item → No items found. Text is not translated. |
| FR-AIDIE-03 [C] | The Draft form and the original description appear on the same screen; AI-filled fields are marked "Suggested by AI" until changed. Each Draft is confirmed on its own (no Confirm All) after a dialog. Confirmation calls the DCM creation rules (`confirmDraft`) in the same transaction; the Draft becomes Available with the same ID; on errors the Draft is unchanged and field errors are shown. |
| FR-AIDIE-04 [C] | Clarification is a fixed question shown beside each empty field needed for confirmation, worded for "not stated" or "ambiguous" (stored hint). The donor answers by filling the field. There is no AI chat. |
| FR-AIDIE-05 [C] | The description is linked to every Draft and offer created from it, kept while any of them exists, deleted with the last Draft when no offer exists, and visible only to its owner. |
| FR-AIDIE-06 [C] | A Draft is saved with format checks only; full rules apply at confirmation. On failure (`AI_UNAVAILABLE`, `AI_TIMEOUT`, `AI_RESPONSE_INVALID`, `SAVE_FAILED`, `INTERRUPTED`) the description is kept, no Draft is created, and the donor may Try again (Failed only; attempts + 1; late results of older attempts ignored) or use the manual form. Without the AI, every other function works (NFR-REL-05). Nothing AI-generated is visible to others, matched or published before confirmation (NFR-AIQ-02). |
| PFR-AIDIE-01 [N] | Extraction continues if the app closes. Drafts never expire and are unlimited. Notifications: `DRAFTS_READY`, `EXTRACTION_FAILED`, `EXTRACTION_NO_ITEMS` (not to a restricted owner). Lists: My drafts; Needs attention (Processing, Failed, No items found). The donor may delete a Draft or discard a Failed/No-items extraction. Owner-only; administrators have no access. |

**BR-AIDIE-03 Extraction states:** Processing → Completed / No items found / Failed; Failed → Processing (Try again); Failed or No items found → deleted (discard); Completed → deleted when its last Draft is deleted and no offer is linked. Not logged as donation statuses.
**BR-AIDIE-04 Masking:** email addresses; runs of ≥ 7 digits (optional leading +); ≥ 9 digits in groups separated by single spaces, hyphens or parentheses; Western and Eastern Arabic digits. Dates and quantities are kept.
**BR-AIDIE-06 Validation:** response not in the agreed structure → Failed; name trimmed and cut to 100, fewer than 2 characters → item dropped; quantity per Part I §5, never rounded; expiry kept only for food or an empty category; notes cut to 500; a field marked ambiguous stays empty.
**Timing:** the AI timeout and the stuck limit are developer choices (limit > timeout). NFR-PERF-03 is measured from acceptance to the end of Processing.

**Key acceptance criteria**
- AC-AIDIE-05: "a@b.com", "0791234567" and "+962 79 123 4567" are removed from the text sent to the AI; "100000 kg" and "2026-11-10" remain.
- AC-AIDIE-14: "about 10 or 12 kg" and "expires tomorrow" give an empty quantity and expiry with hint AMBIGUOUS.
- AC-AIDIE-18: if saving the third of three Drafts fails, no Draft exists and the extraction is Failed (`SAVE_FAILED`).

## 2.4 Charity Needs Management (CNM)

One-item requests by Approved Receivers; owns request status and quantity.

| ID | Requirement |
|---|---|
| FR-CNM-01 [C] | Only an Approved Receiver creates a request, directly Open, with ID, timestamp, confirmation and an idempotent `client_request_id`. |
| FR-CNM-02 [C] | One item per request (**02.2 [R]**; 02.4). Required: category, quantity and unit (Part I §5); optional item name (2–100). The categories and units are the same as for offers. |
| FR-CNM-03 [C] | Delivery/collection location (Part I §5). 1–10 collection windows (Part I §5), none after the needed-by date. Required handling conditions: any of Refrigerated, Sealed packaging, Fits a passenger car (default not required). A condition is met only when the offer's answer is explicitly Yes (03.7). Notes ≤ 500. |
| FR-CNM-04 [C] | Edit only while effectively Open; the edit and the cancellation of all open proposals (P3) are one transaction; after commit the counterparties are notified and matching runs again. While a non-cancelled confirmed match exists, item name, category and unit are locked (`FIELD_LOCKED`) and quantity cannot go below matched (`QUANTITY_BELOW_MATCHED`); setting it equal to matched makes the request Matched. Edit record and GR-08 rules apply (`REQUEST_CHANGED`). **Close** from Open or Matched (optional reason): open proposals cancelled in the same transaction; confirmed matches continue and their donors are told so; a Closed request never reopens. |
| FR-CNM-05 [C] | Statuses Open, Matched, Fulfilled, Closed, Expired (Withdrawn merged into Closed; the last three final). Remaining = requested Q − matched M (sum of counted quantities of non-released matches), 0 ≤ M ≤ Q. A same-unit confirmation counts min(offer quantity, remaining); a different-unit one counts 0. A release returns exactly the counted quantity, once. Closed/Expired requests record releases and completions without status change. |
| FR-CNM-06 [C] | Urgency Low/Medium/High (required, default Low). Needed-by date required for High, optional otherwise, not before today when set. Open-until on or before the needed-by date. Urgency is shown and used in ranking (§2.5). |
| PFR-CNM-01 [N] | Own requests list and detail (requested/matched/remaining, confirmed matches, open-proposal count, histories). Others → `NOT_FOUND`; administrators read all. |
| PFR-CNM-02 [N] | A Donator sees a request's public fields (item, category, quantities, unit, urgency, dates, handling requirements, notes, windows) only inside a proposal or match it has or had. The address is visible to the matched donor while the match is CONFIRMED or COMPLETED. A request never contains contact details. Donators cannot browse requests. |
| PFR-CNM-03 [N] | Required Open-until date (not before today when set). Past it an Open request is Expired at once (GR-09); the process records it, cancels open proposals and notifies the charity and counterparties; confirmed matches are unaffected; Expired is final. Matchable condition as FR-AIDM-01; a restricted owner's requests are hidden without status change. |

**Request transitions:** T1 new → Open · T2/T3 Open → Matched (confirmation brings remaining to 0 / quantity edited down to matched) · T4 Matched → Open (release, remaining > 0) · T5 Matched → Fulfilled (last match completed, or last in-progress zero-count match released while the others are completed) · T6/T7 Open/Matched → Closed · T8 Open → Expired (SYSTEM).
**Internal quantity operations** (keyed by match ID, idempotent, under the request lock): **I2** `applyConfirmedMatch` → {counted, remaining, request_status, fully_covered}; **I3** `releaseMatch`; **I4** `completeMatch`. They are called only through Module 2.5 (P4, P5, confirmation).

**Key acceptance criteria**
- AC-CNM-46: with 8 kg remaining, two confirmations of 6 kg and 5 kg count 6 and 2; the request becomes Matched; a third same-unit confirmation is refused.
- AC-CNM-43: a confirmed 10-piece offer on a kg request counts 0; the request stays Open with the same remaining quantity.
- AC-CNM-49: releasing a match on a Closed request lowers M; the status stays Closed.

## 2.5 AI-Powered Donation Matching (AIDM)

Finds, scores and proposes offer–request pairs, and confirms a match when both parties accept. **One `Match` record is both the proposal and the confirmed match.** States: PENDING → DONOR_ACCEPTED / RECEIVER_ACCEPTED → CONFIRMED → COMPLETED; an open state → REJECTED, EXPIRED or CANCELLED; CONFIRMED → CANCELLED. Cancel reasons: OFFER_EDITED/CANCELLED/EXPIRED, REQUEST_EDITED/CLOSED/EXPIRED, ACCOUNT_RESTRICTED, COMPETING_OFFER_MATCHED, REQUEST_FULLY_COVERED, COLLECTION_WINDOW_ENDED, CANCELLED_BY_DONOR, CANCELLED_BY_ADMIN.

| ID | Requirement |
|---|---|
| FR-AIDM-01 [C] | Background runs after commit, triggered by: offer created, Draft confirmed or offer edited (TR1–3); request created or edited (TR4–5); a release or partial confirmation leaving remaining > 0 (TR6–7); reactivation (TR8); AI recovery for deferred pairs (TR9). Eligible offer: Available, end date not passed, owner Approved. Eligible request: Open, Open-until not passed, owner Approved, a window not ended. A run finishes within 1 min of its trigger's commit (TR1–TR8). At most one open-or-confirmed Match per pair and one CONFIRMED per offer. A proposal reserves nothing and changes no status. |
| FR-AIDM-02 [C] | **Hard rules:** equal category; haversine distance between the pins (2 decimals) ≤ maximum; a same-date window overlap ≥ minimum handoff (ended windows ignored; windows in progress count in full); every required handling condition answered Yes; the pair is not blocked and has no open or confirmed Match. No hard rule on units. Candidates are filtered by status, category and a distance bounding box first; a pair that cannot reach the minimum score even with S = 1 never reaches the AI. The longest overlap and `viable_until` (latest qualifying overlap end) are stored. The backend computes every number and decision. |
| FR-AIDM-03 [C] | Score = Ws·S + Wq·Q + Wl·L + Wa·A + Wu·U (components half-up to 4 decimals, score to 2). **S** 1 if the AI judges the item names the same item type, else 0.5 (also with a missing name — CATEGORY_ONLY, no AI call — or an AI failure — FALLBACK). **Q** same unit: min(O, R) ÷ R with R the remaining quantity (flags PARTIAL, FULL, OVERSIZED); different unit: 0 (flag DIFFERENT_UNIT, "not counted"). **L** 1 up to the near distance, linear to 0 at the maximum. **A** 1 for every pair passing the overlap rule. **U** Low 0, Medium 0.5, High 1. All inputs used (components, weights, minimum, flag, S source) are stored on the proposal. Ranking by score; ties per offer: earlier needed-by (none last), earlier request, ID; per request: earlier offer, ID. A display-only explanation in the viewer's language accompanies the component table. A pair reaching the minimum with S = 1 but not with fallback 0.5 is **deferred** and retried (BR-AIDM-30). A pair whose offer version, request version or matched quantity changed before saving is discarded and re-run. |
| FR-AIDM-04 [C] | A proposal is created only at or above the minimum score; nothing below is stored. One grouped `MATCH_PROPOSED` per account per run with a summary and link. No cap on proposals. A new minimum score affects only new proposals. |
| FR-AIDM-05 [C] | Offers not effectively Available are excluded. Open proposals are cancelled in the transaction that edits, cancels, closes or expires their offer or request, or restricts an owner (P1–P3). A confirmed match is cancelled when the donor cancels the Matched offer or an administrator cancels an Under Review donation (P4). Cancelled pairs may be proposed again; rejected or expired pairs never. |
| FR-AIDM-06 [C] | Only the Approved offer owner (donor) and request owner (charity) act. Acceptance is refused when the proposal is not open, the other account is not Approved (`COUNTERPARTY_UNAVAILABLE`), the offer is not effectively Available (`OFFER_UNAVAILABLE`), or the request is not effectively Open or has same-unit remaining 0 (`REQUEST_UNAVAILABLE`). A first acceptance reserves nothing, cannot be withdrawn and notifies the other party. Only a party that has not accepted may reject (optional reason ≤ 500, shown to the other); this blocks the pair and changes no status. A proposal expires at creation + response window, and is cancelled (COLLECTION_WINDOW_ENDED) at `viable_until`; the earlier decides (tie = EXPIRED); both parties are notified. |
| FR-AIDM-07 [C] | The second acceptance runs **one transaction** (lock offer → request → match): re-check all conditions; T5 offer → Matched; I2 counts from current values (never stored ones), with checks 0 ≤ counted ≤ offer quantity, M ≤ Q, remaining ≥ 0; Match → CONFIRMED with `confirmed_at` and counted quantity; other open proposals of the offer are cancelled (COMPETING_OFFER_MATCHED) and, if the request is fully covered, of the request (REQUEST_FULLY_COVERED). A partly covered request keeps its other proposals unchanged; matching adds only new pairs. Any failure rolls everything back. Both parties then see the counterparty name and each other's address and pin; contacts come from §2.6. The match becomes COMPLETED through P5 and CANCELLED through P4. Open proposals also show the current fit (display only). |
| PFR-AIDM-01 [N] | Before confirmation each party sees the other's public profile, the public fields, score, explanation, time left and approximate distance (whole km; "less than 1 km"); never an address, pin or contact. Only the two accounts and administrators read a proposal; closed ones stay readable. |
| PFR-AIDM-02 [N] | Inbox filters Needs my response (default, soonest closing first), Waiting, Confirmed, Closed; ranked lists per offer and request; proposal detail with components, flag, current fit, time left, actions and history. |
| PFR-AIDM-03 [N] | Approved Receivers browse effectively Available offers of Approved donors: newest first, category filter, public fields, donor name/tags/rating, approximate distance from the Receiver's profile pin; no action; a link to an existing proposal; a placement slot (§2.14). Others → `FORBIDDEN`. |
| PFR-AIDM-04 [N] | Administrators edit the matching settings (Part I §6) on one screen; invalid sets are refused (`WEIGHTS_TOTAL_INVALID`, `DISTANCE_ORDER_INVALID`, `VALUE_OUT_OF_RANGE`, `SETTINGS_CHANGED`); a run uses the settings read at its start; changes are logged with history. |
| PFR-AIDM-05 [N] | Administrators read all proposals and matches (filters: status, account, offer, request) with AI reason, S source, stored weights, addresses and log; no accept, reject or cancel. |

**AI interface (backend only).** *Suitability* (batched per run): opaque pair key, category code, both item names masked per BR-AIDIE-04 → `same_type` true/false plus a reason ≤ 200 characters (administrators only); invalid → 0.5 FALLBACK. *Explanation* (after saving, never delaying it): components, weights and flags → English and Arabic texts ≤ 300 characters, validated for script and no emails, digit runs or URLs, else a template. Nothing else is sent.

**BR-AIDM-30 Deferred pairs:** one row per pair. Every minute one availability check with a harmless test pair: on failure the global wait grows 5, 10, 20, 40, 60 min (then stays at 60); on success a retry run (TR9) recomputes each due pair from current values and proposes or closes it. An invalid answer for one pair is retried after 15 min, at most 3 times, then resolved as category-only. A deferred pair is proposed within 61 min of AI recovery. FALLBACK proposals are never rescored.

**Internal functions** (in the caller's transaction; return counterparties to notify after commit): P1–P3 cancel open proposals of an account, offer or request · P4 `cancelConfirmedMatchForOffer(offerId, actor?)` → CANCELLED, I3, TR6 (null if none) · P5 `completeConfirmedMatch(offerId, actor)` → COMPLETED, I4 · P6 open-proposal counts · P7 `isInvolved` · P8 request matching (after commit) · P9 `readMatchForParties`.

**Key acceptance criteria**
- AC-AIDM-117: S 0.5, Q 1, L 0 (50 km), A 1, U Low → 50.00, proposed; Q 0.999 → 49.98, not proposed.
- AC-AIDM-118: with the AI down, a pair scoring 65 (S 1) / 50 (S 0.5) is proposed at once as FALLBACK; one scoring 55 / 40 is deferred and proposed by the first retry after recovery.
- AC-AIDM-119: simultaneous final acceptances produce one CONFIRMED match, offer Matched, quantity counted and competitors cancelled in one commit.

## 2.6 Donation Coordination and Communication (DCC)

Messaging, collection arrangement and problem reports for a **donation** — a Match with `confirmed_at` set (D-19). The donation page is the match detail.

| ID | Requirement |
|---|---|
| FR-DCC-01 [C] | One conversation per donation, opened at CONFIRMED (via P9), for the two accounts and, per GR-16, administrators (posting as "Administrator"). Plain text 1–1000 characters, no attachments, sender and time shown. Posting only while the offer is Matched, Collected or Under Review, then read-only. Each message sends `NEW_MESSAGE` to the other side. |
| FR-DCC-02 [C] | Either party proposes: transport method (Donor delivers / Charity collects / Other), date, start time, location (prefilled from the pickup or request location per method), notes ≤ 500 (vehicle, access). Not in the past; for food not after the expiry date; not tied to collection windows (D-21); prefilled from the stored best overlap. The other party accepts (→ Agreed), rejects (optional reason) or counter-proposes (replaces it). One current proposal; nobody accepts their own. |
| FR-DCC-03 [C] | The Agreed arrangement stores transport method, date, time, location and notes, and both parties' handoff contacts; all are shown to both parties on the donation page (FR-THC-02.1). **Handoff contact:** each party keeps its own name (2–100) and phone (BR-OVAM-04) per donation, prefilled from its profile, editable while the donation is active, and required before accepting an arrangement. A driver is entered here (P4). |
| FR-DCC-04 [C] | A change to an Agreed arrangement is a new proposal; the arrangement returns to Proposed and earlier values remain only in history (04.1). Changes are possible only while the offer is Matched. The other party is notified within 1 min (NFR-PERF-05) with the previous and new values. Every proposal, acceptance, rejection and contact change is logged with actor and time (FR-THC-03.2). |
| FR-DCC-05 | Messages are kept with the donation forever and cannot be edited or deleted. |
| FR-DCC-06 [C] | Either party reports a problem on a donation: type (no-show, item mismatch, quality issue, conduct, other) and description (10–1000); one unresolved report per reporter per donation. It creates a `Report` (DONATION) in the queue (§2.11), confirms receipt, leaves the status unchanged and opens the conversation to administrators. |

**Key acceptance criteria**
- AC-DCC-01: before CONFIRMED no conversation exists; after confirmation both parties can post; after Completed posting is refused.
- AC-DCC-02: an administrator is refused the conversation until a report is filed or the donation is Under Review.
- AC-DCC-03: changing an Agreed arrangement sets it to Proposed and the other party is notified with old and new values; reminders stop until it is Agreed again.

## 2.7 Transportation and Handoff Coordination (THC)

Handoff confirmation, outcomes and the Under Review process. Every offer status change uses the DCM transitions; match and request updates go through P4/P5 (CR-084).

| ID | Requirement |
|---|---|
| FR-THC-01–03 [C] | Transport options, handoff contacts, notes, the agreed time and location, and logged changes confirmed by the other party are all part of the arrangement (§2.6). |
| FR-THC-04 [C] | Once an arrangement is Agreed, the donor confirms **Handed over** or **Did not happen** (with reason); the charity confirms **Received**, with received quantity (> 0, ≤ offer quantity, offer's unit; a note is required if it differs) or **Did not happen** (with reason). Each party confirms once. After the agreed time, both are prompted (`CONFIRM_HANDOFF`). |
| FR-THC-05 [C] | Each donation has one outcome record: Completed, Failed collection or Cancelled, with reason, actor type/ID and time. A donor cancellation of a Matched offer → Cancelled (donor's reason, optional). An administrator cancellation → Failed collection (reason required). |
| FR-THC-06 [C] | **Status updates:** donor Handed over → Collected (T8); both positive confirmations → Completed (T11) with P5 in the same transaction (if the charity confirmed first, T8 and T11 run together). **Timers:** 24 h after the first confirmation, remind the missing party; 48 h after it, or at once on Did not happen or conflicting answers → Under Review (T10/T12). **[N]** No confirmation 48 h after the agreed time, or 7 days after match confirmation with no Agreed arrangement → Under Review. **Under Review** (parties and administrators notified): frozen except messages and the missing confirmation; a positive one without conflict completes it automatically (T13 SYSTEM). **Administrator actions** (logged in AdminActionLog; both parties notified; a reason is required except for messages): message the parties; extend by 48 h (reminds the missing party and sets a new review deadline; status stays Under Review, D-24); mark Completed (T13 + P5); mark Cancelled, outcome Failed collection (T14 + P4 with ADMIN actor, releasing the request quantity). Ages are shown, highlighted after 5 days. Handling a report, an administrator may move a Matched/Collected donation to Under Review. A restricted party counts as silent; the same timers apply (CR-058). |

**Key acceptance criteria**
- AC-THC-01: donor Handed over → Collected; charity Received 9 of 10 boxes with a note → Completed; match COMPLETED; request entry completed; impact uses 9.
- AC-THC-02: only the donor confirms; 24 h later the charity is reminded; at 48 h → Under Review.
- AC-THC-03: the charity answers Did not happen → Under Review at once; an administrator cancels with a reason → offer Cancelled, outcome Failed collection, request quantity released, matching re-run for the request.

## 2.8 Notifications and Alerts (NA)

| ID | Requirement |
|---|---|
| PFR-NA-01 [N] | Push: device tokens registered at login and removed at logout (several per account); delivery even when the app is closed, within 1 min (NFR-PERF-05), in the recipient's language; retries; invalid tokens removed; tapping opens the related screen (after login if needed). |
| FR-NA-01–04, 06 [C] | Channels per GR-15: push + in-app for every event below; email only for account events. Nothing is sent to a Suspended/Deactivated account except account emails. Change notifications include previous and new values (04.1). Collection reminders go 24 h and 2 h before the agreed time (03.1). |
| FR-NA-05 | Notification center: every push is also stored in-app, newest first, with an unread count, mark read and mark all read. |

**Event catalogue**

| Area | Events (recipient) |
|---|---|
| Account (2.1) | Approved, Rejected, Reactivated (email + in-app + push); Suspended, Deactivated (email); change request approved/rejected (in-app + push); password reset (email) |
| Offers/Drafts (2.2, 2.3) | OFFER_EXPIRED (donor); proposal cancelled OFFER_EDITED/CANCELLED/EXPIRED (counterparty); matched offer cancelled (charity, with reason); DRAFTS_READY, EXTRACTION_FAILED, EXTRACTION_NO_ITEMS (donor) |
| Requests (2.4) | REQUEST_EXPIRED (charity); proposal cancelled REQUEST_EDITED/CLOSED/EXPIRED (counterparty); request closed, donation continues (donors of active matches) |
| Matching (2.5) | MATCH_PROPOSED (grouped per run), MATCH_ACCEPTED_BY_OTHER, MATCH_CONFIRMED, MATCH_REJECTED (with reason), MATCH_EXPIRED, MATCH_CANCELLED_COMPETING, MATCH_CANCELLED_WINDOW_ENDED, COUNTERPARTY_UNAVAILABLE |
| Coordination (2.6, 2.7) | NEW_MESSAGE; ARRANGEMENT_PROPOSED/AGREED/REJECTED/CHANGED; COLLECTION_REMINDER (24 h, 2 h); CONFIRM_HANDOFF; CONFIRMATION_REMINDER; DONATION_UNDER_REVIEW (parties + administrators); DONATION_COMPLETED; DONATION_RESOLVED |
| Reports, reviews, tags (2.11, 2.13, 2.15) | REPORT_RECEIVED (reporter); REPORT_RESOLVED (involved parties); REVIEW_DECISION (reviewer, reporter); TAG_ADDED, TAG_REMOVED (organization) |
| Volunteering (2.16) | OPPORTUNITY_PUBLISHED (all Approved Volunteer Providers); APPLICATION_RECEIVED, APPLICATION_WITHDRAWN (charity); APPLICATION_ACCEPTED/REJECTED (provider); OPPORTUNITY_CHANGED, OPPORTUNITY_CANCELLED (providers with pending or accepted applications) |

## 2.9 Donation History and Tracking (DHT)

| ID | Requirement |
|---|---|
| FR-DHT-01 [C] | A donation record is a Match with `confirmed_at` set plus its offer, request, arrangement, messages, confirmations, outcome and logs; never deleted. Unconfirmed proposals, Drafts and unmatched offers/requests are not donations and stay in their own lists. |
| FR-DHT-02 [C] | Views: **Active** (match CONFIRMED; offer Matched, Collected or Under Review), **Completed** (COMPLETED), **Cancelled** (CANCELLED after confirmation). |
| FR-DHT-03 [C] | Detail: item, offered/counted/received quantities, the other organization's name, dates, arrangement, current status, and a timeline merged from the offer, match and arrangement logs and confirmations. |
| FR-DHT-04 | Filters by confirmation date range, view and category, combinable; sort by date ascending or descending. |
| FR-DHT-05 [C] | An account sees only its own donations; administrators see all (messages per GR-16). |

## 2.10 Impact Tracking and Reporting (ITR)

| ID | Requirement |
|---|---|
| FR-ITR-01 [C] | Totals come only from Completed donations, using the charity's received quantity (else the offer quantity when an administrator completed without a receipt). Totals are given per unit and per category; different units are never summed. |
| FR-ITR-02 [C] | Per organization (as donor or receiver), for a chosen period: donations confirmed, completed, cancelled, and totals per unit. |
| FR-ITR-03 [C] | Administrator overview: accounts by type and status, effectively Available offers, active requests (Open + Matched), completed donations, completion rate = COMPLETED ÷ matches with `confirmed_at` in the period (A-09). |
| FR-ITR-04 [C] | Reports for a start and end date (end ≥ start) with summary tables, on own data (organizations) or the platform (administrators); PDF or CSV generated by the backend and shared from the phone (D-32). |
| FR-ITR-05 [C] | Figures from completed records are labeled **Verified**; estimates are labeled **Estimated** with the formula and factor values (D-15). Meals = food kg ÷ kg-per-meal (0.5). Waste and CO₂ avoided = food kg × the factor for the category. Pieces/boxes → kg by an administrator-set average weight per category (estimated); litres are never converted. Factors (name, value, unit, category, source, effective date) are administrator-only and versioned; the one in effect on the completion date applies. Categories without a factor show verified figures only; only kg per meal is seeded (A-10). A generated report stores its figures and factors and reopens unchanged. |
| FR-ITR-06 | Cancelled, expired and incomplete donations are excluded. |

## 2.11 Administrative Management (AM)

| ID | Requirement |
|---|---|
| FR-AM-01 [C] | Administrator home in the mobile app (administrators only): pending registrations, pending change requests, unresolved reports, Under Review donations with age (highlight > 5 days), active donations, the last 20 administrator actions. Search organizations by name (case-insensitive, Arabic or English) and filter by type, category and status. The menu links every administrator screen of §2.1–2.16 (settings, factors, tags, placements, proposals, reports, log). |
| FR-AM-02 [C] | Report queue (types DONATION from 2.6 and REVIEW from 2.13): type, parties, date, status (Open → Under Investigation → Resolved). Detail opens the linked donation with its messages, or the linked review. |
| FR-AM-03 [C] | Internal append-only notes, status changes, and resolution with required text, notifying the reporter and the other party. A donation report links to the Under Review (§2.7) and account (§2.1) actions. |
| FR-AM-04 [C] | Append-only `AdminActionLog` (action, administrator, target, reason, time) written in the transaction of every administrator write (D-27); filterable view. |
| FR-AM-05 [C] | Monitoring for a period: accounts active (logged in at least once), new registrations by category, offers and requests created, donations confirmed and completed, completion rate (FR-ITR-03). |
| FR-AM-06 [C] | Account decisions from the organization profile follow §2.1. |

## 2.12 Bilingual Interface and Accessibility (BIA)

| ID | Requirement |
|---|---|
| FR-BIA-01 | All labels, buttons, menus, forms, messages and notifications exist in Arabic and English, from a catalogue keyed by message codes. |
| FR-BIA-02 | Right-to-left layout for Arabic and left-to-right for English, set automatically, with mirrored layout and direction-dependent icons. |
| FR-BIA-03 [C] | Language switch on the welcome screen and in settings reachable from every screen; remembered on the device, saved to the account, applied at login. |
| FR-BIA-04 [C] | Notifications (push, in-app, email) use the recipient's language. Generated explanations are stored in both languages. User content is shown as entered. |
| BR-BIA-01 [N] | Digits are displayed in Western form (0–9) in both languages; input accepts Eastern Arabic digits and normalizes them. Dates use localized month names (D-36). |

## 2.13 Organization Ratings and Reviews (ORR)

| ID | Requirement |
|---|---|
| FR-ORR-01, 02 [C] | After a donation is Completed, the charity reviews the donor: overall, quality and condition 1–5; freshness 1–5 (food only); "received quantity matched the agreed quantity" Yes/No (prefilled from received vs offered); comment ≤ 500. |
| FR-ORR-03 | The donor reviews the charity: communication, coordination, punctuality, overall (1–5); comment ≤ 500. |
| FR-ORR-04 | Each review is linked to exactly one donation; one per party per donation; the reviewer cannot edit or delete it. |
| FR-ORR-05 | Average of the overall ratings of visible reviews, one decimal, with the count; "No ratings yet" when there are none. |
| FR-ORR-06 | Profiles list reviews newest first with date, ratings, comment and reviewer's current name. |
| FR-ORR-07 [C] | Any Approved account that can see a review may report it with a reason ≤ 500, creating a `Report` of type REVIEW. |
| FR-ORR-08 [C] | Only the two accounts of the donation may review it (CR-042). |
| FR-ORR-09 [C] | An administrator **keeps** or **removes** a reported review with a reason (hide and remove are merged, D-28). Removed reviews are visible only to administrators and leave the recalculated average; reviewer and reporter are notified. |

## 2.14 Organization Recognition and Advertising (ORA)

| ID | Requirement |
|---|---|
| FR-ORA-01 [C] | Per Donator and period: completed donations, totals per unit, estimated kg (§2.10 conversion; litres excluded), distinct charities served. |
| FR-ORA-02 [C] | Top-N Donators (default 10) for a month, quarter, year or custom period, visible to Approved accounts and administrators. |
| FR-ORA-08 [C] | Ranking score = Σ weight × criterion: completed donations ÷ the maximum among Donators; estimated kg ÷ maximum; consistency = weeks with ≥ 1 completed donation ÷ weeks in period; average rating ÷ 5 (0 if none). Default weights 30/30/20/20 (administrator-set, total 100). Ties: more completed donations, then earlier registration (D-29). |
| FR-ORA-03, 04, 06, 09 [C] | A **Placement** has an Approved organization, a label (Featured or Sponsored), a start date and an end date. Administrators create, edit and remove them; at most 5 active (a 6th is refused). They show on every Approved account's home and the Receiver browse screen, end automatically, and are hidden for restricted organizations. A suggestion panel offers the last completed month's top N with a "Feature" action (09.1). |
| FR-ORA-05 [C] | Badges are the contribution tags of §2.15. |
| FR-ORA-07 | Sponsored placements are labeled "Sponsored" and never affect rankings or tags. |

## 2.15 Organization Quality and Status Tags (OQST)

| Tag | Group | Applies to | Default criteria | Mode |
|---|---|---|---|---|
| Verified | Quality | Every Approved account | Account is Approved (derived, not stored) | Automatic |
| Highly Rated | Quality | Donators, Receivers | Average ≥ 4.5 and ≥ 5 visible reviews | Automatic |
| Premium | Quality | Donators | Average ≥ 4.5, ≥ 10 reviews, ≥ 20 completed donations | Recommended to administrators |
| Top Contributor | Contribution | Donators | In the top N of the last completed quarter (§2.14) | Automatic |

| ID | Requirement |
|---|---|
| FR-OQST-01–02 | Each tag has AR/EN name, description, icon, criteria, group and mode; administrators edit criteria and mode, applied at the next reassessment. |
| FR-OQST-03 [C] | Verified is shown for every Approved account (CR-044). Other tags are assigned automatically or recommended per their mode. Recommendations wait in a queue for administrator approval. |
| FR-OQST-04 | Tag name and icon appear on profiles, proposals, browse and listings. |
| FR-OQST-05 | Reassessment runs on the administrator-set schedule (daily, weekly or monthly; default monthly). |
| FR-OQST-06 [C] | An administrator may revoke a tag with a reason; a revoked tag is not re-assigned automatically until an administrator re-enables it. A tag whose criteria are no longer met is removed (automatic) or recommended for removal (recommended mode). The organization is notified when a tag is added or removed. |
| FR-OQST-07 | Quality and contribution tags are shown as separate groups with separate criteria. |

## 2.16 University and School Volunteer Requests (USVR)

**Model (D-18):** a charity publishes an **Opportunity** (FR-USVR-01's "volunteer request"); a Volunteer Provider submits an **Application** offering participants (D-04's "volunteer request"). No participant records.

| ID | Requirement |
|---|---|
| FR-USVR-01 [C] | An Approved Receiver creates an Opportunity: title (5–100), activity description (≤ 1000), responsibilities (≤ 1000), volunteers needed (1–500), location (Part I §5), date (not before today), start and end time (end after start, same day). Status Open. |
| FR-USVR-02 [C] | Optional required skills (≤ 300) and minimum age (5–99), shown on the Opportunity. |
| FR-USVR-03 [C] | Providers are institutional and independent accounts approved under §2.1. **03.2 [R]** representatives. |
| FR-USVR-04 [C] | Approved Volunteer Providers see Open, future opportunities of Approved charities, soonest first; text search; filters by date range and distance from their pin if set. |
| FR-USVR-05 [R] | Sharing with registered students — there are no student accounts (D-04). |
| FR-USVR-06 [C] | An Application holds participant count (1 to volunteers needed), note ≤ 500, the provider's contact name and phone (prefilled), and a required declaration that participants meet the skills and minimum age and that the provider holds any consents they need. An independent account needs a participant count ≥ 5 (`PARTICIPANTS_BELOW_MINIMUM`) and offers no more than that count. One Application per provider per Opportunity (06.3); none for Filled, Cancelled or past Opportunities. Status Pending. |
| FR-USVR-07 [C] | The charity sees applications to its own Opportunities (provider name, kind, count, note) and accepts or rejects them (optional reason); exceeding the number needed requires confirming a warning. Filled when accepted participants ≥ needed; back to Open if a withdrawal drops below it before the date. Providers may withdraw Pending or Accepted applications until the start time. After acceptance both see each other's contact name and phone (the charity's from its profile). |
| FR-USVR-08 [C] | Notifications per §2.8. |
| FR-USVR-09 [C] | Statuses Open, Filled, Completed, Cancelled. Open/Filled opportunities are editable before the date; date, time or location changes notify pending and accepted providers; volunteers needed cannot drop below the accepted count. Cancel (reason required) cancels and notifies all applications. Past opportunities leave browse and can only be Completed or Cancelled. |
| FR-USVR-10 [C] | After the end time the charity records an attended count (0 to offered) for every accepted application, then marks the Opportunity Completed. |
| FR-USVR-11 [C] | History per account: a charity's opportunities, a provider's applications with outcomes and attended counts; administrators see all. |
| FR-USVR-12 [C] | No participant personal data is stored; each party sees only its own opportunities or applications; contacts only after acceptance. |
| FR-USVR-13 [R] | Minor-identification and parental-consent workflow — removed (D-04); replaced by the declaration in 06 (legal check in Part VI). |

**Key acceptance criteria**
- AC-USVR-01: an independent account with participant count 4 cannot apply (`PARTICIPANTS_BELOW_MINIMUM`); after updating it to 6 it may apply for up to 6.
- AC-USVR-02: an Opportunity needing 20 with accepted applications of 12 and 8 becomes Filled; a withdrawal of 8 returns it to Open.

---

# Part III — Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-PERF-01–02 [C] | Screen data and search results within 3 s for 95% of requests under normal load. |
| NFR-PERF-03 [C] | Extraction from acceptance to end of Processing within 5 s for 95% (to be confirmed with the chosen AI provider). |
| NFR-PERF-04 [C] | Matching run within 1 min of the trigger commit (TR1–TR8). |
| NFR-PERF-05 | Notifications within 1 min of the triggering event. |
| NFR-SEC-01–02, 04–06 | Hashed and salted passwords (≥ 8, letter + digit); HTTPS only; 30-min idle sessions; lockout; file checks (GR-12). |
| NFR-SEC-03 [C] | Server-side access control by role, account type, status and ownership on every request (GR-02). |
| NFR-SEC-07 [C] | Parameterized queries, server-side validation, text rendered as plain text, token authentication (no cookies, so CSRF does not apply), tokens in secure device storage and stored hashed on the server. |
| NFR-PRIV-01–04 [C] | Only needed personal data; no participant data in volunteering (02); **03 [R]** minor data; nothing identifying is sent to the AI (04, §2.3, §2.5). |
| NFR-USAB-01–03 | Publish an offer in under 3 min without training; consistent navigation; errors in the user's language explaining the fix. |
| NFR-USAB-04 [C] | Usable on phone screens from 360 dp wide; tablets use the phone layout. |
| NFR-USAB-05 [C] | System text size up to 200%; contrast ≥ 4.5:1; controls labeled for TalkBack/VoiceOver. |
| NFR-REL-01–05 | 99% monthly availability; daily backups; recovery within 4 h; atomic multi-record operations; the app works without the AI. |
| NFR-SCAL-01–02 | 500 concurrent users; 10,000 organizations and 100,000 donations without redesign. |
| NFR-COMP-01–02 [C] | Android 10 or later and iOS 16 or later (D-35). |
| NFR-LOC-01–03 | UTF-8 everywhere; dates and numbers per language (BR-BIA-01); correct bidirectional text. |
| NFR-DATA-01–03 | Completed records not deletable; every status change logged; logs protected from modification. |
| NFR-AIQ-01 [C] | Extraction identifies item names and quantities correctly in ≥ 90% of a labeled set of at least 100 Arabic and 100 English descriptions (test before launch; Part VI). |
| NFR-AIQ-02–03 | No AI output acts without human confirmation (Drafts, proposals); every proposal shows an explanation (AI or template) and its components. |
| NFR-MAIN-01–03 | Separate code modules; parameters configurable without code (Part I §6); errors logged with time and context. |

---

# Part IV — Decision log

D-01–D-16 and the decisions of Modules 2.1–2.5 (DEC-*, contradictions C1–C11) stay in force as integrated above. New decisions:

| ID | Decision |
|---|---|
| D-17 | This document is the consolidated specification; the original FRS is updated from Part V. |
| D-18 | Charities publish Opportunities; providers submit Applications; independent providers need ≥ 5 participants. Resolves CR-045, which stated both directions; fits FR-USVR-01 and D-04. |
| D-19 | A donation is a Match with `confirmed_at` set (CR-034, 035, 090). |
| D-20 | Conversation and arrangement open at CONFIRMED; administrators enter only with an open report or Under Review (CR-028, 089). |
| D-21 | Arrangement dates are free of collection windows, not in the past, and for food not after expiry (CR-072). |
| D-22 | Handoff contacts are per party per donation; drivers are only contacts (CR-029). |
| D-23 | "Did not happen" answers and a no-confirmation limit send donations to Under Review so none stalls (CR-058, 069). |
| D-24 | "Extend 48 h" keeps Under Review, preserving BR-DCM-09 (conflict with FR-THC-06.8 resolved). |
| D-25 | Administrators may move Matched/Collected to Under Review when handling a report. |
| D-26 | One `Report` entity and queue for donation and review reports. |
| D-27 | One `AdminActionLog` for all administrator writes (replaces CR-040). |
| D-28 | Review moderation is Keep or Remove; hide is merged into remove. |
| D-29 | Ranking: estimated kg (litres excluded), weekly consistency, rating ÷ 5; weights 30/30/20/20. |
| D-30 | Tag defaults per §2.15; Verified derived from Approved (CR-044); revoked tags stay revoked until re-enabled. |
| D-31 | Featured and Sponsored are one Placement entity, at most 5 active, no payment (CR-043). |
| D-32 | Exports generated by the backend, shared through the phone (CR-036). |
| D-33 | Impact factors versioned by effective date; reports keep a snapshot (CR-037). |
| D-34 | Channels and event catalogue per §2.8, adding NEW_MESSAGE (CR-030–033). |
| D-35 | Android 10+ and iOS 16+; phone-first accessibility (CR-054, 055). |
| D-36 | Western digits in both languages; Eastern Arabic input accepted. |
| D-37 | CR-077, 082, 084, 086–091 (cross-module wording) integrated in §2.1–2.9. |
| D-38 | MR-1–MR-9: design decided by engineering judgment (§2.3, §2.5); defaults stay until validated (Part VI). D-11 is discharged for design only. |

---

# Part V — Traceability and change register

**Coverage.** Each original group FR-<MOD>-01…nn is covered in the Part II section of the same module (2.1 OVAM … 2.16 USVR) and every NFR in Part III; each sub-requirement is covered by the row of its parent ID (rows such as FR-ORA-03/04/06/09 cover all listed parents). **Removed IDs:** FR-OVAM-07, 07.1–07.3; FR-DCM-04.2; FR-CNM-02.2; FR-USVR-03.2, 05, 05.1, 13, 13.1–13.3; NFR-PRIV-03.

**Status of the change register (CR-001–CR-098).** Rows already final are integrated unchanged; every row that was Pending Revision is resolved here: CR-028–030, 072, 089 → §2.6 (D-20, 21, 22); CR-031–033 → §2.8 (D-34); CR-034, 035, 090 → §2.9 (D-19); CR-036–038, 070, 085, 091 → §2.10/2.11 (D-32, 33); CR-039–040 → §2.11 (D-27); CR-041 → §2.12; CR-042 → §2.13; CR-043 → §2.14 (D-31); CR-044 → §2.15 (D-30); CR-045–053 → §2.16 (D-18); CR-054–056 → Part III (D-35); CR-057 → Part III and Part VI (D-38); CR-058, 069, 084 → §2.7 (D-23–25); CR-077, 082, 086–088 → §2.1–2.4 (D-37). **All 98 rows have the status Ready to Update in Original FRS.**

**New change entries made in this document** (details in the cited sections): CR-099 FR-DCC (§2.6) · CR-100 FR-THC (§2.7) · CR-101 FR-NA, PFR-NA-01 (§2.8) · CR-102 FR-DHT (§2.9) · CR-103 FR-ITR (§2.10) · CR-104 FR-AM (§2.11) · CR-105 FR-BIA-03/04, BR-BIA-01 (§2.12) · CR-106 FR-ORR (§2.13) · CR-107 FR-ORA (§2.14) · CR-108 FR-OQST (§2.15) · CR-109 FR-USVR including removals (§2.16) · CR-110 NFR wording (Part III) · CR-111 BR-DCM-09 T10/T12 by ADMIN (D-25). Status: Ready to Update in Original FRS.

---

# Part VI — External validation still required

Conservative defaults are already in the requirements; none of these blocks development.

1. Legal registration documents and number formats per category, and how to verify independent volunteers (administrators judge case by case meanwhile).
2. Legal position on minors in volunteering in Jordan (the provider declaration of FR-USVR-06 applies meanwhile).
3. Food-safety rules beyond the expiry date (time since cooking, storage temperature, labeling).
4. Personal-data protection requirements for contact details, and the chosen AI provider's data terms.
5. Sources and values of impact factors and average weights; confirmation of 0.5 kg per meal.
6. AI validation with real data (D-38): extraction accuracy NFR-AIQ-01 (MR-7), masking sufficiency (MR-8), same-type accuracy for Arabic and mixed names (MR-2), weights, threshold 50 and offer-side tie-break (MR-1, MR-5), quantity and availability scoring (MR-3, MR-4), retry timings (MR-6), Arabic explanation quality (MR-9). Defaults apply until a pilot or labeled test set changes them through Settings.
7. Developer choices (D-16): AI provider, push service, hosting, database.
