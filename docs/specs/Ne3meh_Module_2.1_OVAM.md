# Module 2.1 — Organization Verification and Account Management (OVAM)
 
Version 1.2 · 2026-11-06 · Part A: FRS · Part B: Developer Specification
Markers: **[CHANGED]** differs from the original FRS · **[NEW]** added · **[REMOVED]** withdrawn · unmarked = unchanged from the original. **(v1.2)** = new or changed in this revision.
Decision IDs (D-xx), global assumptions (A-xx), conventions: `Ne3meh_Project_Decisions_and_Standards.md`. Original-FRS edits: `Ne3meh_FR_Change_Register.md`.
 
**What changed in v1.2**
- Name / registration-number changes by an Approved organization are now a **change request** (the account stays Approved). This replaces the v1.1 rule "Approved → Pending", which locked active organizations out, blocked document replacement, and left proposals in limbo.
- `AccountStatusLog` records the actor as **actor type + actor id**, so system events need no fake administrator. The administrator account model is stated.
- Suspending or deactivating an account cancels its pending proposals and pending change request **in the same database transaction**.
- Added: frontend/backend responsibilities, full screen specifications, validation and message catalogue, API examples, edge cases, and new requirements FR-OVAM-04.7, 05.4, 05.5, 06.6, PFR-OVAM-01.4 with acceptance criteria AC-OVAM-33 to 48.
---
 
# PART A — FRS
 
## 1. Purpose
 
Lets organizations (businesses, charities, schools, universities) and independent volunteers register, be verified by an administrator, log in, manage their profile, and be suspended or deactivated. It decides what every account is allowed to do on the platform.
 
## 2. Actors and permissions
 
| Role | View | Create | Edit | Delete |
|---|---|---|---|---|
| Visitor (not logged in) | Language switch, registration, login, password reset | Registration; password-reset request | — | — |
| Organization, **Pending** | Own account and status | — | Nothing (read-only while under review) | — |
| Organization, **Rejected** | Own account, rejection reason | — | Own registration data and document, then resubmit | — |
| Organization, **Approved** | Own account; public profile of other Approved organizations | One change request (name / registration number) at a time | Own profile (FR-OVAM-05); may cancel own pending change request | — |
| Organization, **Suspended / Deactivated** | Nothing (login refused) | — | — | — |
| **Administrator** | All organization accounts, submitted data, documents, status history, change requests | Nothing in this module (administrator accounts are created outside the app) | Account status (approve, reject, suspend, deactivate, reactivate); decide change requests | None |
 
Nobody deletes accounts (BR-OVAM-11).
 
## 3. Functional requirements
 
**PFR-OVAM-01 [NEW — proposed, replaces FR-OVAM-07]** The system shall have two kinds of account: organization accounts and administrator accounts.
- PFR-OVAM-01.1 The system shall give each organization (and each independent volunteer) exactly one account with one login and shall not support sub-users.
- PFR-OVAM-01.2 The system shall not provide any registration or in-app screen for creating administrator accounts; administrator accounts are created by the system owner outside the application. All administrators have the same permissions.
- PFR-OVAM-01.3 The system shall allow an email address to belong to at most one account.
- PFR-OVAM-01.4 **(v1.2)** The system shall not list administrator accounts among organizations, shall not show them as public profiles, and shall not allow any in-app action to change an administrator account's status.
**FR-OVAM-01 [CHANGED]** The system shall allow businesses, charities, schools, universities, and independent volunteers to register according to their category.
- FR-OVAM-01.1 **[CHANGED]** The system shall provide one registration screen on which the applicant selects a category (Business, Charity, School, University, Independent Volunteer); the fields shown depend on the category.
- FR-OVAM-01.2 **[CHANGED]** The system shall require: name, category, address, contact person name, email address, phone number, and password. It shall also require a registration or licence number and one supporting document for Business, Charity, School, and University; a map location for Business and Charity; and a participant count for Independent Volunteer.
- FR-OVAM-01.3 **[CHANGED]** The system shall reject a registration whose email address is not in a valid format or is already registered (case-insensitive), and shall create no account.
- FR-OVAM-01.4 The system shall set every new registration to "Pending Approval" and inform the applicant that the registration is under review.
- FR-OVAM-01.5 **[NEW]** The system shall derive the organization type from the category: Business → Donator; Charity → Receiver; School, University, Independent Volunteer → Volunteer Provider (institutional for School/University, independent for Independent Volunteer).
**FR-OVAM-02** The system shall allow administrators to review, approve, or reject organization registrations.
- FR-OVAM-02.1 The system shall show the administrator all submitted registration information and uploaded documents.
- FR-OVAM-02.2 The system shall require the administrator to enter a reason when rejecting a registration.
- FR-OVAM-02.3 **[CHANGED]** The system shall notify the organization of the decision by email and in-app notification, and by push notification when a device is registered.
- FR-OVAM-02.4 **[CHANGED]** The system shall allow a Rejected organization to correct its information and document and resubmit; resubmission sets the status to Pending Approval, and earlier rejection reasons stay in the history.
- FR-OVAM-02.5 **[NEW]** The system shall show the administrator the list of Pending Approval registrations, oldest first.
- FR-OVAM-02.6 **[NEW]** The system shall set the status to Approved when the administrator approves, and record the administrator and time.
- FR-OVAM-02.7 **[NEW]** The system shall accept an approve or reject decision only for an account that is still Pending Approval, and shall refuse it with a message if another administrator already decided.
**FR-OVAM-03 [CHANGED]** The system shall restrict platform activities to Approved accounts of the matching organization type.
- FR-OVAM-03.1 **[CHANGED]** The system shall prevent accounts whose status is not Approved from creating or publishing offers, requests, volunteer opportunities, and volunteer requests, and from browsing, messaging, and reviewing.
- FR-OVAM-03.2 The system shall display a message explaining why an action is unavailable when access is restricted.
- FR-OVAM-03.3 **[NEW]** The system shall allow only Donator accounts to create donation offers and only Receiver accounts to create donation requests. Volunteer-related permissions per account type are defined in Module 2.16.
**FR-OVAM-04** The system shall allow registered accounts to log in and manage their accounts. **[CHANGED: "authorized users" → "registered accounts"]**
- FR-OVAM-04.1 The system shall authenticate organization and administrator accounts with an email address and password.
- FR-OVAM-04.2 **[CHANGED]** The system shall lock an account for 15 minutes after 5 consecutive failed login attempts.
- FR-OVAM-04.3 **[CHANGED]** The system shall allow users to reset a forgotten password through a single-use link, valid for 1 hour, sent to their registered email.
- FR-OVAM-04.4 The system shall end a session after a period of inactivity (see NFR-SEC-04: 30 minutes).
- FR-OVAM-04.5 **[NEW]** The system shall allow a logged-in user to log out.
- FR-OVAM-04.6 **[NEW]** The system shall, after login, show Approved organizations their home screen, Pending and Rejected organizations their account-status screen, and administrators the admin home screen; it shall refuse login for Suspended and Deactivated accounts with a message stating the status.
- FR-OVAM-04.7 **[NEW] (v1.2)** The system shall refuse every request made with a session of an account that has since become Suspended or Deactivated, end that session, and state the reason for the refusal.
**FR-OVAM-05** The system shall allow organizations to update their profile and contact information.
- FR-OVAM-05.1 **[CHANGED] (v1.2)** The system shall allow an Approved organization to edit its description, address and map location, phone number, contact person, and logo (for independent volunteers also the name and the participant count), and shall allow a Rejected organization to edit all its registration data, including its category and supporting document.
- FR-OVAM-05.2 **[CHANGED] (v1.2)** The system shall require administrator approval when an Approved Business, Charity, School, or University changes its name or registration number: the change is submitted as a change request, the current values stay in effect until the administrator approves, and they stay unchanged if the administrator rejects. A new supporting document shall be required with a registration-number change. Independent volunteers may change their name without approval.
- FR-OVAM-05.3 **[NEW]** The system shall show other Approved organizations only the public profile (BR-OVAM-06) and shall show administrators all data.
- FR-OVAM-05.4 **[NEW] (v1.2)** The system shall show the administrator the list of pending change requests (oldest first) with current and requested values and the document, allow approving, or rejecting with a required reason, and notify the organization of the decision.
- FR-OVAM-05.5 **[NEW] (v1.2)** The system shall allow an organization to have at most one pending change request and to cancel it while it is pending.
**FR-OVAM-06** The system shall allow administrators to suspend or deactivate accounts when necessary.
- FR-OVAM-06.1 The system shall require the administrator to record a reason when suspending or deactivating an account.
- FR-OVAM-06.2 **[CHANGED] (v1.2)** The system shall prevent suspended or deactivated accounts from logging in, hide their active offers, requests, and opportunities from browsing and matching, and, in the same operation as the status change, cancel their pending match proposals and their pending change request. Confirmed donations keep their status; the other party can continue, and the confirmation time limits of FR-THC-06 apply if the restricted account cannot confirm.
- FR-OVAM-06.3 **[CHANGED]** The system shall allow administrators to reactivate a Suspended account (status becomes Approved); a Deactivated account cannot be reactivated.
- FR-OVAM-06.4 **[CHANGED]** The system shall notify the organization of an account status change by email; on reactivation it shall also send an in-app and push notification.
- FR-OVAM-06.5 **[NEW]** The system shall keep a Deactivated account's email address reserved so it cannot be used for a new registration.
- FR-OVAM-06.6 **[NEW] (v1.2)** The system shall refuse an administrator status change that is not allowed from the account's current status (BR-OVAM-02) and tell the administrator the current status.
**FR-OVAM-07 [REMOVED]** ~~The system shall support different permissions for organization owners, employees, and authorized representatives.~~ Sub-requirements FR-OVAM-07.1 to 07.3 are also removed. Reason: D-01 (one account per organization). Replaced by PFR-OVAM-01.
 
## 4. Business rules
 
**BR-OVAM-01 Category and type**
 
| Category | Organization type | Kind | Reg. number + document | Map location |
|---|---|---|---|---|
| Business | Donator | — | Required | Required |
| Charity | Receiver | — | Required | Required |
| School | Volunteer Provider | Institutional | Required | Optional |
| University | Volunteer Provider | Institutional | Required | Optional |
| Independent Volunteer | Volunteer Provider | Independent | Not required | Optional |
 
Category can be changed only while the account is Rejected (type and kind are derived again, and the completeness check at resubmission uses the new category). After approval it cannot be changed.
 
