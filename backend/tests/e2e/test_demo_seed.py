"""P16 STEP 5 — the demo kit's data script runs on an empty database and leaves a consistent story.

It goes through the API only, so this is also one more end-to-end pass over modules 2.1–2.16 on the real
clock (the autouse GR-10 check then verifies every status log it produced).
"""

from __future__ import annotations

from sqlalchemy import func, select

from app.core.db import new_session
from app.demo_seed import DONOR, RECEIVER, Demo
from app.modules.aidm.models import DonationMatch
from app.modules.dcm.models import Offer
from app.seed import seed


def test_demo_seed_builds_the_whole_story_through_the_api(client, demo_ai):
    seed()
    demo = Demo(client)
    counts = demo.run()
    assert counts["offers"] == 8 and counts["requests"] == 6  # 6 offers + 2 Drafts from the description
    with new_session() as s:
        statuses = dict(s.execute(select(DonationMatch.status, func.count()).group_by(DonationMatch.status)).all())
        offers = dict(s.execute(select(Offer.status, func.count()).group_by(Offer.status)).all())
    assert statuses["CONFIRMED"] == 2 and statuses["COMPLETED"] == 1 and statuses["RECEIVER_ACCEPTED"] == 1 and statuses["PENDING"] >= 1
    assert (offers["MATCHED"], offers["UNDER_REVIEW"], offers["COMPLETED"], offers["DRAFT"]) == (1, 1, 1, 2)
    # What each demo role opens first has something to show.
    assert demo.call("GET", "/donations?view=ACTIVE", DONOR)["total"] == 2  # one agreed, one Under Review
    assert demo.call("GET", "/donations?view=COMPLETED", RECEIVER)["total"] == 1
    assert demo.call("GET", "/matches/inbox", DONOR)["total"] >= 1
    assert demo.call("GET", "/placements/active", RECEIVER)["placements"][0]["label"] == "FEATURED"
    home = demo.call("GET", "/admin/dashboard", "admin@ne3meh.test")
    home = home["dashboard"]
    assert home["pending_registrations"] >= 1 and home["unresolved_reports"] == 1 and len(home["under_review_donations"]) == 1
