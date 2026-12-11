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

## Questions only you can answer

(Filled in as the audit goes. Each has the safest assumption next to it.)