**BR-OVAM-02 Status transitions** (any other transition is refused with INVALID_STATUS) **(v1.2: "Approved → Pending" removed)**
 
| From → To | Trigger | By | Reason |
|---|---|---|---|
| (new) → Pending | Registration | Applicant | — |
| Pending → Approved | Approve | Admin | — |
| Pending → Rejected | Reject | Admin | Required |
| Rejected → Pending | Resubmit | Organization | — |
| Approved → Suspended | Suspend | Admin | Required |
| Suspended → Approved | Reactivate | Admin | Optional |
| Approved or Suspended → Deactivated | Deactivate | Admin | Required |
 
Reasons: not blank, up to 500 characters.
 
**BR-OVAM-03 What each status may do**
 
| Status | Log in | Use platform features | See own status | Edit own data |
|---|---|---|---|---|
| Pending | Yes | No | Yes | No |
| Rejected | Yes | No | Yes, with reason | Yes, then resubmit |
| Approved | Yes | Yes | Yes | Yes (BR-OVAM-12 for name / registration number) |
| Suspended | No | No | — | — |
| Deactivated | No | No | — | — |
 
**BR-OVAM-04 Field validation**
 
| Field | Rule |
|---|---|
| Name | Required, 2–100 characters |
| Description | Optional, up to 500 characters |
| Address | Required, up to 200 characters |
| Map location | Latitude −90 to 90, longitude −180 to 180 |
| Contact person name | Required, 2–100 characters |
| Email | Required, valid format, stored lowercase, unique |
| Phone | Required, optional leading "+", 8–15 digits |
| Registration / licence number | Where required (BR-OVAM-01): 3–50 characters. No format check (accepted formats are pending external verification; duplicates are left to administrator judgment) |
| Password | At least 8 characters with at least one letter and one digit (NFR-SEC-01) |
| Participant count | Independent Volunteer only; whole number, at least 1 |
| Preferred language | Arabic or English; defaults to the language selected when registering |
 
**BR-OVAM-05 Login, lock, session, reset**
1. A failed attempt counts only when the email exists and the password is wrong.
2. The 5th consecutive failure locks the account for 15 minutes and that attempt is answered with ACCOUNT_LOCKED. While locked, login is refused even with the correct password.
3. A successful login, or a successful password reset, sets the failure count to 0 and clears the lock.
4. Wrong-email and wrong-password responses are identical (no hint which was wrong).
5. A password-reset request always returns the same response, whether or not the email is registered. A new request invalidates earlier unused links. Password reset applies to all account statuses.
6. A session ends after 30 minutes without activity or on logout.
7. Registration logs the applicant in so that the status screen and push notifications work.
**BR-OVAM-06 Public profile.** Visible to other Approved organizations: name, organization type and kind, description, logo, contribution/quality tags (Module 2.15), average rating and review count (Module 2.13). Not visible: email, phone, contact person, registration number, address, map location, participant count, documents. Administrators see everything. A non-Approved account has no public profile.
 
**BR-OVAM-07 Notifications for account events**
 
| Event | Email | In-app | Push |
|---|---|---|---|
| Approved | Yes | Yes | Yes |
| Rejected (with reason) | Yes | Yes | Yes |
| Suspended (with reason) | Yes | No | No |
| Deactivated (with reason) | Yes | No | No |
| Reactivated | Yes | Yes | Yes |
| Change request approved **(v1.2)** | No | Yes | Yes |
| Change request rejected, with reason **(v1.2)** | No | Yes | Yes |
 
Suspended and Deactivated accounts cannot log in, so they are told only by email. Sending is done by Module 2.8; messages use the recipient's preferred language (FR-BIA-04.1). A change request cancelled by the system because of suspension or deactivation sends nothing extra (the suspension email covers it).
 
**BR-OVAM-08 Independent volunteer participants.** The account stores a participant count only (no names or profiles). The minimum of 5 participants for submitting a volunteer request is enforced by Module 2.16, which reads the count at the moment of submission (D-04).
 
**BR-OVAM-09 Files** (supporting document, change-request document, logo)
- Supporting and change-request document: one file, PDF, JPG, or PNG, up to 5 MB. Logo: one file, JPG or PNG, up to 5 MB.
- The file type is decided from the file's content, not its name or the type the app declares. Type and size are checked before the file is stored (NFR-SEC-06).
- A replacement takes effect only after the whole new file is stored; an interrupted upload leaves the previous file unchanged.
**BR-OVAM-10 Email.** The email is the login identity. It cannot be changed in this version.
 
**BR-OVAM-11 Retention and actors.** Accounts are never deleted. Every status change is logged with the actor (administrator, the organization itself, or the system), time, from/to status, and reason; log entries cannot be edited or deleted (NFR-DATA-02, NFR-DATA-03).
 
**BR-OVAM-12 Change requests (v1.2)**
1. Applies to Approved Business, Charity, School, University. (Independent volunteers change their name directly; Rejected accounts edit directly.)
2. A request contains a new name, a new registration number, or both, and at least one must differ from the current value. A registration-number change requires a document; a name-only change may include one.
3. At most one request is Pending per account. Statuses: Pending, Approved, Rejected, Cancelled.
4. While Pending, the current values stay in effect everywhere (profiles, proposals, reviews). On approval the new values replace them and the new document replaces the registration document. On rejection (reason required) nothing changes.
5. The organization may cancel its Pending request. Suspension or deactivation cancels it automatically; the actor is recorded as the system. Reactivation does not restore it.
6. Each decision records who decided: administrator, organization, or system.
**BR-OVAM-13 Administrator accounts (v1.2).** Stored in the same table as organization accounts with role ADMIN, status always Approved, and only email, password, display name, and preferred language filled. They are created and removed by the system owner outside the application. They log in, lock, reset passwords, and expire sessions exactly like organizations. They never appear in organization lists or public profiles, and no endpoint can change their status.
 
**BR-OVAM-14 Repeated and concurrent actions (v1.2).** Every state-changing action is checked against the current stored status at the moment it runs. If the status no longer allows it (for example another administrator already decided), the action is refused with INVALID_STATUS and the current status; nothing is changed twice.
 
## 5. Data
 
Entities owned: **Account**, **AccountStatusLog**, **ProfileChangeRequest** (v1.2), **PasswordResetToken** (fields in Part B, section 2).
Read by other modules: `Account.status`, `org_type`, `kind`, `name`, `participant_count`, `preferred_language`.
 
## 6. Acceptance criteria
 
