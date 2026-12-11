> **DRAFT — must be reviewed by our supervisor/university or a qualified lawyer before use**
>
> A reviewer's summary, not legal advice.

# Licences of what Ne3meh uses

| What | Licence found | Allows this use? | What it asks |
|---|---|---|---|
| Backend packages (FastAPI, SQLAlchemy, Pydantic, Alembic, APScheduler, argon2 and others, 53 in total) | MIT, BSD, Apache-2.0, PSF, one MPL-2.0 | Yes | Keep the licence texts with what you distribute |
| psycopg (database driver, 3 packages) | LGPL-3.0 | Yes: the server only uses it and is not handed out to users | If you ever change psycopg itself, publish that change |
| App packages (Flutter, flutter_map, google_fonts, http, file_picker, flutter_secure_storage, shared_preferences and what they pull in, 93 in total) | BSD 71, MIT 17, Apache-2.0 4, MPL-2.0 1 | Yes | Show the licence texts in the app |
| Typefaces: IBM Plex Sans, IBM Plex Sans Arabic, Amiri, Cinzel, Cormorant Garamond, Playfair Display (through Google Fonts) | SIL Open Font License | Yes | Do not sell the fonts by themselves. They are downloaded from Google when first used; bundling them in the app is allowed and better for privacy |
| Icons | Material Icons (Apache-2.0) | Yes | — |
| Map data and map pictures | OpenStreetMap, ODbL for the data; the free tile servers have their own usage policy | For light use only | Visible "© OpenStreetMap contributors" (the app shows it); no bulk download; access can be withdrawn without notice; heavy or commercial use should move to a paid or own tile server |
| Images in `mobile/assets/` (`ne3meh*.png`, `splash_*.png`) | Made by the team (assumed) | — | Confirm nobody used a stock or AI-generated image with restrictions |
| `mobile/assets/tkiyet.png` and the name "Tkiyet Um Ali" in sample data | A real charity's logo and name | **Not without permission** | Ask the charity or replace with an invented one (risk R-24, question Q-9) |
| Sample texts and names of businesses in sample data | Invented (assumed) | — | Check none is a real business |
| AI service (Anthropic API) | Commercial terms | Yes for business use | No training on your content by the provider; follow the usage policy; you are responsible for what you send |
| Datasets | None used. The AI test sets in `backend/tests/*/data/` were written for the project | — | — |

Missing today: the repository itself has **no LICENSE file** (question Q-7), and the app has no page that shows the licence texts. Flutter has one built in: `showLicensePage(context: context)` behind a line in the settings screen is enough.

Not checked: the exact licence of every indirect package version was read from the licence file each package ships, not from a legal database.
