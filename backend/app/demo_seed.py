"""Demo kit data (integration phase, STEP 5): `python -m app.demo_seed`.

Fills a development database with a realistic Arabic/English story on top of the development accounts
of `app.seed`. Nothing is written to the tables directly: every record is made through the API, in
this process, exactly as the app would (register → approve, offers, requests, matching, acceptance,
chat, arrangement, handoff, reviews, a problem report, volunteering, a featured placement), and the
worker's code runs between the steps. So the demo data obeys every rule and carries its real logs.

The AI steps use the scripted demo provider (app/core/ai/demo.py) whatever AI_PROVIDER says, so the kit
needs no API key. Refuses to run in production and does nothing when demo data is already there.
"""

from __future__ import annotations

import logging
import os
import uuid
from datetime import timedelta
from typing import Any

os.environ.setdefault("RATE_LIMIT_PER_MINUTE", "100000")  # this process logs in many times in a few seconds

from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import func, select  # noqa: E402

from app.core import clock  # noqa: E402
from app.core.ai.demo import DemoAi  # noqa: E402
from app.core.config import get_config  # noqa: E402
from app.core.db import new_session  # noqa: E402
from app.core.jobs import dispatch_once  # noqa: E402
from app.core.jobs.pollers import run_pollers  # noqa: E402
from app.core.logging import configure_logging  # noqa: E402
from app.models import load_all_jobs, load_all_models  # noqa: E402
from app.seed import SAMPLE_PDF, SEED_PASSWORD, seed  # noqa: E402

log = logging.getLogger("ne3meh.demo_seed")
API = "/api/v1"

DONOR, RECEIVER, SCHOOL, GROUP, ADMIN = ("donator@ne3meh.test", "receiver@ne3meh.test", "school@ne3meh.test",
                                         "volunteer@ne3meh.test", "admin@ne3meh.test")
BAKERY = {"category": "BUSINESS", "name": "مخبز السنابل", "registration_number": "204512", "address_text": "شارع مكة 88، عمّان",
          "latitude": "31.9720", "longitude": "35.8605", "contact_person_name": "ليلى حداد", "email": "bakery@ne3meh.test",
          "phone": "+962796003344", "password": SEED_PASSWORD, "preferred_language": "AR"}
ORPHANS = {"category": "CHARITY", "name": "Sanabel Orphans Care", "registration_number": "CH-9034", "address_text": "Tla' Al-Ali, Amman",
           "latitude": "31.9930", "longitude": "35.8660", "contact_person_name": "Huda Kamal", "email": "orphans@ne3meh.test",
           "phone": "+962781112233", "password": SEED_PASSWORD, "preferred_language": "EN"}