| ID | Given / When / Then | Traces to |
|---|---|---|
| AC-OVAM-01 | Given an email already used by any account (any status), when someone registers with it in any letter case, then registration is refused with EMAIL_TAKEN and no account is created. | PFR-OVAM-01.3, FR-OVAM-01.3, 06.5 |
| AC-OVAM-02 | Given a complete valid Business registration with a PDF document, when submitted, then an account exists with type Donator, status Pending Approval, and the applicant sees the "under review" message. | FR-OVAM-01.1, 01.2, 01.4, 01.5 |
| AC-OVAM-03 | Given a Charity, School, or University registration missing the registration number or document, when submitted, then it is refused with field errors and no account is created. | FR-OVAM-01.2 |
| AC-OVAM-04 | Given an Independent Volunteer registration with no number or document and participant count 3, when submitted, then an account is created (type Volunteer Provider, kind Independent, Pending). With participant count 0 or non-numeric, it is refused. | FR-OVAM-01.2, 01.5, BR-OVAM-08 |
| AC-OVAM-05 | Given an invalid email format, a phone outside 8–15 digits, or a password with no digit, when submitted, then each is refused with its own field error. | FR-OVAM-01.2, 01.3, BR-OVAM-04 |
| AC-OVAM-06 | Given a registration request that contains an administrator role or status value, when submitted, then the account is created as an ordinary Pending organization account. | PFR-OVAM-01.2 |
| AC-OVAM-07 | Given two Pending registrations, when an administrator opens the list, then the older one is first; opening one shows all submitted data and the document. | FR-OVAM-02.1, 02.5 |
| AC-OVAM-08 | Given a Pending account, when an administrator approves it, then the status is Approved, the administrator and time are logged, and the organization receives email, in-app, and push notifications within 1 minute. | FR-OVAM-02.3, 02.6 |
| AC-OVAM-09 | Given a Pending account, when an administrator rejects it with no reason, then the action is refused; with a reason, the status is Rejected and the organization sees that reason. | FR-OVAM-02.2, 02.3 |
| AC-OVAM-10 | Given a Rejected organization, when it corrects its data (including a different category and a new document) and resubmits, then the status is Pending and the history shows both the rejection and the resubmission. If the new category needs a number or document that is missing, resubmission is refused. | FR-OVAM-02.4, 05.1, BR-OVAM-01 |
| AC-OVAM-11 | Given two administrators open the same Pending account, when the first approves and the second then rejects, then the second action is refused with INVALID_STATUS and the status stays Approved. | FR-OVAM-02.7, BR-OVAM-14 |
| AC-OVAM-12 | Given a Pending or Rejected account, when it tries to create an offer, request, or opportunity, or to browse, then the action is refused with ACCOUNT_NOT_APPROVED and the app shows why. | FR-OVAM-03.1, 03.2 |
| AC-OVAM-13 | Given an Approved Receiver, when it tries to create an offer, then it is refused; given an Approved Donator, when it tries to create a donation request, then it is refused. | FR-OVAM-03.3 |
| AC-OVAM-14 | Given valid credentials, when an Approved organization, a Pending organization, and an administrator each log in, then they reach the home screen, the status screen, and the admin home respectively. | FR-OVAM-04.1, 04.6 |
| AC-OVAM-15 | Given an unknown email and a wrong password for a known email, when each logs in, then the response is the same INVALID_CREDENTIALS. | FR-OVAM-04.1, BR-OVAM-05 |
| AC-OVAM-16 | Given 5 consecutive wrong passwords, then the 5th is answered with ACCOUNT_LOCKED; when the correct password is used within 15 minutes, login is still refused; after 15 minutes it succeeds. Given 4 failures followed by a success, then 4 more failures do not lock. This also applies to administrators. | FR-OVAM-04.2 |
| AC-OVAM-17 | Given a password-reset request, when the email is registered or not, then the response is identical; the registered user receives a link; using it sets a new password and clears any lock; reusing it, using it after 1 hour, or using a weak password fails. A second request makes the first link invalid. | FR-OVAM-04.3 |
| AC-OVAM-18 | Given 30 minutes without activity, when any request is made, then it fails with SESSION_EXPIRED and the user must log in again. | FR-OVAM-04.4 |
| AC-OVAM-19 | Given a logged-in user, when they log out, then the session no longer works. | FR-OVAM-04.5 |
| AC-OVAM-20 | Given Suspended or Deactivated accounts, when they log in with the correct password, then login is refused with a message stating the status. | FR-OVAM-04.6, 06.2 |
| AC-OVAM-21 | Given an Approved organization, when it edits phone, description, address, contact person, or logo, then the changes are saved; given an Approved independent volunteer, name and participant count are also saved. Given a Pending organization, when it tries to edit, then it is refused. | FR-OVAM-05.1 |
| AC-OVAM-22 | Given an Approved business, when it tries to change its name or registration number directly (not through a change request), then the change is refused with USE_CHANGE_REQUEST. Given an Approved independent volunteer, when it changes its name, then it is saved at once with no approval. | FR-OVAM-05.1, 05.2 |
| AC-OVAM-23 | Given Approved organizations A and B, when A views B's profile, then A sees name, type, description, logo, tags, and rating but not email, phone, contact person, address, or registration number. If B is Suspended, A gets not found. | FR-OVAM-05.3, BR-OVAM-06 |
| AC-OVAM-24 | Given an Approved account, when an administrator suspends it without a reason, then it is refused; with a reason, the status is Suspended and the reason is logged. | FR-OVAM-06.1 |
| AC-OVAM-25 | Given a Suspended account with an Available offer and a pending proposal, when another organization browses, then the offer is not shown and is not matched; the proposal is already cancelled when the suspension takes effect; a confirmed donation keeps its status. | FR-OVAM-06.2 |
| AC-OVAM-26 | Given a Suspended account, when an administrator reactivates it, then it becomes Approved; given a Deactivated account, reactivation is refused. | FR-OVAM-06.3 |
| AC-OVAM-27 | Given suspension, then the organization receives an email with the reason and no push or in-app message; given reactivation, it receives email, in-app, and push. | FR-OVAM-06.4, BR-OVAM-07 |
| AC-OVAM-28 | Given a Suspended account, when an administrator deactivates it with a reason, then it becomes Deactivated and its email still cannot register again. | FR-OVAM-06.1, 06.5 |
| AC-OVAM-29 | Given a 6 MB logo or a GIF logo, when uploaded, then it is refused with FILE_TOO_LARGE or FILE_TYPE_NOT_ALLOWED. A file renamed to ".pdf" whose content is not a PDF is refused. | BR-OVAM-09, NFR-SEC-06 |
| AC-OVAM-30 | Given a Pending account, when an administrator suspends it, then the action is refused with INVALID_STATUS and the response states the current status (PENDING). | FR-OVAM-06.6, BR-OVAM-02 |
| AC-OVAM-31 | Given any status change, then a log entry exists with from/to status, actor type, actor, time, and reason where required, and it cannot be edited or deleted. | BR-OVAM-11, NFR-DATA-02 |
| AC-OVAM-32 | Given the application, then no screen or endpoint exists to add, invite, or manage other users under an organization account. | PFR-OVAM-01.1, FR-OVAM-07 [REMOVED] |
| AC-OVAM-33 | Given an Approved business, when it submits a change request with a new name, then the request is Pending, the account stays Approved, and the old name is still shown everywhere. A second request is refused with CHANGE_REQUEST_PENDING; after the first is cancelled, a new one is accepted. | FR-OVAM-05.2, 05.5, BR-OVAM-12 |
| AC-OVAM-34 | Given an Approved charity, when it submits a change request with a new registration number and no document, then it is refused with DOCUMENT_REQUIRED; a request that changes nothing is refused with CHANGE_NOTHING_CHANGED. | FR-OVAM-05.2, BR-OVAM-12 |
| AC-OVAM-35 | Given a pending change request, when an administrator approves it, then the new values and document replace the old ones and the organization gets in-app and push notifications; when an administrator rejects it without a reason, it is refused; with a reason, nothing changes and the organization sees the reason. | FR-OVAM-05.4, BR-OVAM-07 |
| AC-OVAM-36 | Given a pending change request, when the organization cancels it while an administrator approves it at the same moment, then exactly one succeeds and the other gets INVALID_STATUS. | FR-OVAM-05.5, BR-OVAM-14 |
| AC-OVAM-37 | Given an Approved account with a pending proposal and a pending change request, when an administrator suspends it, then the status, the cancelled proposals, and the cancelled change request (decided by "system") are all saved together; if cancelling the proposals fails, the account stays Approved. | FR-OVAM-06.2, BR-OVAM-12 |
| AC-OVAM-38 | Given an Approved organization logged in on a phone, when an administrator suspends it and the app then makes any request, then the request is refused with ACCOUNT_SUSPENDED, the session is ended, and the app shows the login screen with that message. | FR-OVAM-04.7 |
| AC-OVAM-39 | Given an administrator account id, when an administrator calls suspend, deactivate, reject, approve, or reactivate on it, or opens it from the accounts list or as a public profile, then the response is NOT_FOUND and nothing changes. | PFR-OVAM-01.4 |
| AC-OVAM-40 | Given an Approved organization, when it uploads a replacement registration document directly, then it is refused with NOT_EDITABLE_IN_STATUS (documents change only through resubmission or a change request). | FR-OVAM-02.4, 05.2 |
| AC-OVAM-41 | Given an upload of a logo or document is interrupted (connection lost), when the user retries, then no partial file exists, the previous file is unchanged until a complete upload succeeds, and the retry works. | BR-OVAM-09 |
| AC-OVAM-42 | Given the connection is lost after the server created the account but before the app received the response, when the user taps Register again with the same data, then no second account is created and the app shows the EMAIL_TAKEN message with a "Log in" action. | FR-OVAM-01.3, BR-OVAM-14, Part B S2 |
| AC-OVAM-43 | Given the registration form, when a field loses focus with an invalid value, then its message appears under it; when Register is tapped with any invalid field, no request is sent and the first invalid field is focused. | FR-OVAM-01.2, Part B G10, S2 |
| AC-OVAM-44 | Given any submit button, when it is tapped, then it shows a spinner and is disabled until the response arrives, and a second tap sends no second request. | BR-OVAM-14, Part B G1 |
| AC-OVAM-45 | Given no connection, when a request is sent or a screen loads, then the app shows "Couldn't reach the server…" with a Retry action and keeps everything the user entered. | Part B G3, G4 |
| AC-OVAM-46 | Given the registration form, when the applicant switches to Independent Volunteer, then registration number and document are hidden and cleared, participant count appears, and name, email, phone, address, and password stay filled. | FR-OVAM-01.1, BR-OVAM-01 |
| AC-OVAM-47 | Given reject, suspend, or deactivate, when the administrator taps it, then a reason dialog opens with Confirm disabled until the reason is not blank; approve, reactivate, log out, cancel-change-request, and submit-change-request each ask for confirmation. | FR-OVAM-02.2, 06.1, Part B G7 |
| AC-OVAM-48 | Given a request that bypasses the app (an organization calling an administrator endpoint, a Pending account calling a feature endpoint, a Rejected account calling a change-request endpoint), when sent, then the backend refuses it with FORBIDDEN or ACCOUNT_NOT_APPROVED. | NFR-SEC-03, FR-OVAM-03.1 |
 
## 7. Settled decisions and assumptions
 
**Decisions applied**
 
| ID | Decision | Source |
|---|---|---|
| DEC-OVAM-01 | FR-OVAM-07 removed; replaced by PFR-OVAM-01 | D-01, D-03 |
| DEC-OVAM-02 | Independent Volunteer is a registration category with type Volunteer Provider, kind Independent | D-02, D-04 |
| DEC-OVAM-03 | Contact details stay private; public profile limited to BR-OVAM-06 | D-06 |
| DEC-OVAM-04 | Lock 15 minutes after 5 failures | Q6 |
| DEC-OVAM-05 | Everything, including admin screens, is in the mobile app | D-13 |
 
**Assumptions (this module)**
 
| ID | Assumption |
|---|---|
| A-OVAM-01 | "Valid email" means valid format and unique; there is no email-confirmation step. The applicant is logged in right after registering. |
| A-OVAM-02 | Independent volunteers also need administrator approval, without a document or registration number. How administrators verify them is pending external verification. |
| A-OVAM-03 | The participant count is self-declared and not verified. |
| A-OVAM-04 | Pending accounts are read-only; Rejected accounts can edit and resubmit. |
| A-OVAM-05 | Deactivation is permanent. Deactivation is allowed only from Approved or Suspended. |
| A-OVAM-06 | **(v1.2, replaces v1.1)** Name / registration-number changes are change requests; the account stays Approved. A registration-number change requires a new document; a name-only change may include one. |
| A-OVAM-07 | Email cannot be changed. |
| A-OVAM-08 | Registration numbers are not checked for uniqueness. |
| A-OVAM-09 | Field lengths and the 500-character reason limit are working values (BR-OVAM-04). |
| A-OVAM-10 | Administrators are created and removed by the system owner outside the app; they cannot be suspended or deactivated in this version. |
| A-OVAM-11 | Suspended and Deactivated accounts are told only by email (BR-OVAM-07). |
| A-OVAM-12 | A Rejected applicant may change category (otherwise a wrongly chosen category would trap the email address); an Approved account may not. |
| A-OVAM-13 | **(v1.2, replaces v1.1)** A document is replaced only by a Rejected account (before resubmitting) or through a change request. |
| A-OVAM-14 | **(v1.2)** Registration does not ask for a description; it is added later in the profile. |
| A-OVAM-15 | **(v1.2)** Client request timeout is 30 seconds (120 seconds for uploads). The app keeps no unsaved data across a session expiry, except the registration form while the app stays open. |
| A-OVAM-16 | **(v1.2)** The app sends a reset link that opens the app (deep link). If it cannot open the app, the user requests a new link from the phone. |
| A-OVAM-17 | **(v1.2)** Password reset does not end other active sessions. |
| A-OVAM-18 | **(v1.2)** The administrator landing screen is the review queue (S8) until Module 2.11 defines the dashboard. |
 
**Open external matters:** accepted document types per category; verification of independent volunteers. **AI-expert matters in this module:** none.
 
---
 
# PART B — DEVELOPER SPECIFICATION
 
