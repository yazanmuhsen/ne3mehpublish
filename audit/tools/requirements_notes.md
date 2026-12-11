## Findings about the requirements themselves (Business Analyst hat)

### Vague or not testable as written
| ID | Problem | Suggested wording |
|---|---|---|
| NFR-PERF-01–02 | "under normal load" is not defined, so "3 s for 95%" cannot be passed or failed. | Name the load: for example 50 users active at once on the chosen server size. |
| NFR-PERF-03 | "to be confirmed with the chosen AI provider" is still unconfirmed. | Confirm after the first run with the real key. |
| NFR-USAB-01 | "under 3 minutes without training" needs a small study with real people. | 5 first-time users, timed, before the presentation. |
| NFR-USAB-02 | "consistent navigation" has no measure. | List the rules (back always top-start, same tab bar per role). |
| NFR-REL-01–03 | 99% availability, daily backups and 4-hour recovery have no design: no server, no backup job. | See `audit/ops/`. |
| NFR-SCAL-01–02 | "without redesign" cannot be shown by a test. | Keep as a design goal; run one load test once hosted. |
| BR-OVAM-04 | "a letter and a digit" does not say which alphabets. The server accepts any alphabet; the app only knew A–Z (BUG-010). | "a letter and a digit in any script". |
| Offer and request dates | No latest allowed date: the year 9999 is accepted. | A sensible limit, for example one year ahead. |

### Places where documents and code disagree, or documents disagree with each other
| Where | Disagreement | What the audit did |
|---|---|---|
| CLAUDE.md §8 and `docs/plan/traceability.md` vs `mobile/` | They describe the first app (Riverpod, ARB translation files, a repository per feature, a secure token store). The app that ships is the team's front end in `mobile/`: plain widgets, texts written in the code as English/Arabic pairs, one `Backend` class. The first app lives on in `mobile_legacy/` only for its tests. | Recorded. Fixed the one real consequence (BUG-007, token storage). The team should update CLAUDE.md §8 to describe the app it actually ships. |
| NFR-COMP-01/02 vs build files | Android 10 / iOS 16 in the document, Android 7 / iOS 15 in `mobile/`. | Fixed (BUG-009). |
| FR-OVAM-04 vs app | The document describes a reset link; the app could not use it. | Fixed with a paste-the-link page (BUG-001); opening the link directly is still open. |
| FR-BIA-03 vs app | "remembered on the device" was not implemented. | Fixed (BUG-011). |
| A-OVAM-17 (reset keeps other sessions) vs common security practice | After a password reset, sessions on other devices stay logged in, by decision of the document. If the reset happened because someone else got in, that someone stays in. | Not changed (the document is the authority). Question Q-3. |
| AC-OVAM-16 / AC-OVAM-01 vs privacy | `ACCOUNT_LOCKED` and `EMAIL_TAKEN` tell a stranger that an email has an account, and five wrong passwords lock an organisation out for 15 minutes. Both are required by the document. | Not changed. Question Q-2. |
| GR-11 (never delete business records) vs data-protection law | A person can ask for their personal data to be deleted; the system has no way to do it. | Risk R-18, question Q-6. |

### Things a real launch needs that no document asks for
1. A privacy notice and terms that the organisation accepts at registration, and a record that it accepted (drafts in `audit/legal/`).
2. Deleting or anonymising an account's personal data on request, and exporting it.
3. How long data is kept (messages, logs, rejected applications and their documents).
4. A longest session lifetime and "log out everywhere".
5. Hosting, backups, monitoring, who is on call (drafts in `audit/ops/`).
6. Checking uploaded photos (people's faces, location data inside the photo file).
7. An administrator list of all offers and all requests (the app's "All records" page is built from matches, so an offer that never matched is not there).

### In the code but not in the documents
| What | Where | Note |
|---|---|---|
| Demo mode with sample data and a "Demo account" sheet | `mobile/` default build | Used for the published demo. Not part of the main system. |
| Demo AI provider and demo data | `AI_PROVIDER=demo`, `python -m app.demo_seed` | Refused in production (seed) and flagged at start (BUG-004). |
| "Server" address field on the log-in page of the connected build | `mobile/lib/modules/accounts/start_screens.dart` | Useful while there is no hosted server. Remove before a store release (risk R-12). |
| One-tap seeded accounts | `--dart-define=SEED_PASSWORD=…` | Development only; never pass it to a release build. |
| Browser headers, production start-up guard, page-number limit | added by the audit | Engineering safeguards, no change of behaviour for valid use. |

### In the documents but not (fully) in the code
| ID | Gap |
|---|---|
| FR-NA (push) | Real push needs the team's Firebase files; until then pushes are only written to the log. |
| FR-OVAM-04 | Opening the app from the emailed link (see above). |
| NFR-AIQ-01/03 | The 90% accuracy runs have never been made with the real AI. |
| NFR-REL-02/03 | No backup has ever been taken or restored on a real server (a script and a local restore test now exist in `audit/ops/`). |
