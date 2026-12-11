> **DRAFT — must be reviewed by our supervisor/university or a qualified lawyer before use**
>
> Written by an AI assistant acting as a compliance reviewer. It is not legal advice. Everything in [SQUARE BRACKETS] must be filled in or decided by the team. Do not publish this text as it is.

# Ne3meh Privacy Notice (draft)

Last updated: [DATE]

## 1. Who we are
Ne3meh ("we") is a [student project of / service operated by] [LEGAL NAME OF THE OPERATOR: a person, the university, or a registered organisation], [ADDRESS], Jordan. Contact for privacy questions: [EMAIL].

Ne3meh connects approved businesses that have surplus food and goods with approved charities, and charities with schools, universities and volunteer groups. Accounts belong to **organisations**, not to private individuals. Still, an account holds some information about people: the contact person, and people who write messages.

## 2. What we collect and why

| Information | Where it comes from | Why we need it |
|---|---|---|
| Organisation name, category, registration number, address and map pin, description, logo | Registration and profile | To verify the organisation and show it to the other side of a donation |
| Contact person's name, phone number, email address | Registration and profile | Log-in, account emails, coordination after a match |
| Password | Registration | Log-in. We store only a salted hash (Argon2id), never the password |
| Registration document (PDF or image) | Registration | So an administrator can verify the organisation. Seen only by administrators |
| Offers, requests, volunteer opportunities and applications, including photos and free text | You | The service itself |
| Messages between the two sides of a donation; handoff contact name and phone | You | Arranging the handover. Administrators can read a conversation only when a report is open or the donation is under review |
| Ratings, reviews, reports | You | Trust and safety |
| Device push token | The app | To send notifications |
| Technical records: time of log-in, session records, internet address used for the limit on log-in attempts, history of status changes | Created automatically | Security, preventing abuse, and a record of who did what |

We do **not** collect: personal data of individual volunteers or students (only a number of participants), payment data (Ne3meh has no payments), precise device location (the map pin is chosen by hand), advertising identifiers.

## 3. Legal basis
Jordan's Personal Data Protection Law No. 24 of 2023 generally requires **prior, explicit consent** for a stated purpose and period. We ask for this consent at registration [TO BE BUILT: a tick box and a stored record of the consent, see Terms]. You can withdraw it at any time by [HOW]; we then close the account (see section 7 for what we must keep).

## 4. Who receives information

| Recipient | What | Why |
|---|---|---|
| The other organisation in a confirmed donation or accepted volunteer application | Organisation name, address, the handoff contact you give | To complete the handover. Contact details are shown only after both sides confirm |
| Administrators of Ne3meh | Everything except conversations without a report | Verification and handling of reports |
| AI provider: Anthropic PBC (United States) [ONLY IF THE REAL AI IS SWITCHED ON] | The free text of an offer description, with email addresses and phone numbers removed first, and item names and categories for matching. Never names, addresses or contact details | To fill in the offer form from a description and to explain a match. Under Anthropic's commercial terms it may not train its models on this content |
| Google Firebase Cloud Messaging (United States) [ONLY IF PUSH IS SWITCHED ON] | Device token and the notification text | Push notifications |
| Email provider [NAME, COUNTRY] | Email address and the email text | Account emails and password reset |
| Hosting provider [NAME, COUNTRY] | Everything, as our processor | Running the service |
| OpenStreetMap Foundation (tile servers) and Google Fonts | Your internet address, when the app loads map pictures or fonts | Showing the map and the typefaces. [DECIDE: bundle the fonts in the app so nothing is fetched from Google] |

We do not sell personal data and show no advertising.

## 5. Transfers outside Jordan
[The hosting, email, push and AI providers are outside Jordan.] The Jordanian law restricts transfers to recipients whose protection is lower than the law's. [A LAWYER MUST CONFIRM how this applies and whether a host in Jordan or explicit consent to each transfer is needed.]

## 6. How long we keep information
[DECIDE. Suggested starting point:]
- Account and organisation data: while the account exists, then [X] years.
- Registration documents of rejected applications: [90 days] after the decision.
- Messages: [X months] after the donation is completed.
- Technical logs: [30 days]. Records of log-in attempts: [24 hours].
- History of donations and status changes: kept without personal contact details for statistics on impact.

**Important for the team:** today the system never deletes anything (requirement GR-11) and has no function to erase or anonymise an account. That function must exist before this section can be true.

## 7. Your rights
Under the law you can ask us to: see the information we hold, correct it, delete it, stop or restrict processing, withdraw consent, receive a copy in a common format, and be told about a breach that affects you. Write to [EMAIL]; we answer within [X] days. Using a right never has a cost or a penalty. You can also complain to the Personal Data Protection Unit at the Ministry of Digital Economy and Entrepreneurship.

## 8. Security
Passwords are stored as salted hashes. Connections use HTTPS. Log-in tokens are stored hashed on the server and in the phone's protected storage. Five wrong passwords lock log-in for 15 minutes. Uploaded files are checked by content and limited to 5 MB. Access is checked on the server for every request.

## 9. If something goes wrong
If a breach is likely to cause serious harm we will tell the affected people within 24 hours of discovering it and the Personal Data Protection Unit within 72 hours, as the law requires. [NAME WHO DOES THIS.]

## 10. Children
Ne3meh accounts are for organisations. Volunteer opportunities can state a minimum age, and a school or group that applies declares that its participants meet it and that it holds any consent it needs from parents. Ne3meh stores no information about individual participants. [A LAWYER MUST CONFIRM that this declaration is enough when participants are under 18.]

## 11. Changes
We will tell account holders in the app before a material change takes effect.