**Design notes (why it looks like this)**
- **One `Account` table for everyone** (organizations, independent volunteers, admins). Type, kind, and status are columns.
- **Status is the gate.** Every request checks the account's current status on the backend. Other modules never store a copy of status; they ask "is this account Approved?" when they query (SR-08).
- **Change request instead of "back to Pending".** An approved organization keeps working while the administrator reviews a new name or registration number. One small table replaces several special cases.
- **Append-only status log** with an explicit actor (administrator, the organization itself, or the system).
- **Error codes, not text.** The backend returns codes (`EMAIL_TAKEN`); the app shows the Arabic or English message.
## 1. Frontend and backend responsibilities
 
The backend is the only authority. The app's checks exist for speed and clarity; the backend repeats every one.
 
| Concern | Mobile app does | Backend must enforce (even if the app is bypassed) |
|---|---|---|
| Field validation | Instant checks (required, length, format, file type/size) and inline messages | Re-validate every field and file with the same rules; return field error codes |
| Who may do what | Hides or disables actions the user cannot use; routes by status | Authenticate every request, read the account's current status and role, apply the status gate, role, and type checks (section 8) |
| Account status | Shows the status screen when told `ACCOUNT_NOT_APPROVED`; logs out on `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` | Status read from storage on every request; never taken from the app |
| Role, status, type fields | Never sends them | Ignores `role`, `status`, `org_type`, `kind` on registration; rejects them on updates (`FIELD_NOT_EDITABLE`) |
| Login attempts and lock | Shows messages and a countdown | Counts failures, locks for 15 minutes, refuses logins while locked |
| Session | Stores the token in secure storage, sends it with each request, clears it and opens the login screen on 401 | Issues the token, expires it after 30 minutes without use, ends it on logout and on suspension |
| Passwords | Never stores or logs them; shows a strength hint | Hashes and salts; enforces the password rule; reset tokens stored hashed |
| Files | Picks the file, pre-checks size and type, shows progress, allows cancel | Enforces the 5 MB limit while receiving, decides the type from content, stores the file only when complete |
| Duplicates and races | Disables the button while a request runs | Conditional updates and unique constraints (BR-OVAM-14); one pending change request per account |
| Language | Renders Arabic/English text and right-to-left layout from codes | Returns codes plus an English fallback message; emails and push in the recipient's language |
| Notifications | Shows push and the in-app list | Decides recipients and sends (Module 2.8) |
| Administrator functions | Shows buttons by status | Requires role ADMIN, a valid transition, and a target that is an organization account |
 
## 2. Data model
 
```mermaid
erDiagram
  ACCOUNT ||--o{ ACCOUNT_STATUS_LOG : "history"
  ACCOUNT ||--o{ PROFILE_CHANGE_REQUEST : "submits"
  ACCOUNT ||--o{ PASSWORD_RESET_TOKEN : "requests"
```
 
```mermaid
stateDiagram-v2
  [*] --> Pending : register
  Pending --> Approved : admin approves
  Pending --> Rejected : admin rejects (reason)
  Rejected --> Pending : resubmit
  Approved --> Suspended : admin (reason)
  Suspended --> Approved : admin reactivates
  Approved --> Deactivated : admin (reason)
  Suspended --> Deactivated : admin (reason)
```
 
Change request status: `PENDING → APPROVED | REJECTED | CANCELLED` (final).
 
**Account**
 
| Field | Type | Rules |
|---|---|---|
| id | UUID | PK |
| role | enum ORG, ADMIN | Required |
| email | text | Required, unique (stored lowercase) |
| password_hash | text | Required; hashed and salted (NFR-SEC-01) |
| category | enum BUSINESS, CHARITY, SCHOOL, UNIVERSITY, INDEPENDENT_VOLUNTEER | Null for ADMIN; changeable only while REJECTED |
| org_type | enum DONATOR, RECEIVER, VOLUNTEER_PROVIDER | Null for ADMIN; derived from category |
| kind | enum INSTITUTIONAL, INDEPENDENT | Only for VOLUNTEER_PROVIDER; derived |
| status | enum PENDING, APPROVED, REJECTED, SUSPENDED, DEACTIVATED | Required; ADMIN is always APPROVED |
| name | text(100) | Required for ORG; display name for ADMIN |
| registration_number | text(50) | Required for BUSINESS, CHARITY, SCHOOL, UNIVERSITY |
| description | text(500) | Optional |
| address_text | text(200) | Required (ORG) |
| latitude, longitude | decimal | Required for BUSINESS, CHARITY; optional otherwise |
| contact_person_name | text(100) | Required (ORG) |
| phone | text | Required (ORG) |
| logo_file | file reference | Optional |
| registration_document | file reference | Required where BR-OVAM-01 says so |
| participant_count | integer | Required for INDEPENDENT_VOLUNTEER, ≥ 1 |
| preferred_language | enum AR, EN | Required |
| failed_login_count | integer | Default 0 |
| locked_until | timestamp | Null when not locked |
| created_at, updated_at | timestamp | Required |
 
**Administrator account model.** `role = ADMIN`, `status = APPROVED`, filled: `email`, `password_hash`, `name`, `preferred_language`, lock fields, timestamps. Every other organization field is null (the storage rules above are checked: ORG rows need their required fields; ADMIN rows must leave them null). The system owner inserts the row with an initial password through a script or database tool outside the app. All administrators have equal rights. No endpoint changes an administrator's status, and every administrator-facing list and lookup filters on `role = ORG`.
 
**AccountStatusLog** (append-only) **(v1.2 actor correction)**
 
| Field | Type | Rules |
|---|---|---|
| id | UUID | PK |
| account_id | UUID | FK → Account, required (the account whose status changed) |
| from_status | enum | Null for registration |
| to_status | enum | Required |
| event | enum REGISTERED, APPROVED, REJECTED, RESUBMITTED, SUSPENDED, DEACTIVATED, REACTIVATED | Required |
| reason | text(500) | Required for REJECTED, SUSPENDED, DEACTIVATED; optional for REACTIVATED |
| actor_type | enum ADMIN, ORGANIZATION, SYSTEM | Required |
| actor_id | UUID | FK → Account. ADMIN: the administrator. ORGANIZATION: the same as `account_id`. SYSTEM: **null** |
| created_at | timestamp | Required |
 
Who writes which event: REGISTERED and RESUBMITTED → ORGANIZATION; APPROVED, REJECTED, SUSPENDED, DEACTIVATED, REACTIVATED → ADMIN. No current account-status event is SYSTEM; the value is available for automatic status changes added later, so no fake administrator is ever needed.
 
**ProfileChangeRequest** (v1.2)
 
| Field | Type | Rules |
|---|---|---|
| id | UUID | PK |
| account_id | UUID | FK → Account |
| requested_name | text(100) | Optional |
| requested_registration_number | text(50) | Optional; at least one requested value required and different from the current one |
| document_file | file reference | Required when `requested_registration_number` is set |
| status | enum PENDING, APPROVED, REJECTED, CANCELLED | Required |
| reason | text(500) | Required when REJECTED |
| created_at | timestamp | Required |
| decided_at | timestamp | Null while PENDING |
| decided_by_type | enum ADMIN, ORGANIZATION, SYSTEM | Null while PENDING. ADMIN: approve/reject. ORGANIZATION: cancel. SYSTEM: automatic cancel on suspension/deactivation |
| decided_by_id | UUID | FK → Account; null for SYSTEM and while PENDING |
 
Rule: at most one PENDING row per `account_id` (a unique index limited to PENDING rows).
 
**PasswordResetToken**
 
| Field | Type | Rules |
|---|---|---|
| id | UUID | PK |
| account_id | UUID | FK → Account |
| token_hash | text | Only the hash is stored |
| expires_at | timestamp | Creation time + 1 hour |
| used_at | timestamp | Null until used |
 
Indexes: unique `Account.email`; `Account.status`; `ProfileChangeRequest.status` (admin queue).
 
## 3. API contract
 
**Conventions**
- Base path `/api/v1`. JSON (UTF-8); file uploads as `multipart/form-data`. Timestamps are ISO 8601 UTC. IDs are UUIDs.
- **Authentication:** `Authorization: Bearer <session.token>` on every endpoint except those marked Public. Sessions expire after 1800 seconds without use.
- **Error body** (all errors):
```json
{ "error": { "code": "VALIDATION_ERROR", "message": "One or more fields are invalid.",
             "fields": [ { "field": "email", "code": "EMAIL_INVALID" } ] } }
```
`message` is an English fallback; the app shows its own text for `code` (section 5). `fields` appears only on `VALIDATION_ERROR`.
- **Errors every authenticated endpoint can return:** 401 `UNAUTHENTICATED`, 401 `SESSION_EXPIRED`, 403 `FORBIDDEN` (wrong role), 403 `ACCOUNT_NOT_APPROVED` (status gate), 403 `ACCOUNT_SUSPENDED`, 403 `ACCOUNT_DEACTIVATED` (session is ended), 500 `SERVER_ERROR`.
- **File upload rules** (BR-OVAM-09): one file per request in the part named below; max 5 MB; allowed types decided from content; over-size → 413 `FILE_TOO_LARGE`; wrong type → 415 `FILE_TYPE_NOT_ALLOWED`; missing → 400 `VALIDATION_ERROR` with `DOCUMENT_REQUIRED`. An interrupted request stores nothing.
**Account object** (returned by most endpoints; `null` fields omitted here for brevity are returned as `null`)
```json
{ "id": "3f2b8c1e-0a44-4d7e-9b1a-5c6d7e8f9a01", "role": "ORG", "email": "sara@alamal.example",
  "category": "BUSINESS", "org_type": "DONATOR", "kind": null, "status": "APPROVED",
  "name": "Al-Amal Restaurant", "registration_number": "123456", "description": null,
  "address_text": "12 Rainbow St, Amman", "latitude": 31.9539, "longitude": 35.9106,
  "contact_person_name": "Sara Khaled", "phone": "+962791234567",
  "logo_url": null, "has_document": true, "participant_count": null, "preferred_language": "EN",
  "last_decision": { "event": "REJECTED", "reason": "Licence unreadable", "at": "2026-11-06T09:30:00Z" },
  "pending_change_request": { "id": "…", "requested_name": "Al-Amal Foods", "requested_registration_number": null,
                              "created_at": "2026-11-07T10:00:00Z" },
  "created_at": "2026-11-06T08:00:00Z" }
```
`last_decision` is filled only while status is REJECTED; `pending_change_request` only when one is pending.
 
### Public and session endpoints
 
