"""P16 STEP 3 — notifications for every event of the §2.8 catalogue that is built.

Two checks: (1) every event code is raised somewhere in the application, except the ones a recorded
decision leaves unused; (2) every in-app event reaches the center and has its push text in Arabic and
English through the real outbox. The flows in test_flows.py check the events of each module in context.
"""

from __future__ import annotations

import pathlib
import re

from sqlalchemy import select

from app.core.auth.models import Category as OrgCategory
from app.core.db import new_session, unit_of_work
from app.modules import na
from app.modules.na.events import Channel, EventCode, channels
from app.modules.na.models import Notification
from app.modules.na.templates import push_text
from tests.conftest import login, make_account
from tests.e2e.conftest import work

APP = pathlib.Path(__file__).resolve().parents[2] / "app"
# Kept in the enum by Q-16 but not raised: reviews are kept or removed, never restored (Q-28, D-28).
NOT_RAISED_BY_DECISION = {"REVIEW_RESTORED"}


def test_fr_na_every_catalogue_event_is_raised_by_a_module():
    source = "".join(p.read_text(encoding="utf-8") for p in APP.rglob("*.py")
                     if p.name not in ("events.py", "templates.py", "catalogue_text.py"))
    missing = {e.value for e in EventCode if not re.search(rf"\b{e.value}\b", source)}
    # The three account decisions are raised from one table in 2.1 (f"ACCOUNT_{…}"); flow a) proves APPROVED end to end.
    missing -= {"ACCOUNT_APPROVED", "ACCOUNT_REJECTED", "ACCOUNT_REACTIVATED"}
    assert missing == NOT_RAISED_BY_DECISION, sorted(missing)


def test_fr_na_every_in_app_event_reaches_the_center_and_has_push_text_in_both_languages(client, fixed_clock):
    ar = make_account(category=OrgCategory.BUSINESS, language="AR")
    en = make_account(category=OrgCategory.CHARITY, language="EN")
    in_app = [e for e in EventCode if Channel.IN_APP in channels(e)]
    with unit_of_work() as uow:
        for e in in_app:
            na.notify(uow.session, [ar.id, en.id], e, {}, None)
    work()  # push delivery (LOG provider) after commit
    for acc in (ar, en):
        got = client.get("/api/v1/notifications", headers=login(client, acc), params={"page": 1}).json()
        assert got["total"] == len(in_app) and got["unread_count"] == len(in_app)
    with new_session() as s:
        rows = s.execute(select(Notification)).scalars().all()
        assert len(rows) == 2 * len(in_app) and all(r.push_status != "PENDING" for r in rows)
    arabic = re.compile(r"[؀-ۿ]")
    for e in in_app:
        title_en, body_en = push_text(e.value, {}, "EN")
        title_ar, body_ar = push_text(e.value, {}, "AR")
        assert title_en and not arabic.search(title_en + body_en), e
        assert arabic.search(title_ar) and (not body_ar or arabic.search(body_ar)), e  # some bodies are only the values
        assert e.value not in (title_en, title_ar), e  # a real text, not the code
