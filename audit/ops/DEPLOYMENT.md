# Putting Ne3meh on a real server: checklist and settings

Written by the DevOps / SRE hat. Nothing here has been done: the audit never deploys. It is the list to follow when the team picks a host (question Q-1 in `../QUESTIONS.md`).

## 1. The pieces

| Piece | What runs | Count |
|---|---|---|
| Database | PostgreSQL 16 (managed by the host if possible: it then takes the backups for you) | 1 |
| API | `uvicorn app.main:app` from `backend/` | 1 or more |
| Worker | `python -m app.worker` from `backend/` (sends notifications, runs matching and the timers) | exactly 1 is enough; a second one waits as a spare |
| File folder | `FILE_STORAGE_DIR`: uploaded documents and photos. Must be a disk that survives a restart and is shared by API and worker | 1 |
| HTTPS front | The host's own (Render, Railway, Fly) or Caddy / nginx in front of the API | 1 |

Three separate environments, each with its own database and its own settings: **dev** (your laptop), **staging** (a copy on the host for trying things, `ENV=dev` or `test` is fine), **production** (`ENV=prod`). Never point a laptop at the production database.

## 2. Settings for production (environment variables, never in git)

| Variable | Value |
|---|---|
| `ENV` | `prod` |
| `DATABASE_URL` | the host's address, with a long random password, not `ne3meh:ne3meh` |
| `FILE_STORAGE_DIR` | a persistent disk |
| `EMAIL_PROVIDER` | `SMTP`, with `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD`, `SMTP_STARTTLS=true`, `SMTP_FROM` |
| `PUSH_PROVIDER` | `FCM` with `FCM_CREDENTIALS_FILE` once Firebase exists, `LOG` until then |
| `AI_PROVIDER` | `anthropic` with `ANTHROPIC_API_KEY`, or `stub` (the app works without AI) |
| `CORS_ORIGINS` | only if the web build is used: its exact `https://` address |
| `RATE_LIMIT_PER_MINUTE` | leave the default (10) |

Since the audit, the API and the worker **refuse to start** in production when one of these is still a development value, and say which one.

## 3. Starting the API correctly behind the HTTPS front

```bash
cd backend
uv run alembic upgrade head            # first, once per release
uv run uvicorn app.main:app --host 0.0.0.0 --port 8000 \
    --workers 2 --no-server-header \
    --proxy-headers --forwarded-allow-ips="<the address of your HTTPS front>"
uv run python -m app.worker            # a second process
uv run python -m app.admin create      # once: the first administrator (the system owner does this)
```

- `--proxy-headers` with the right `--forwarded-allow-ips` matters for security: without it the API sees every visitor as the same address (the front's), and the limit of 10 public requests a minute per address becomes one shared limit for the whole world. One person could then block log-in for everybody. **Never** use `--forwarded-allow-ips="*"` unless the API port is unreachable from the internet except through the front; otherwise anyone can fake their address and switch the limit off.
- `--no-server-header` stops telling visitors which server software runs.
- HTTPS only: the front must redirect `http://` to `https://`. The API then adds the "HTTPS only from now on" header by itself.
- Do not run `python -m app.seed` or `app.demo_seed` on production. They refuse anyway.

## 4. Before the first real user

- [ ] HTTPS works and `http://` redirects.
- [ ] `GET /api/v1/health` answers 200; `GET /api/v1/docs` answers 404.
- [ ] A registration email and a password-reset email really arrive.
- [ ] The first backup exists **and** `audit/ops/restore_test.sh` passed on it.
- [ ] Monitoring (section 6) is on and one alert has been tried on purpose.
- [ ] The privacy notice and terms are reviewed and shown in the app (`audit/legal/`).
- [ ] The app was built with `--dart-define=LIVE=true --dart-define=API_BASE_URL=https://<host>/api/v1` and **without** `SEED_PASSWORD`.

## 5. Backups (NFR-REL-02, NFR-REL-03)

- Daily: `audit/ops/backup.sh` from the host's scheduler (cron: `0 2 * * *`), or the managed database's own daily backup plus the file folder.
- Copy the backup folder somewhere else and encrypt it (it holds personal data).
- Monthly: `audit/ops/restore_test.sh <backup folder>`. It restores into a scratch database, counts the rows and removes the scratch database. It was run in the audit on the local development database and passed.
- Recovery in 4 hours (NFR-REL-03) is realistic only if someone has done the restore at least once. Write down who.

## 6. Logging and monitoring (free options are enough)

| What to watch | How | Alert when |
|---|---|---|
| Is it up? | A free uptime checker (UptimeRobot, Better Stack) on `https://<host>/api/v1/health` every 5 minutes | 2 failures in a row |
| Errors | The API logs one JSON line per problem with a request id. Search for `"unhandled error"` and `"database unavailable"`. Optional: Sentry's free plan | any `unhandled error` |
| Worker alive | Log line of the worker every poll; notifications stuck in `PENDING` | no worker line for 5 minutes |
| Attacks on log-in | Count of `RATE_LIMITED` and `ACCOUNT_LOCKED` answers | a sudden jump |
| Disk | The file folder and the database size | 80% full |
| AI cost | The provider's own usage page; set a monthly spending limit there | limit reached |

Logs no longer contain the values of failed database statements (BUG-006). They can still contain an email address inside a database message; treat logs as personal data: restrict who can read them and delete them after 30 days.

## 7. Single points of failure (accepted for a student project, say so openly)

One database, one file disk, one region, one worker that matters, and three people who know how it works. If the database host is down, the app is down; the API answers 503 and changes nothing. The realistic protection is the daily backup and a written restore procedure.

## 8. Host limits to check before choosing

Free plans often sleep after inactivity (the first request then takes 30 to 60 seconds, which breaks the 3-second requirement and looks like a crash at a presentation), delete free databases after some weeks, and give no persistent disk (uploaded documents would vanish on every restart). Pick a plan with an always-on process, a persistent disk and a database that is not deleted.