**1. `POST /auth/register`** — Public · multipart · FR: PFR-OVAM-01.2, 01.3, FR-OVAM-01.1–01.5
```
category=BUSINESS            name=Al-Amal Restaurant        registration_number=123456
address_text=12 Rainbow St, Amman   latitude=31.9539   longitude=35.9106
contact_person_name=Sara Khaled     email=Sara@AlAmal.example   phone=+962791234567
password=Secret123           preferred_language=EN          document=<file licence.pdf>
```
Independent Volunteer sends `participant_count=6` and no `registration_number`, `document`. Unknown or forbidden parts (`role`, `status`) are ignored.
**201**
```json
{ "account": { "id": "3f2b…", "status": "PENDING", "org_type": "DONATOR", "email": "sara@alamal.example", "…": "…" },
  "session": { "token": "eyJ…", "idle_timeout_seconds": 1800 } }
```
Errors: 400 `VALIDATION_ERROR` (field codes `FIELD_REQUIRED`, `LENGTH_INVALID`, `EMAIL_INVALID`, `PHONE_INVALID`, `PASSWORD_WEAK`, `LOCATION_REQUIRED`, `LOCATION_INVALID`, `PARTICIPANTS_INVALID`, `DOCUMENT_REQUIRED`, `CATEGORY_INVALID`) · 409 `EMAIL_TAKEN` · 413 `FILE_TOO_LARGE` · 415 `FILE_TYPE_NOT_ALLOWED`.
 
**2. `POST /auth/login`** — Public · FR-OVAM-04.1, 04.2, 04.6, 06.2
```json
{ "email": "sara@alamal.example", "password": "Secret123" }
```
**200**
```json
{ "session": { "token": "eyJ…", "idle_timeout_seconds": 1800 },
  "account": { "id": "3f2b…", "role": "ORG", "org_type": "DONATOR", "kind": null, "status": "APPROVED", "name": "Al-Amal Restaurant" } }
```
Errors: 400 `VALIDATION_ERROR` (missing fields) · 401 `INVALID_CREDENTIALS` · 423 `ACCOUNT_LOCKED`
```json
{ "error": { "code": "ACCOUNT_LOCKED", "message": "Too many failed attempts.", "locked_until": "2026-11-06T16:15:00Z" } }
```
· 403 `ACCOUNT_SUSPENDED` · 403 `ACCOUNT_DEACTIVATED` (only after the correct password).
 
**3. `POST /auth/logout`** — Authenticated (any status) · FR-OVAM-04.5 · no body · **204**.
 
**4. `POST /auth/password-reset/request`** — Public · FR-OVAM-04.3
```json
{ "email": "sara@alamal.example" }
```
**202** `{}` — always, registered or not. Error: 400 `VALIDATION_ERROR` (`EMAIL_INVALID`) only for a malformed address.
 
**5. `POST /auth/password-reset/confirm`** — Public · FR-OVAM-04.3
```json
{ "token": "9d1f…", "new_password": "NewSecret456" }
```
**204**. Errors: 400 `INVALID_OR_EXPIRED_TOKEN` (used, expired, replaced, or unknown) · 400 `VALIDATION_ERROR` (`PASSWORD_WEAK`).
 
### Own account endpoints
 
**6. `GET /me`** — Authenticated, status Pending / Rejected / Approved · FR-OVAM-04.6, 02.4 · **200** `{ "account": { …Account object… } }`.
 
**7. `PATCH /me`** — Status Approved or Rejected · FR-OVAM-05.1, 05.2 · partial update; `null` clears an optional field.
```json
{ "description": "Family restaurant since 1998", "phone": "+962791112233", "address_text": "14 Rainbow St, Amman" }
```
Which fields each account may change directly:
 
| Field | Approved | Rejected |
|---|---|---|
| description, address_text, latitude, longitude, phone, contact_person_name | Yes | Yes |
| participant_count | Independent only | Independent only |
| name | Independent only (others → `USE_CHANGE_REQUEST`) | Yes |
| registration_number | No (`USE_CHANGE_REQUEST`) | Yes |
| category | No (`FIELD_NOT_EDITABLE`) | Yes (type and kind re-derived) |
| email, role, status, org_type, kind | No (`FIELD_NOT_EDITABLE`) | No |
 
**200** `{ "account": { … } }`. Errors: 400 `VALIDATION_ERROR` · 400 `FIELD_NOT_EDITABLE` · 400 `USE_CHANGE_REQUEST` · 403 `NOT_EDITABLE_IN_STATUS` (Pending).
 
**8. `PUT /me/logo`** — Status Approved or Rejected · multipart part `file` (JPG/PNG ≤ 5 MB) · FR-OVAM-05.1 · **200** `{ "logo_url": "https://…/logo/3f2b….png" }`. Errors 413, 415, 403 `NOT_EDITABLE_IN_STATUS`.
 
**9. `PUT /me/document`** — Status **Rejected only** · multipart part `file` (PDF/JPG/PNG ≤ 5 MB) · FR-OVAM-02.4 · **200** `{ "has_document": true }`. Errors 413, 415, 403 `NOT_EDITABLE_IN_STATUS` (this is the answer for Approved and Pending).
 
**10. `POST /me/resubmit`** — Status Rejected · FR-OVAM-02.4 · no body · **200** `{ "account": { "status": "PENDING", … } }`. Errors: 400 `VALIDATION_ERROR` (anything required for the current category is missing, e.g. `DOCUMENT_REQUIRED`) · 409 `INVALID_STATUS`.
 
**20. `POST /me/change-requests`** — Status Approved; categories Business, Charity, School, University · multipart · FR-OVAM-05.2 (v1.2)
```
requested_name=Al-Amal Foods     requested_registration_number=654321     document=<file new-licence.pdf>
```
**201**
```json
{ "change_request": { "id": "a71c…", "status": "PENDING", "requested_name": "Al-Amal Foods",
                      "requested_registration_number": "654321", "created_at": "2026-11-07T10:00:00Z" } }
```
Errors: 400 `VALIDATION_ERROR` (`CHANGE_NOTHING_CHANGED`, `DOCUMENT_REQUIRED`, `LENGTH_INVALID`) · 409 `CHANGE_REQUEST_PENDING` · 403 `FORBIDDEN` (Independent Volunteer) · 413 · 415.
 
**21. `DELETE /me/change-requests/current`** — Status Approved · FR-OVAM-05.5 · **204**. Errors: 404 `NOT_FOUND` (none pending) · 409 `INVALID_STATUS` (an administrator decided first).
 
**11. `GET /organizations/{id}`** — Status Approved · FR-OVAM-05.3
```json
{ "organization": { "id": "…", "name": "Al-Amal Restaurant", "org_type": "DONATOR", "kind": null,
                    "description": "Family restaurant since 1998", "logo_url": null,
                    "tags": [], "rating": { "average": 4.5, "count": 12 } } }
```
`tags` and `rating` come from Modules 2.15 and 2.13 (`rating: null` means "No ratings yet"). 404 `NOT_FOUND` when the id does not exist, is an administrator, or is not Approved.
 
### Administrator endpoints (role ADMIN; target must be an organization account, otherwise 404 `NOT_FOUND`)
 
**12. `GET /admin/accounts?status=PENDING&page=1&page_size=20`** — FR-OVAM-02.5
**200**
```json
{ "items": [ { "id": "3f2b…", "name": "Al-Amal Restaurant", "category": "BUSINESS", "status": "PENDING",
               "submitted_at": "2026-11-06T08:00:00Z" } ], "page": 1, "page_size": 20, "total": 1 }
```
`status` optional (any value of the status enum); PENDING sorts oldest first, others newest first. 400 `VALIDATION_ERROR` for a bad status value.
 
**13. `GET /admin/accounts/{id}`** — FR-OVAM-02.1, 05.3
```json
{ "account": { …Account object… },
  "status_history": [ { "event": "REGISTERED", "from_status": null, "to_status": "PENDING",
                        "actor_type": "ORGANIZATION", "actor_name": "Al-Amal Restaurant", "reason": null, "at": "2026-11-06T08:00:00Z" },
                      { "event": "SUSPENDED", "from_status": "APPROVED", "to_status": "SUSPENDED",
                        "actor_type": "ADMIN", "actor_name": "Admin Lina", "reason": "Complaint #14", "at": "2026-11-09T12:00:00Z" } ],
  "document_available": true }
```
`actor_name` is the administrator's display name, the organization's name, or `"System"`.
 
**14. `GET /admin/accounts/{id}/document`** — **200** file stream with its content type; 404.
 
**15. `POST /admin/accounts/{id}/approve`** — FR-OVAM-02.6, 02.7 · no body · **200** `{ "account": { "status": "APPROVED", … } }`.
**16. `POST /admin/accounts/{id}/reject`** — FR-OVAM-02.2, 02.7 · `{ "reason": "Licence unreadable" }` · **200** (status REJECTED).
**17. `POST /admin/accounts/{id}/suspend`** — FR-OVAM-06.1, 06.2 · `{ "reason": "Complaint #14" }` · **200** (status SUSPENDED).
**18. `POST /admin/accounts/{id}/deactivate`** — FR-OVAM-06.1, 06.2, 06.5 · `{ "reason": "Closed permanently" }` · **200** (status DEACTIVATED).
**19. `POST /admin/accounts/{id}/reactivate`** — FR-OVAM-06.3 · `{ "reason": "Issue resolved" }` (reason optional) · **200** (status APPROVED).
 
Errors for 15–19: 400 `VALIDATION_ERROR` with field code `REASON_REQUIRED` or `LENGTH_INVALID` · 409 `INVALID_STATUS`:
```json
{ "error": { "code": "INVALID_STATUS", "message": "The account is not in a status that allows this action.", "current_status": "APPROVED" } }
```
 
**22. `GET /admin/change-requests?status=PENDING&page=1&page_size=20`** — FR-OVAM-05.4 · **200** `{ "items": [ { "id": "a71c…", "account_id": "3f2b…", "account_name": "Al-Amal Restaurant", "created_at": "…" } ], "page": 1, "page_size": 20, "total": 1 }` (oldest first for PENDING).
**23. `GET /admin/change-requests/{id}`** — **200**
```json
{ "change_request": { "id": "a71c…", "status": "PENDING", "account_id": "3f2b…", "account_name": "Al-Amal Restaurant",
    "current_name": "Al-Amal Restaurant", "requested_name": "Al-Amal Foods",
    "current_registration_number": "123456", "requested_registration_number": "654321",
    "document_available": true, "created_at": "2026-11-07T10:00:00Z", "decided_at": null,
    "decided_by_type": null, "reason": null } }
```
**24. `GET /admin/change-requests/{id}/document`** — file stream; 404.
**25. `POST /admin/change-requests/{id}/approve`** — no body · **200** `{ "change_request": { "status": "APPROVED", … } }`. 409 `INVALID_STATUS` (cancelled or already decided).
**26. `POST /admin/change-requests/{id}/reject`** — `{ "reason": "Number does not match document" }` · **200**. Errors as 25 plus 400 `REASON_REQUIRED`.
 
