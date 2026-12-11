# Ne3meh: full test, fix and risk audit — final report

11 December 2026 · branch `audit/full-review` of `ne3mehpublish` · nothing was pushed to `main`, nothing was deployed, the demo was not touched.

Written for the team (third-year students), in plain language. Technical words are explained the first time they appear.

## 1. Executive summary

**The short version:** the server side of Ne3meh is solid and well tested. The app works against it. The audit found 13 bugs, none of them critical, fixed 11 and left 2 for you to decide. The biggest problems are not in the code: **the system is not hosted anywhere, has no privacy notice or terms, has never run on a real phone, and nobody has decided who is responsible if donated food makes someone ill.**

| Question | Answer |
|---|---|
| Does it do what the documents say? | Yes for 197 of the 208 numbered requirements, shown by automated tests. The other 11 cannot be tested without a real server, real users or the AI key (speed under load, 99% availability, AI accuracy, "usable without training"). |
| Is it safe? | The server was already careful (passwords hashed, every request checked for who is asking, uploads inspected). The audit closed 7 security gaps around it. No secret was found in the git history. No known vulnerable package. |
| Is it ready for a course demo? | Yes, on a laptop, today. |
| Is it ready for real organisations? | No. See section 5: hosting, backups on a real server, legal texts, phone testing. |

What "assumed" means here: your master prompt arrived with its [BRACKETS] empty. The audit filled them from the repository (main system = `backend/` plus the connected build of `mobile/`; demo = the published site; country = Jordan; no live URL exists). All assumptions are in `QUESTIONS.md` (A1 to A12).

## 2. Bugs found and fixed, by severity

Each fix has its own commit and at least one new test that failed before the fix and passes after it. Details, steps and root causes: `BUGS.md`.

**Critical:** none.

**High (2, both fixed)**
- BUG-001: a user who forgot the password could ask for a reset but had no way to finish it in the app. Now there is a page to paste the emailed link and choose a new password.
- BUG-007: the app kept the log-in token (the key that proves you are logged in) in an ordinary settings file. It is now in the phone's protected storage, as the requirement says.

**Medium (7: 6 fixed, 1 open)**
- BUG-002: the server sent none of the standard headers that tell browsers to be strict. Fixed.
- BUG-004: nothing stopped the server from starting in production with development settings (for example reset links written to a log file instead of emailed). It now refuses and says why. Fixed.
- BUG-005: one unusual character (NUL) in any text, even on the log-in page, made the server answer "unexpected error". Fixed.
- BUG-006: when a database statement failed, the error log contained people's data. Fixed.
- BUG-008: asking for page number 999999999999999999999 of any list crashed it. Fixed.
- BUG-011: the app forgot Arabic and came back in English after every restart. Fixed.
- BUG-013 (open): gold and green text is paler than the required contrast (3.3 and 4.3 against a required 4.5). The fix is a design choice: use your existing darker gold for small text. Question Q-12.

**Low (4: 3 fixed, 1 open)**
- BUG-003: the full technical list of server addresses was public. Hidden in production. Fixed.
- BUG-009: the app would have been offered to Android 7 to 9 and iOS 15, which you never planned to support. Fixed.
- BUG-010: the registration form refused passwords written with Arabic letters, although the server accepts them. Fixed.
- BUG-012 (open): a file that merely starts like a picture is accepted as a picture (it shows as a broken image; it cannot run). A proper fix needs a new component; recommended for later.

## 3. Test coverage and how to run the tests

One command from the repository root runs everything:

```bash
scripts/test_all.sh
```

| Suite | Tests | Result on the final run |
|---|---|---|
| Server (`backend/`) | 642 (620 before the audit, 22 added) | all pass, about 4 minutes |
| App, every screen in both languages (`mobile/`) | 267 (259 before) | all pass |
| App, connected mode (`mobile/test_live`) | 13 (8 before) | all pass |
| First app, kept for its tests (`mobile_legacy/`) | 252 | all pass |
| Code check of the server (bug and security rules) | — | clean |
| Code check of the app | — | no errors or warnings; 32 notes about old-style code |
| Known vulnerabilities in server packages | — | none |

Requirement coverage (`TEST_PLAN.md` has the full table): **165** requirements have a passing test that carries their ID, **25** more are tested under a narrower ID, **7** are removed by the document itself or were measured by hand, **11** cannot be tested here.

Also done by hand against a local copy only: hostile input, one organisation trying to read or change another's records (always refused), double submissions (one record), risky uploads (refused), and a real browser session of the connected app. A basic speed check gave 95% of list requests within 1.6 seconds on one development process, against a requirement of 3 seconds; that is not a load test.

**Not tested, and why:** real phones (none available), real email and push (need your accounts), the real AI (needs the key), load, screen readers, and any live URL (none exists).

## 4. Top 10 risks

Likelihood × impact, each from 1 to 5. Full register with 52 entries in seven categories: `RISKS.md`.

