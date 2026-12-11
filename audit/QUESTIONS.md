# Questions for the team, and the assumptions made meanwhile

The master prompt arrived with its [BRACKETS] unfilled. These are the values the audit used.

| # | Placeholder | Assumed | Why |
|---|---|---|---|
| A1 | Demo (do not touch) | The published demo: `site/`, `scripts/build_site.sh`, branch `gh-pages`, and the link https://yazanmuhsen.github.io/ne3mehpublish/demo/ | That is the thing teammates use for screenshots. The demo and the real app are built from the **same** Flutter code in `mobile/` (the demo is the default build), so fixing the app changes shared files. The published demo is not rebuilt or republished by this audit, so the link keeps showing exactly what it shows today. |
| A2 | Main system | `backend/` (API, worker, AI layer) and the live build of `mobile/` | "the project to be published" |
| A3 | Live main URL | None exists. The API is not hosted anywhere. | So the "read-only checks against the live URL" of Phase 7 have nothing to run against. |
| A4 | Documents | `docs/specs/Ne3meh_Developer_Requirements.md` (authority), System Design docx, `openapi.yaml`, FRS docx, `docs/contracts/`, `docs/plan/`, `README.md`, `CLAUDE.md` | CLAUDE.md §2 gives this order |
| A5 | Country | Jordan (Personal Data Protection Law No. 24 of 2023) | The requirement document names Jordan and Asia/Amman |
| A6 | Test accounts | The seeded development accounts (`python -m app.seed`, `python -m app.demo_seed`) on a throwaway local database | |
| A7 | How to run | `README.md` | |

## More assumptions made during the audit

| # | Topic | Assumed | Why |
|---|---|---|---|
| A8 | Shared files between demo and main app | `mobile/lib/` is used by both builds. The audit changed files there (bug fixes) and did **not** rebuild or republish the demo, so the published demo is unchanged. Nothing in `site/`, `scripts/build_site.sh` or the `gh-pages` branch was touched. | The demo is a build of the same code with sample data; there is no separate demo source folder to avoid. If you want the demo frozen in source too, say so and the fixes can be moved behind the live-build flag. |
| A9 | "Local or staging copy" | The local PostgreSQL in the audit machine, databases `ne3meh` and `ne3meh_test`, both throwaway. | No staging exists. |
| A10 | Password alphabet | "A letter and a digit" means any script, as the server already does. | BUG-010 |
| A11 | Minimum phone versions | Android 10 and iOS 16 as the requirement document says. | BUG-009 |
| A12 | Legal drafts | Written for an operator in Jordan with organisations as users. | A5 |

## Questions only you can answer

Each has the audit's recommendation and what was assumed meanwhile. None of them blocked the audit.

| # | Question | Recommendation | Assumed meanwhile |
|---|---|---|---|
| Q-1 | Where will the server run, and who pays? (Render, Railway, Fly, a university machine.) This also decides whether the "Server" field on the log-in page can go. | A small paid plan with an always-on process, a persistent disk and a managed PostgreSQL; follow `ops/DEPLOYMENT.md`. | Nothing is hosted. |
| Q-2 | Lockout and "email already used" tell strangers which emails have accounts, and let anyone lock an organisation out for 15 minutes. Keep as the document says, or soften? | Keep for the course (it is what the document and its tests say); soften before real users. | Kept. |
| Q-3 | Should a password reset log out all other devices, and should sessions have a longest lifetime? | Yes to both (30 days). Needs a change of A-OVAM-17 in the document first. | Not changed. |
| Q-4 | Is iPhone in scope for the course? It needs a Mac and a paid Apple developer account. | Decide now; if yes, start the Apple account today. | Android only is tested by CI builds. |
| Q-5 | Who is the legal operator named in the privacy notice (a person, the university, an organisation), and who reviews the drafts in `legal/`? May the consent tick box and its record be added to the requirements? | Ask the supervisor this week. Add the tick box. | Drafts only; nothing shown in the app. |
| Q-6 | How long is data kept, and may an account's personal fields be anonymised on request although GR-11 says nothing is ever deleted? | Yes: anonymise the personal fields, keep the donation records. | Nothing is deleted. |
| Q-7 | University rules on ownership and publishing; which licence for the public repository, or make it private? | Ask the supervisor; until then the repository has no licence (nobody may reuse it). | Left public, as you decided earlier. |
| Q-8 | Should administrators get a list of all offers and all requests (two new endpoints)? | Yes; add it to the requirement document first. | Not built. |
| Q-9 | Do you have permission to use the name and logo of Tkiyet Um Ali in the sample data and the demo? | Replace with an invented charity unless you have written permission. | Left as is (it is in the demo). |
| Q-10 | Who is responsible if donated food makes someone ill? | Get the supervisor's or a lawyer's view; see draft terms §4. | Draft only. |
| Q-11 | Which repository is the single source of truth from now on: `ne3mehpublish`, or should everything be copied back to `ne3meh`? | Pick one and archive the others. | All audit work is in `ne3mehpublish`, branch `audit/full-review`. |
| Q-12 | May the gold and green text colours be darkened to reach the required contrast (BUG-013)? | Yes, with the existing darker gold for small text. | Not changed. |
| Q-13 | Who are the administrators who approve organisations, and who reports a data breach within 24 / 72 hours? | Name two people. | — |
| Q-14 | The accounts that only you can create: Anthropic API key, Firebase project, email (SMTP) account. | Start all three this week; set a monthly spending limit on the AI key. | Stand-ins are used. |