## 4. Screens and interaction behavior
 
### Global UI rules (apply to every screen)
 
| # | Rule |
|---|---|
| G1 **Loading** | A submit button shows a spinner and is disabled while its request runs, so a second tap sends nothing. Screens that load data show a spinner until the data arrives. |
| G2 **Success** | After a save, show a toast for 3 seconds ("Profile updated") and go to the screen stated in each spec. |
| G3 **Errors** | Field errors appear under the field in red. A form-level error appears in a banner at the top of the screen. Network and server errors appear as a banner with a **Retry** button; entered data is kept. |
| G4 **Timeouts** | A request with no response after 30 seconds (uploads: 120 seconds) is treated as `NETWORK_ERROR`. Uploads show a progress bar and a **Cancel** button. |
| G5 **Expired session** | On 401 `SESSION_EXPIRED` / `UNAUTHENTICATED`: delete the token, open S3, show the banner "Your session expired. Please log in again." Unsaved edits are lost. |
| G6 **Status refusals** | On `ACCOUNT_NOT_APPROVED`: open S5 with the explanation banner. On `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED`: delete the token, open S3 with that message. |
| G7 **Confirmation dialogs** | Used for: log out, submit change request, cancel change request, approve (registration or change), reactivate. Reasons dialogs (S10) are used for reject, suspend, deactivate. Buttons: **Cancel** (left, default) and the action. A dialog never closes by tapping outside while its request runs. |
| G8 **Leaving a form** | Back or close on a form with unsaved input asks "Discard changes?" with **Keep editing** / **Discard**. |
| G9 **Language** | All text comes from the language catalog; layout is mirrored for Arabic; typed text follows its own direction (FR-BIA). |
| G10 **Validation timing** | A field is checked when it loses focus (after the user first touches it). Once it shows an error it is re-checked on every change. Tapping the submit button checks all fields: if any fail, **nothing is sent**, errors show, and the first invalid field is focused and scrolled into view. Server field errors are shown under the matching field. The submit button is always tappable except while a request runs (G1). |
| G11 **Text input** | Leading and trailing spaces are trimmed when the field loses focus. Emails are lowercased before sending. Password fields have a show/hide toggle. |
| G12 **Counters** | Fields with a maximum length show a live counter ("120/500") from 80% of the limit. |
 
### S1 — Welcome / language (Visitor)
| Element | Behavior |
|---|---|
| App name and logo | Display only |
| Language switch **EN / العربية** | Applies at once (layout mirrors) and is remembered on the device; saved to the account at next login (FR-BIA-03) |
| **Log in** button | → S3 |
| **Register** button | → S2 |
| App start with a stored token | Show a spinner, call `GET /me`: 200 → Approved → home, Pending/Rejected → S5, admin → S8; 401 → stay on S1 |
 
### S2 — Register (Visitor)
Fields and visibility by category (● shown and required, ○ shown optional, — hidden):
 
| Field (label) | Business | Charity | School | University | Independent Volunteer |
|---|---|---|---|---|---|
| Category (radio list; first field) | ● | ● | ● | ● | ● |
| Name ("Organization name"; for Independent: "Your name or group name") | ● | ● | ● | ● | ● |
| Registration / licence number | ● | ● | ● | ● | — |
| Address | ● | ● | ● | ● | ● |
| Location on map (button "Choose on map", shows "Location selected ✓") | ● | ● | ○ | ○ | ○ |
| Contact person name | ● | ● | ● | ● | ● |
| Email | ● | ● | ● | ● | ● |
| Phone | ● | ● | ● | ● | ● |
| Supporting document (button "Attach document", shows file name, size, **Remove**) | ● | ● | ● | ● | — |
| Number of participants | — | — | — | — | ● |
| Password, Confirm password | ● | ● | ● | ● | ● |
 
Buttons and links: **Register** (primary), "Already have an account? **Log in**" (→ S3).
 
Interactions
| Action | Result |
|---|---|
| Choose a category | Fields for that category appear. Values of hidden fields are cleared (document, participant count, registration number); all shared fields keep their values. |
| **Choose on map** | Opens S2-M. |
| **Attach document** | Opens the file picker (PDF, JPG, PNG). The app checks type and size at once; a bad file shows its error under the field and is not attached. |
| **Register** | G10 validation. If valid: spinner, `POST /auth/register` with a progress bar for the upload. |
| 201 | Store the token; open S5 (Pending) replacing S2 in the back stack. |
| 409 `EMAIL_TAKEN` | Error under Email with the link **Log in instead** (→ S3 with the email filled). |
| 400 field errors | Shown under their fields; first one focused. |
| 413 / 415 | Error under the document field. |
| Network error or timeout | Banner "Couldn't reach the server…" with **Retry**. Everything entered and the attached file are kept. If the first request actually succeeded, Retry returns `EMAIL_TAKEN` and the user is guided to log in (AC-OVAM-42). |
| Back with input | G8 dialog. |
 
**S2-M Map picker:** map with a movable pin; **Use my location** (asks device permission; if refused: message "Location permission denied. Move the pin yourself."); **Confirm** returns latitude/longitude to the form; **Cancel** returns without changes. Valid ranges per BR-OVAM-04.
 
### S3 — Log in (Visitor)
| Element | Behavior |
|---|---|
| Email (keyboard type email) | Required, valid format; checked on blur |
| Password (show/hide) | Required; no strength rules at login |
| **Log in** | G10 validation, then `POST /auth/login` |
| **Forgot password?** | → S4 (request) |
| **Register** link | → S2 |
 