| # | Risk | Score | What reduces it |
|---|---|---|---|
| 1 | Not hosted anywhere: no HTTPS, no real environment | 20 | Choose a host, follow `ops/DEPLOYMENT.md` |
| 2 | Personal data collected with no privacy notice, consent or terms (Jordan's law No. 24 of 2023) | 20 | Drafts in `legal/`; a supervisor or lawyer must review; add a consent tick box |
| 3 | Never run on a real Android phone; never built for iPhone | 16 | Install the CI-built Android package on two phones this week |
| 4 | Donated food makes someone ill; nobody is named as responsible | 15 | Draft terms §4; ask a lawyer |
| 5 | No backup on a real server | 15 | `ops/backup.sh`, `ops/restore_test.sh` (restore tested locally) |
| 6 | Cannot delete or export a person's data on request | 12 | Decide retention; add "anonymise account" |
| 7 | Demo day failures (internet, sleeping server, AI key) | 12 | Run on one laptop, demo AI mode, the published demo as plan B, a video as plan C |
| 8 | Behind an HTTPS front, the log-in limit can block everyone or be bypassed | 12 | The exact start command in the guide |
| 9 | University ownership rules unknown; public repository with no licence | 12 | Ask the supervisor |
| 10 | Knowledge concentrated in one person; AI-assisted code nobody typed | 12 | Everyone runs the system once and explains one module |

## 5. What the team must do or decide

**This week**
1. Install the Android package from CI (artifact `ne3meh-android`) on two real phones and walk through `docs/demo/demo-script.md`.
2. Ask your supervisor: who is the legal operator, who reviews the privacy notice and terms, what are the university's rules on ownership and publishing (Q-5, Q-7, Q-10).
3. Start the outside accounts in parallel: host, AI key with a spending limit, Firebase, email sending, and Apple only if iPhone is in scope (Q-1, Q-4, Q-14).
4. Review this branch together and merge it yourselves (CLAUDE.md asks for a reviewer who did not write the code).

**Before any real organisation uses it**
5. Host it by the checklist in `ops/DEPLOYMENT.md`; schedule the backup; run the restore test once on the real server.
6. Show the reviewed privacy notice and terms in the app with a consent tick box.
7. Decide: lockout and "email already used" messages (Q-2), logging out other devices after a password reset (Q-3), data retention and deletion (Q-6), an administrator list of all offers and requests (Q-8), the real charity's name and logo in the sample data (Q-9), text colours (Q-12), who the administrators are (Q-13), and which of your three repositories is the real one (Q-11).

All 14 questions with a recommendation each: `QUESTIONS.md`.

## 6. What a professional team would do next

1. A staging environment that deploys automatically from `main`, and production that deploys only by a deliberate release.
2. Error tracking and uptime alerts from day one; a named person on call.
3. A load test (500 users at once) and a restore drill before launch, then every quarter.
4. An outside penetration test, and automatic dependency updates.
5. An accessibility pass with TalkBack and VoiceOver, and a usability session with five real charity and restaurant staff.
6. Open the app straight from the reset link; bundle the fonts; a licences page; remove the "Server" field from release builds.
7. Re-save uploaded pictures on the server (removes hidden location data, rejects fake files).
8. Split the app's largest screen files and move sample data out of them, one file at a time, each with tests first.
9. A data-protection review with a lawyer: transfers outside Jordan, minors in volunteering, food-donor liability.
10. Run the AI accuracy check on 100 Arabic and 100 English descriptions before trusting the AI in public.

## 7. What we learned

- **Passing tests are not the same as a finished product.** 1,100 tests passed before the audit, and a user still could not reset a password, because no test tried the whole journey in the real app. Test the journey, not only the pieces.
- **Requirements drift when parts are swapped.** Replacing the first app with the team's front end silently dropped things the documents promised (secure token storage, remembered language, minimum phone versions). After a big swap, re-read the requirement list line by line.
- **"The host will handle it" is a sentence to distrust.** HTTPS, backups, monitoring and headers were all left to a hosting layer that does not exist yet.
- **Unusual input finds bugs fast.** One odd character and one absurd number each crashed the server in under a minute of trying.
- **Vague requirements cannot be passed.** "Fast under normal load" and "usable without training" need a number and a method, or they stay unticked for ever.
- **Law and responsibility are part of the product.** For an app that moves food between organisations, who is responsible and what happens to people's data matter as much as the matching score.
- **Write down where the truth lives.** Three repositories and two apps cost more time in this audit than any bug.

## 8. Where everything is

| File | What |
|---|---|
| `audit/PROGRESS.md` | The phase checklist, final state |
| `audit/PROJECT_MAP.md` | Stack, folders, roles, all 137 server addresses, all 61 tables, settings, outside services |
| `audit/REQUIREMENTS.md` | Findings about the requirements, then all 208 IDs |
| `audit/TEST_PLAN.md` | Test categories, what was and was not tested, the requirement-to-test table |
| `audit/BUGS.md` | 13 bugs with steps, cause, fix and commit |
| `audit/RISKS.md` | 52 risks in seven categories |
| `audit/QUESTIONS.md` | 12 assumptions and 14 questions for you |
| `audit/legal/` | Drafts: privacy notice, terms, consent and cookies note, licence review. **All are drafts for a supervisor or lawyer; none is legal advice.** |
| `audit/ops/` | Backup script, restore test, deployment and monitoring guide |
| `scripts/test_all.sh` | Every check with one command |

## 9. Proof that the demo is untouched

`git diff origin/main..audit/full-review -- site scripts/build_site.sh` is empty. The published demo branch `gh-pages` is still at commit `4adc3ac` (06:45 UTC on 11 December, before the audit began) and was never pushed to. The app fixes live in `mobile/lib/`, which the demo build also uses, but the demo was not rebuilt, so the published demo is exactly what it was (assumption A8).

## 10. Honest limits of this audit

- It was done by an AI assistant playing eight roles, in one day, without phones, without a hosted server and without your outside accounts.
- Three early fixes share one commit instead of three (BUG-002, 003, 004).
- The legal section flags and drafts; it does not advise. The summary of Jordan's law comes from published law-firm summaries, not from the Arabic text of the law.
- The risk scores are judgement, not measurement.