class Demo:
    def __init__(self, client: TestClient) -> None:
        self.c = client
        self.sessions: dict[str, dict[str, str]] = {}
        self.today = clock.amman_today()

    # ---- helpers -------------------------------------------------------------------------------------------------
    def day(self, n: int) -> str:
        return (self.today + timedelta(days=n)).isoformat()

    def h(self, email: str) -> dict[str, str]:
        if email not in self.sessions:
            r = self.c.post(f"{API}/auth/login", json={"email": email, "password": SEED_PASSWORD})
            assert r.status_code == 200, r.text
            self.sessions[email] = {"Authorization": f"Bearer {r.json()['session']['token']}"}
        return self.sessions[email]

    def call(self, method: str, path: str, who: str, expect: int | tuple[int, ...] = (200, 201, 202, 204), **kw: Any) -> Any:
        r = self.c.request(method, API + path, headers=self.h(who), **kw)
        ok = (expect,) if isinstance(expect, int) else expect
        assert r.status_code in ok, f"{method} {path} as {who}: {r.status_code} {r.text}"
        return r.json() if r.content else None

    @staticmethod
    def work() -> None:
        """What the worker process does between two steps."""
        for _ in range(100):
            busy = False
            while dispatch_once():
                busy = True
            while run_pollers():
                busy = True
            if not busy:
                return

    def windows(self) -> list[dict[str, str]]:
        return [{"date": self.day(1), "start_time": "10:00", "end_time": "12:00"}, {"date": self.day(2), "start_time": "16:00", "end_time": "18:00"}]

    def offer(self, who: str, lat: float, lng: float, address: str, **f: Any) -> dict[str, Any]:
        body = {"client_request_id": str(uuid.uuid4()), "availability_start": self.day(0), "availability_end": self.day(3), "notes": None,
                "handling": {"refrigerated": False, "sealed_packaging": True, "fits_passenger_car": True},
                "pickup_address_text": address, "pickup_latitude": lat, "pickup_longitude": lng, "collection_windows": self.windows()}
        body.update(f)
        return self.call("POST", "/offers", who, json=body)["offer"]

    def request(self, who: str, lat: float, lng: float, address: str, **f: Any) -> dict[str, Any]:
        body = {"client_request_id": str(uuid.uuid4()), "urgency": "LOW", "open_until": self.day(5), "address_text": address,
                "latitude": lat, "longitude": lng, "collection_windows": self.windows()}
        body.update(f)
        return self.call("POST", "/requests", who, json=body)["request"]

    def proposal(self, who: str, offer_id: str, request_id: str) -> str:
        page = 1
        while True:
            got = self.call("GET", f"/matches/inbox?page={page}", who)
            for p in got["items"]:
                if p["offer"]["id"] == offer_id and p["request"]["id"] == request_id:
                    return p["id"]
            if page * got["page_size"] >= got["total"]:
                raise AssertionError(f"no proposal for offer {offer_id} and request {request_id}")
            page += 1

    def confirm(self, donor: str, charity: str, offer_id: str, request_id: str) -> str:
        mid = self.proposal(charity, offer_id, request_id)
        self.call("POST", f"/matches/{mid}/accept", charity)
        assert self.call("POST", f"/matches/{mid}/accept", donor)["confirmed"] is True
        self.work()
        return mid

    def say(self, who: str, did: str, text: str) -> None:
        self.call("POST", f"/donations/{did}/messages", who, json={"client_request_id": str(uuid.uuid4()), "body": text})

    def agree(self, donor: str, charity: str, did: str, location: str, notes: str) -> None:
        self.call("POST", f"/donations/{did}/arrangement/proposals", donor, json={
            "transport_method": "CHARITY_COLLECTS", "date": self.day(1), "start_time": "10:30", "location_text": location, "notes": notes})
        self.call("POST", f"/donations/{did}/arrangement/accept", charity, json={"expected_version": 1})

    # ---- the story -----------------------------------------------------------------------------------------------
    def run(self) -> dict[str, int]:
        c = self.c
        # 1. Two more organizations register and an administrator approves them (2.1, 2.8).
        for form in (BAKERY, ORPHANS):
            r = c.post(f"{API}/auth/register", data=form, files={"document": ("licence.pdf", SAMPLE_PDF, "application/pdf")})
            assert r.status_code == 201, r.text
            self.call("POST", f"/admin/accounts/{r.json()['account']['id']}/approve", ADMIN, json={})
        self.work()
        bakery, orphans = BAKERY["email"], ORPHANS["email"]
        d_pin, r_pin, b_pin, o_pin = (31.9515, 35.9239), (32.0136, 35.8711), (31.9720, 35.8605), (31.9930, 35.8660)
        d_addr, r_addr, b_addr, o_addr = "شارع الرينبو 12، جبل عمّان", "شارع الجامعة 45، عمّان", "شارع مكة 88، عمّان", "Tla' Al-Ali, Amman"

        # 2. What the charities need (2.4).
        need_meals = self.request(RECEIVER, *r_pin, r_addr, item_name="وجبات", category="COOKED_FOOD", quantity="60", unit="PIECES",
                                  urgency="HIGH", needed_by=self.day(3), open_until=self.day(3), notes="لإفطار 60 شخصاً في مركز الجمعية.")
        need_rice = self.request(RECEIVER, *r_pin, r_addr, item_name="أرز", category="PACKAGED_FOOD", quantity="40", unit="KG",
                                 urgency="MEDIUM", notes="للطرود الغذائية الشهرية.")
        need_milk = self.request(RECEIVER, *r_pin, r_addr, item_name="حليب", category="PACKAGED_FOOD", quantity="20", unit="BOXES")
        self.request(RECEIVER, *r_pin, r_addr, item_name="حفاضات أطفال", category="HYGIENE_PRODUCTS", quantity="50", unit="BOXES",
                     urgency="MEDIUM", notes="مقاسات 3 و 4.")
        need_jackets = self.request(orphans, *o_pin, o_addr, item_name="Jackets", category="CLOTHING", quantity="30", unit="PIECES",
                                    urgency="HIGH", needed_by=self.day(5), notes="Children aged 6 to 12.")
        need_bread = self.request(orphans, *o_pin, o_addr, item_name="خبز", category="PACKAGED_FOOD", quantity="100", unit="PIECES")
        self.work()

        # 3. What the businesses offer (2.2); matching runs after each (2.5).
        meals = self.offer(DONOR, *d_pin, d_addr, item_name="وجبات أرز ودجاج", category="COOKED_FOOD", quantity="40", unit="PIECES",
                           expiry_date=self.day(1), availability_end=self.day(1), notes="علب مغلقة، 10 وجبات في كل كرتونة.",
                           handling={"refrigerated": True, "sealed_packaging": True, "fits_passenger_car": True},
                           collection_windows=[{"date": self.day(1), "start_time": "10:00", "end_time": "12:00"}])
        rice = self.offer(DONOR, *d_pin, d_addr, item_name="أرز بسمتي", category="PACKAGED_FOOD", quantity="25", unit="KG",
                          expiry_date=self.day(120), notes="أكياس 5 كغ.")
        jackets = self.offer(DONOR, *d_pin, d_addr, item_name="Winter jackets", category="CLOTHING", quantity="30", unit="PIECES",
                             notes="New, mixed sizes for children.")
        milk = self.offer(DONOR, *d_pin, d_addr, item_name="حليب طويل الأمد", category="PACKAGED_FOOD", quantity="12", unit="BOXES",
                          expiry_date=self.day(60))
        self.offer(DONOR, *d_pin, d_addr, item_name="School notebooks", category="SCHOOL_SUPPLIES", quantity="200", unit="PIECES",
                   notes="A4, 80 pages.")
        bread = self.offer(bakery, *b_pin, b_addr, item_name="خبز عربي", category="PACKAGED_FOOD", quantity="100", unit="PIECES",
                           expiry_date=self.day(2), availability_end=self.day(2), notes="مخبوز اليوم.")
        self.work()

        # 4. An active donation: confirmed, the two sides talk and agree the pickup (2.6).
        active = self.confirm(DONOR, RECEIVER, meals["id"], need_meals["id"])
        self.say(DONOR, active, "مرحباً، الوجبات جاهزة غداً من الساعة العاشرة.")
        self.say(RECEIVER, active, "شكراً لكم. سيحضر السائق سامي بسيارة فان بيضاء.")
        self.agree(DONOR, RECEIVER, active, d_addr, "الباب الخلفي للمطعم، اسألوا عن سارة.")

        # 5. A completed donation with both reviews (2.7, 2.9, 2.10, 2.13).
        done = self.confirm(DONOR, RECEIVER, rice["id"], need_rice["id"])
        self.say(RECEIVER, done, "هل يمكن الاستلام غداً صباحاً؟")
        self.agree(DONOR, RECEIVER, done, d_addr, "5 أكياس.")
        self.call("POST", f"/donations/{done}/confirmations", DONOR, json={"answer": "HANDED_OVER"})
        self.call("POST", f"/donations/{done}/confirmations", RECEIVER,
                  json={"answer": "RECEIVED", "received_quantity": "24", "note": "كيس واحد كان ناقصاً كيلوغراماً."})
        self.call("POST", f"/donations/{done}/reviews", RECEIVER, json={
            "client_request_id": str(uuid.uuid4()), "overall_rating": 5, "quality_rating": 5, "condition_rating": 4, "freshness_rating": 5,
            "quantity_matched": False, "comment": "تعامل ممتاز وتغليف جيد."})
        self.call("POST", f"/donations/{done}/reviews", DONOR, json={
            "client_request_id": str(uuid.uuid4()), "overall_rating": 5, "communication_rating": 5, "coordination_rating": 4,
            "punctuality_rating": 5, "comment": "حضروا في الموعد تماماً."})

        # 6. A donation that went wrong: problem report, "Did not happen", now Under Review for the administrator (2.6, 2.7, 2.11).
        trouble = self.confirm(DONOR, orphans, jackets["id"], need_jackets["id"])
        self.agree(DONOR, orphans, trouble, d_addr, "Ask for Sara at the front desk.")
        self.call("POST", f"/donations/{trouble}/reports", orphans, json={
            "client_request_id": str(uuid.uuid4()), "problem_type": "NO_SHOW", "description": "Nobody was at the restaurant at the agreed time."})
        self.call("POST", f"/donations/{trouble}/confirmations", orphans, json={"answer": "DID_NOT_HAPPEN", "reason": "We waited 40 minutes; nobody came."})

        # 7. Proposals still waiting: one untouched, one accepted by the charity only (2.5).
        self.proposal(DONOR, milk["id"], need_milk["id"])
        waiting = self.proposal(orphans, bread["id"], need_bread["id"])
        self.call("POST", f"/matches/{waiting}/accept", orphans)

        # 8. "Describe your surplus": two Drafts wait for the donor's review (2.3).
        self.call("POST", "/ai-extractions", DONOR, json={
            "client_request_id": str(uuid.uuid4()),
            "description": f"عندنا 15 كيلو عدس و 6 صناديق عصير تنتهي {self.day(45)}"})
        self.work()

        # 9. Volunteering: one opportunity with applications, one still empty (2.16).
        opp = self.call("POST", "/opportunities", RECEIVER, json={
            "client_request_id": str(uuid.uuid4()), "title": "يوم تغليف الطرود الغذائية", "activity_description": "تجهيز 300 طرد غذائي لأسر الحي.",
            "responsibilities": "فرز المواد، التعبئة، تحميل الطرود.", "volunteers_needed": 20, "address_text": r_addr, "latitude": r_pin[0],
            "longitude": r_pin[1], "date": self.day(5), "start_time": "09:00", "end_time": "13:00", "required_skills": None, "minimum_age": 14})["opportunity"]
        self.call("POST", "/opportunities", orphans, json={
            "client_request_id": str(uuid.uuid4()), "title": "Winter clothes sorting", "activity_description": "Sorting donated winter clothes by size.",
            "responsibilities": "Sorting, folding, labelling boxes.", "volunteers_needed": 6, "address_text": o_addr, "latitude": o_pin[0],
            "longitude": o_pin[1], "date": self.day(8), "start_time": "10:00", "end_time": "14:00", "required_skills": None, "minimum_age": 16})
        first = self.call("POST", f"/opportunities/{opp['id']}/applications", SCHOOL, json={
            "client_request_id": str(uuid.uuid4()), "participant_count": 12, "note": "Grade 10 students with two teachers.",
            "contact_name": "Rana Haddad", "contact_phone": "+962776661234", "declaration_accepted": True})["application"]
        self.call("POST", f"/opportunities/{opp['id']}/applications", GROUP, json={
            "client_request_id": str(uuid.uuid4()), "participant_count": 8, "note": None,
            "contact_name": "Lina Nasser", "contact_phone": "+962799991234", "declaration_accepted": True})
        self.call("POST", f"/applications/{first['id']}/accept", RECEIVER, json={})

        # 10. The administrator features the restaurant for a month (2.14).
        donor_id = self.call("GET", "/me", DONOR)["account"]["id"]
        self.call("POST", "/admin/placements", ADMIN, json={
            "organization_id": donor_id, "label": "FEATURED", "start_date": self.day(0), "end_date": self.day(30)})
        self.work()

        with new_session() as s:
            from app.modules.aidm.models import DonationMatch
            from app.modules.dcm.models import Offer
            from app.modules.cnm.models import Request
            from app.modules.na.models import Notification

            return {name: s.execute(select(func.count()).select_from(model)).scalar_one()
                    for name, model in (("offers", Offer), ("requests", Request), ("proposals_and_donations", DonationMatch), ("notifications", Notification))}


def main() -> None:
    configure_logging()
    if get_config().env == "prod":
        raise SystemExit("refusing to seed a production database")
    load_all_models()
    load_all_jobs()
    seed()
    with new_session() as s:
        from app.modules.dcm.models import Offer

        if s.execute(select(func.count()).select_from(Offer)).scalar_one():
            log.info("demo data is already there: nothing to do")
            return
    # The scripted provider for the AI steps of the story, whatever AI_PROVIDER is set to.
    from app.modules.aidie import jobs as aidie_jobs
    from app.modules.aidm import engine, explain

    demo_ai = DemoAi()
    for module in (engine, explain, aidie_jobs):
        module.get_ai = lambda: demo_ai  # type: ignore[attr-defined]

    from app.main import app

    counts = Demo(TestClient(app)).run()
    log.info("demo data ready: %s", counts)


if __name__ == "__main__":
    main()