Results
| Response | Behavior |
|---|---|
| 200 | Store token; Approved ORG → home; Pending / Rejected → S5; ADMIN → S8 |
| 401 `INVALID_CREDENTIALS` | Banner "Email or password is incorrect."; password cleared; email kept |
| 423 `ACCOUNT_LOCKED` | Banner "Too many failed attempts. Try again at {time}."; **Log in** disabled until `locked_until` (the backend still enforces it) |
| 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` | Banner with the status message; no token stored |
| Network error | Banner + Retry |
 
### S4 — Reset password
**S4a Request:** Email (required, format) · **Send reset link** → `POST /auth/password-reset/request`. On 202 show: "If this email is registered, we sent a link. It is valid for 1 hour." with **Back to log in** and **Send again**. **S4b Set new password** (opened from the emailed link, which carries the token): New password, Confirm new password (rules as registration; confirm must match) · **Set new password** → `POST /auth/password-reset/confirm`. On 204 → S3 with toast "Password updated. Please log in." On 400 `INVALID_OR_EXPIRED_TOKEN`: the screen shows "This link is invalid or has expired." with **Request a new link** (→ S4a). Opening the link never logs anyone in.
 
### S5 — Account status (Pending, Rejected)
| State | Content | Actions |
|---|---|---|
| Pending | Title "Your registration is under review"; submitted name, category, date | **Refresh** (and pull-to-refresh) calls `GET /me`; if Approved → home. **Log out** (G7 dialog) |
| Rejected | Title "Registration not approved"; reason in a box (`last_decision.reason`) | **Edit and resubmit** → S6a (resubmit mode). **Log out** |
| Arrived from `ACCOUNT_NOT_APPROVED` | Extra banner "This action is available after your registration is approved." | as above |
 
Tapping an approval or rejection push notification opens S5 and refreshes it.
 
### S6 — My profile (Approved; administrators see a reduced version)
| Element | Behavior |
|---|---|
| Logo, name, category and organization type | Read-only |
| Status chip, registration number (where applicable), description, address (with **View on map**), phone, contact person, email, participant count (Independent), language | Read-only |
| Banner "Change request under review: name → … ; registration number → … " with **Cancel request** | Shown only when `pending_change_request` exists. **Cancel request** → G7 dialog "Cancel this change request?" → `DELETE /me/change-requests/current`; 204 → banner disappears, toast; 409 → toast "It was already decided." and refresh |
| **Edit profile** | → S6a |
| **Request name / registration number change** | → S6b. Hidden for Independent Volunteers; disabled with hint "A request is already under review" while one is pending |
| **Log out** | G7 dialog "Log out?" → `POST /auth/logout`; clear token even if the call fails → S1 |
 
Administrator version: display name, email, language, **Log out** only.
 
### S6a — Edit profile (Approved, or Rejected in resubmit mode)
Editable fields:
 
| Field | Approved | Rejected (resubmit mode) |
|---|---|---|
| Logo (**Change logo**; JPG/PNG ≤ 5 MB; preview) | ● | ● |
| Description (≤ 500, counter) | ● | ● |
| Address, Location on map, Phone, Contact person | ● | ● |
| Number of participants | Independent only | Independent only |
| Name | Independent only | ● |
| Registration number | — (use S6b) | Where required |
| Category | — | ● (same rules and clearing as S2) |
| Supporting document (**Replace document**) | — | Where required |
 
Buttons: Approved → **Save**. Rejected → **Resubmit for review** (steps: `PATCH /me` if anything changed, then `PUT /me/document` if a new file was chosen, then `POST /me/resubmit`; each step runs only if needed, and after a failure the next tap continues from the failed step). Validation as G10 and section 5.
Results: Approved save 200 → toast "Profile updated" → S6. Resubmit 200 → S5 (Pending) with toast "Resubmitted for review". `NOT_EDITABLE_IN_STATUS` → S5. Network error → banner + Retry, data kept. Upload progress with **Cancel** (cancelling leaves the old file in place).
 
### S6b — Request name / registration number change (Approved Business, Charity, School, University)
| Element | Behavior |
|---|---|
| Current name, current registration number | Read-only |
| New name (optional, 2–100) | Checked on blur |
| New registration number (optional, 3–50) | Checked on blur |
| Supporting document | Required when a new registration number is entered (message `DOCUMENT_REQUIRED`); optional otherwise |
| Info text | "Your current details stay active until an administrator approves the change." |
| **Submit request** | G10 validation (at least one new value that differs from the current one, else `CHANGE_NOTHING_CHANGED`) → G7 dialog "Submit change request? Your current details stay in use until it is approved." → `POST /me/change-requests` |
 
Results: 201 → S6 with toast "Request submitted" and the banner. 409 `CHANGE_REQUEST_PENDING` → toast and S6. 413 / 415 → under the document field. Network error → banner + Retry.
 
### S7 — Organization profile (Approved viewing another organization)
Read-only: logo, name, type and kind label, description, quality tags and contribution tags as two groups, rating ("4.5 · 12 reviews" or "No ratings yet"). No contact details. 404 → full-screen "This organization is not available." with **Back**. Loading: spinner; error: banner + Retry.
 
### S8 — Admin review queue (administrator landing screen)
| Element | Behavior |
|---|---|
| Tabs **Accounts** and **Profile changes**, each with a count badge of pending items | Switch lists |
| Status filter chips on Accounts: Pending (default), Approved, Rejected, Suspended, Deactivated | Calls `GET /admin/accounts?status=…` |
| Row: name, category label, status chip, submitted date | Tap → S9 (Accounts) or S11 (Profile changes) |
| Pull-to-refresh; scrolling to the end loads the next page (20 per page) | Spinner at the bottom |
| Empty state | "No pending registrations." / "No pending changes." |
| Profile menu | → S6 (administrator version) |
 
Searching organizations by name is Module 2.11 (FR-AM-01.3).
 
### S9 — Admin: account detail
Sections: Summary (name, category, type, status chip, dates) · Contact (person, phone, email) · Address (text and small map) · Registration (number; **View document** opens an in-app viewer for image/PDF; spinner while downloading; error with Retry) · Participants (Independent) · Pending change request banner (→ S11) · Status history (event, who, reason, time; newest first).
Buttons by status (others hidden):
 
| Status | Buttons | Dialog |
|---|---|---|
| Pending | **Approve**, **Reject** | Approve → G7 confirmation "Approve {name}?"; Reject → S10 |
| Approved | **Suspend**, **Deactivate** | S10 |
| Suspended | **Reactivate**, **Deactivate** | Reactivate → G7 confirmation with an optional reason field; Deactivate → S10 |
| Rejected, Deactivated | none | — |
 
After a successful action: toast, the status chip and history refresh, the list refreshes when the admin goes back. On 409 `INVALID_STATUS`: dialog "This account was already {current_status} by someone else." with **Refresh**. Opening an administrator id shows "not available".
 
### S10 — Reason dialog
| Element | Behavior |
|---|---|
| Title: "Reject registration" / "Suspend account" / "Deactivate account" | By action |
| Warning text | Suspend: "The organization will be logged out, its offers hidden, and its pending proposals cancelled." Deactivate: "Deactivation is permanent." |
| Reason (multiline, required, ≤ 500, counter) | Checked on blur and on Confirm |
| **Cancel** | Closes, nothing sent |
| **Confirm** | Disabled while the trimmed reason is empty; spinner while the request runs; success closes the dialog; errors show inside the dialog |
 
### S11 — Admin: change request detail
Shows organization name (→ S9), a side-by-side "Current → Requested" for name and registration number (changed values highlighted), **View document**, submitted date. Buttons: **Approve** (G7 confirmation "Apply these changes?") and **Reject** (S10, title "Reject change"). On 409: dialog "This request was already decided or cancelled." with **Refresh**.
 
## 5. Validation reference and messages
 
Checked by the app on blur and on submit (G10) and again by the backend. Any failing field blocks submission in the app.
 
| Field | Applies to | Rule | Message key |
|---|---|---|---|
| Category | S2, S6a | One of five | `FIELD_REQUIRED` |
| Name / New name | S2, S6a, S6b | 2–100 characters | `LENGTH_INVALID` |
| Registration number / New number | S2, S6a, S6b | 3–50 characters, where required | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| Address | S2, S6a | Required, ≤ 200 | `FIELD_REQUIRED`, `LENGTH_INVALID` |
| Location | S2, S6a | Required for Business and Charity; valid ranges | `LOCATION_REQUIRED`, `LOCATION_INVALID` |
| Contact person | S2, S6a | 2–100 | `LENGTH_INVALID` |
| Email | S2, S3, S4a | Valid format | `EMAIL_INVALID`, `EMAIL_TAKEN` (server) |
| Phone | S2, S6a | Optional "+", 8–15 digits | `PHONE_INVALID` |
| Password | S2, S4b | ≥ 8 characters, a letter and a digit | `PASSWORD_WEAK` |
| Confirm password | S2, S4b | Equals password (app only; not sent) | `PASSWORD_MISMATCH` |
| Participants | S2, S6a | Whole number ≥ 1 | `PARTICIPANTS_INVALID` |
| Description | S6a | ≤ 500 | `LENGTH_INVALID` |
| Document | S2, S6a, S6b | Required where stated; PDF/JPG/PNG ≤ 5 MB | `DOCUMENT_REQUIRED`, `FILE_TYPE_NOT_ALLOWED`, `FILE_TOO_LARGE` |
| Logo | S6a | JPG/PNG ≤ 5 MB | `FILE_TYPE_NOT_ALLOWED`, `FILE_TOO_LARGE` |
| Reason | S10 | Not blank, ≤ 500 | `REASON_REQUIRED`, `LENGTH_INVALID` |
| Change request | S6b | At least one new value different from current | `CHANGE_NOTHING_CHANGED` |
 
**Message catalogue** (English text; the Arabic text of each key is supplied by the translation catalogue, FR-BIA-01.1, NFR-USAB-03)
 
| Key | Message |
|---|---|
| FIELD_REQUIRED | This field is required. |
| LENGTH_INVALID | Enter between {min} and {max} characters. |
| EMAIL_INVALID | Enter a valid email address. |
| EMAIL_TAKEN | This email is already registered. Log in instead. |
| PHONE_INVALID | Enter 8 to 15 digits, optionally starting with +. |
| PASSWORD_WEAK | Use at least 8 characters, including a letter and a number. |
| PASSWORD_MISMATCH | The passwords do not match. |
| LOCATION_REQUIRED | Choose the location on the map. |
| LOCATION_INVALID | The chosen location is not valid. |
| PARTICIPANTS_INVALID | Enter a whole number of 1 or more. |
| DOCUMENT_REQUIRED | Attach a supporting document. |
| FILE_TYPE_NOT_ALLOWED | This file type is not allowed. Allowed: {types}. |
| FILE_TOO_LARGE | The file is larger than 5 MB. |
| REASON_REQUIRED | Enter a reason. |
| CHANGE_NOTHING_CHANGED | Enter a new name or registration number that is different from the current one. |
| CHANGE_REQUEST_PENDING | A change request is already under review. |
| USE_CHANGE_REQUEST | To change this, submit a change request. |
| FIELD_NOT_EDITABLE | This field cannot be changed. |
| NOT_EDITABLE_IN_STATUS | Your account cannot be edited right now. |
| INVALID_CREDENTIALS | Email or password is incorrect. |
| ACCOUNT_LOCKED | Too many failed attempts. Try again at {time}. |
| ACCOUNT_SUSPENDED | This account is suspended. Check your email for details. |
| ACCOUNT_DEACTIVATED | This account has been deactivated. |
| ACCOUNT_NOT_APPROVED | This action is available after your registration is approved. |
| SESSION_EXPIRED | Your session expired. Please log in again. |
| INVALID_STATUS | This was already updated by someone else. |
| INVALID_OR_EXPIRED_TOKEN | This link is invalid or has expired. |
| NOT_FOUND | This item is no longer available. |
| FORBIDDEN | You do not have permission for this action. |
| NETWORK_ERROR | Couldn't reach the server. Check your connection and try again. |
| SERVER_ERROR | Something went wrong. Please try again. |
 
## 6. Logic notes
 
1. **Registration** (one transaction): validate fields (BR-OVAM-04) and files (BR-OVAM-09); write the file to temporary storage while receiving (stop at 5 MB); insert Account (derive `org_type`, `kind`; status PENDING; role always ORG, ignoring client-sent role/status); insert log (`REGISTERED`, actor ORGANIZATION = the new account); move the file into place; create the session. The unique email constraint settles simultaneous registrations. If anything fails, nothing is saved and temporary files are removed.
2. **Login order:** find the account by lowercase email → if `locked_until` is in the future, `ACCOUNT_LOCKED` → check the password; on failure add 1 to `failed_login_count`; on the 5th set `locked_until = now + 15 min`, reset the count, and answer `ACCOUNT_LOCKED` → on success check status (Suspended/Deactivated → 403) → reset count and lock → create the session. The status is checked after the password so an outsider cannot learn an account's status.
3. **Authenticating every request:** find the session, check the 30-minute idle limit and refresh it, load the account. If the account is Suspended or Deactivated, end the session and answer 403 `ACCOUNT_SUSPENDED` / `ACCOUNT_DEACTIVATED` (FR-OVAM-04.7).
4. **Admin status decisions** (approve, reject, suspend, deactivate, reactivate): the target must have `role = ORG` (else 404). In one transaction, update the status only where the current status is the expected one (`UPDATE … WHERE id = ? AND status = ?`); zero rows → 409 `INVALID_STATUS` with the current status. Insert the log entry (actor ADMIN) in the same transaction. After commit, send the notification events to Module 2.8 (BR-OVAM-07); a failed notification is retried by 2.8 and never undoes the decision.
5. **Suspend and deactivate — one transaction** (FR-OVAM-06.2): (a) conditional status update; (b) log entry; (c) set any PENDING change request of the account to CANCELLED with `decided_by_type = SYSTEM`, `decided_by_id = null`; (d) call Module 2.5's `cancelPendingProposals(accountId)`, which cancels every pending proposal involving the account and returns the counterparties. Commit. Only then send the counterparty notices (2.5/2.8). If (c) or (d) fails, the whole transaction rolls back: the account stays Approved and the administrator sees `SERVER_ERROR` and may retry. As a second line of defence Module 2.5 must also refuse to accept a proposal unless both accounts are Approved at that moment.
6. **Profile edit:** follow the field table of endpoint 7 using the stored status and category. Any other field → `FIELD_NOT_EDITABLE`; `name` / `registration_number` of an Approved Business, Charity, School, University → `USE_CHANGE_REQUEST`. On Rejected category change, derive `org_type` and `kind` again.
7. **Create change request:** check account Approved and category not Independent; at least one requested value differs from the current one (compare trimmed values); document present if a number is requested; store the file; insert the PENDING row. A second insert violates the one-pending rule → 409 `CHANGE_REQUEST_PENDING`.
8. **Decide change request:** one transaction: update the request `WHERE status = 'PENDING'` (zero rows → 409). Approve: set `Account.name` and/or `registration_number` from the request, replace `registration_document` if the request has a document, set `decided_*` (ADMIN). Reject: store the reason (required). Cancel by the organization: same conditional update with `decided_by_type = ORGANIZATION`. After commit, notify (approve/reject only). The previous document file is deleted after commit.
9. **Resubmit:** only REJECTED; check that all fields required by BR-OVAM-01 for the current category are present (including the document); set PENDING; log `RESUBMITTED` (actor ORGANIZATION).
10. **Password reset:** request → if the email exists, mark earlier unused tokens expired, create a token (random value; store only its hash; expires in 1 hour) and send the link via Module 2.8; always answer 202. Confirm → token exists, unused, not expired, and the new password valid → update the hash, set `used_at`, clear `failed_login_count` and `locked_until`.
11. **Files:** the 5 MB limit is enforced while the request is received; the type comes from the first bytes of the file (PDF, JPEG, PNG signatures); the file becomes visible only after the database transaction commits; failed or interrupted requests leave no stored file and keep the old one. The registration document is served only through endpoints 14 and 24.
## 7. Edge cases
 
| # | Situation | Expected behavior |
|---|---|---|
| 1 | User double-taps a submit button | The app disables the button on the first tap (G1). If two requests still arrive, the unique/conditional rules make the second fail (`EMAIL_TAKEN`, `INVALID_STATUS`, `CHANGE_REQUEST_PENDING`) without a second change. |
| 2 | Connection drops after the server created the account but before the app got the answer | The app keeps the form and offers Retry; the retry returns `EMAIL_TAKEN`, and the app shows "This email is already registered. Log in instead." with a **Log in** action (S2). No duplicate account exists. |
| 3 | Connection drops during a file upload (registration, logo, document, change request) | Nothing is stored; the previous file is unchanged. The app shows `NETWORK_ERROR` with Retry and keeps the chosen file. |
| 4 | Session expires while the user fills a form or just before saving | The save returns `SESSION_EXPIRED`; the app opens S3 with the message (G5). Unsaved edits are lost; the registration form (no session needed) is not affected. |
| 5 | Account is suspended while the user is logged in | The next request returns `ACCOUNT_SUSPENDED`, the session is ended, the app shows S3 with the message (AC-OVAM-38). |
| 6 | Two administrators decide the same registration or change request | One succeeds; the other gets 409 `INVALID_STATUS` with `current_status` and the app shows "already updated by someone else" with **Refresh** (AC-OVAM-11). |
| 7 | Organization cancels its change request while an administrator approves it | Exactly one conditional update wins; the loser gets 409 (AC-OVAM-36). The app shows the real outcome after refresh. |
| 8 | Organization tries to submit a second change request | 409 `CHANGE_REQUEST_PENDING`; S6 shows the pending banner (AC-OVAM-33). |
| 9 | Account is suspended or deactivated while a change request or proposals are pending | Both are cancelled inside the same transaction; if that fails the suspension is not saved (AC-OVAM-37). Reactivation does not restore them. |
| 10 | Administrator opens an old list and acts on an account that changed | `INVALID_STATUS` with the current status; list refreshes. |
| 11 | Reset link opened twice, expired, or replaced by a newer request | `INVALID_OR_EXPIRED_TOKEN`; the screen offers a new link. |
| 12 | Locked user asks for a password reset | Allowed; a successful reset clears the lock. |
| 13 | Push notification is tapped while logged out | The app opens S3; after login it routes by status (S5 or home). |
| 14 | Location permission is refused | S2-M shows the message; the user moves the pin by hand. |
| 15 | File has a valid extension but wrong content, or the reverse | The backend decides by content: wrong content is refused (415); valid content with a wrong extension is accepted if the type is allowed. |
| 16 | Email typed with different letter case | Stored and compared in lowercase. |
| 17 | Administrator tries to act on an administrator id | 404 `NOT_FOUND`; nothing changes (AC-OVAM-39). |
| 18 | User logged in on two phones | Sessions are independent; logout ends only the current one; a password reset does not end the other (A-OVAM-17). |
| 19 | Rejected user switches to a category that needs a document and does not attach one | Resubmit is refused with `DOCUMENT_REQUIRED`. |
 
## 8. Permissions enforcement
 
Every endpoint runs the same checks in order, on the backend:
1. **Authenticate:** valid, unexpired session (logic note 3); Suspended / Deactivated accounts are refused here.
2. **Role check:** `/admin/**` requires ADMIN; all other authenticated endpoints require ORG (an ADMIN calling them gets `FORBIDDEN`, except logout and `GET /me`).
3. **Status gate:** each endpoint declares one gate:
| Gate | Allowed statuses | Endpoints |
|---|---|---|
| Public | — | 1, 2, 4, 5 |
| Any logged-in | Pending, Rejected, Approved (ADMIN also allowed) | 3, 6 |
| Editable | Approved, Rejected (Pending refused) | 7, 8 |
| Rejected only | Rejected | 9, 10 |
| Approved only | Approved (also applied by every other module's feature endpoints) | 11, 20, 21 |
| Admin | ADMIN | 12–19, 22–26 |
 
4. **Category check:** endpoint 20 refuses Independent Volunteer accounts; endpoint 7 applies the field table per status and category.
5. **Target check** (admin endpoints): the target must be an organization account (`role = ORG`), else 404.
6. **Type check** (Donator may create offers; Receiver may create requests) is applied by Modules 2.2 and 2.4 using `org_type`.
## 9. Dependencies
 
| Module | Direction | What |
|---|---|---|
| 2.8 Notifications | OVAM → 2.8 | Events for BR-OVAM-07 and the reset email; push device registration lives in 2.8 |
| 2.5 Matching | OVAM → 2.5 | `cancelPendingProposals(accountId)` called inside the suspension/deactivation transaction (logic note 5); 2.5 filters on Approved status and refuses to accept a proposal unless both accounts are Approved |
| 2.7 Handoff | 2.7 → OVAM | Confirmed donations of a restricted account rely on the confirmation limits of FR-THC-06 (24 h reminder, 48 h Under Review) |
| 2.2, 2.4, 2.16 | 2.x → OVAM | Use the status gate and `org_type`; 2.16 reads `kind` and `participant_count` |
| 2.12 Bilingual | OVAM ↔ 2.12 | `preferred_language` stored here; the language switch and saving belong to 2.12 |
| 2.15 Tags | 2.15 → OVAM | "Verified" tag assigned when an account becomes Approved (FR-OQST-03.1) |
| 2.13 / 2.15 | OVAM → them | Public profile (S7) shows their ratings and tags; reviews show the organization's current name |
| 2.11 Admin | 2.11 → OVAM | Dashboard counts of pending accounts and change requests; the admin action log may read `AccountStatusLog` and `ProfileChangeRequest` instead of duplicating them |
 
## 10. Requirement coverage
 
| FR | Implementation | Acceptance criteria |
|---|---|---|
| PFR-OVAM-01.1 | Account (one row per login); no sub-user endpoints | AC-32 |
| PFR-OVAM-01.2 | Logic note 1 (role forced to ORG); administrator account model (section 2); no admin-creation endpoint | AC-06 |
| PFR-OVAM-01.3 | Unique `email`; endpoint 1 | AC-01 |
| PFR-OVAM-01.4 | Section 8 target check; administrator model | AC-39 |
| FR-OVAM-01.1–01.5 | Endpoint 1; S2, S2-M; BR-OVAM-01, 04 | AC-02, 03, 04, 05, 42, 43, 46 |
| FR-OVAM-02.1 | Endpoints 13, 14; S9 | AC-07 |
| FR-OVAM-02.2 | Endpoint 16; S10 | AC-09, 47 |
| FR-OVAM-02.3 | Logic note 4; Module 2.8 | AC-08, 09 |
| FR-OVAM-02.4 | Endpoints 6, 7, 9, 10; logic note 9; S5, S6a | AC-10, 40 |
| FR-OVAM-02.5 | Endpoint 12; S8 | AC-07 |
| FR-OVAM-02.6, 02.7 | Endpoint 15; logic note 4 | AC-08, 11 |
| FR-OVAM-03.1, 03.2 | Status gate (section 8); G6; S5 | AC-12, 48 |
| FR-OVAM-03.3 | Type check (section 8); Modules 2.2, 2.4 | AC-13 |
| FR-OVAM-04.1–04.4 | Endpoints 2, 4, 5; logic notes 2, 3, 10; fields `failed_login_count`, `locked_until`; PasswordResetToken; S3, S4 | AC-14, 15, 16, 17, 18 |
| FR-OVAM-04.5 | Endpoint 3; S6 | AC-19 |
| FR-OVAM-04.6 | Endpoint 2; S5; S3 | AC-14, 20 |
| FR-OVAM-04.7 | Logic note 3; G6 | AC-38 |
| FR-OVAM-05.1 | Endpoints 7, 8; logic note 6; S6a | AC-21 |
| FR-OVAM-05.2 | Endpoints 7, 20; logic notes 6, 7; S6b | AC-22, 33, 34 |
| FR-OVAM-05.3 | Endpoints 11, 13; S7 | AC-23 |
| FR-OVAM-05.4 | Endpoints 22–26; logic note 8; S8, S11 | AC-35 |
| FR-OVAM-05.5 | Endpoint 21; one-pending rule; S6 | AC-33, 36 |
| FR-OVAM-06.1 | Endpoints 17, 18; S10 | AC-24, 28 |
| FR-OVAM-06.2 | Endpoint 2 (login refused); logic notes 3, 5; status filter in other modules | AC-20, 25, 37 |
| FR-OVAM-06.3 | Endpoint 19 | AC-26 |
| FR-OVAM-06.4 | Logic note 4; Module 2.8 | AC-27 |
| FR-OVAM-06.5 | Unique `email` is never released; endpoint 1 | AC-01, 28 |
| FR-OVAM-06.6 | Logic note 4; `INVALID_STATUS` with `current_status` | AC-30 |
| FR-OVAM-07 | [REMOVED] — nothing built | AC-32 |
| BR-OVAM-09 (files) | Logic note 11; section 3 upload rules | AC-29, 41 |
| BR-OVAM-11 (actors) | AccountStatusLog `actor_type` / `actor_id` | AC-31 |
| BR-OVAM-14 (repeats) | G1; conditional updates | AC-11, 36, 44 |
| UI behavior (G1–G12, S1–S11) | Section 4 | AC-43, 44, 45, 46, 47 |
 
**Not covered here, by design:** push device registration and the notification center (Module 2.8); language switching (2.12); volunteer request rules including the 5-participant minimum (2.16); searching organizations by name (2.11); the Approved organization's home screen (other modules).
