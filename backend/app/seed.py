"""Development seed: `python -m app.seed`. Idempotent; refused when ENV=prod.

One administrator, one Approved organization per category (BR-OVAM-01), one Pending and one
Rejected (with a reason, for the resubmit demo). Every account shares the development password
SEED_PASSWORD below — a test value for local machines only. The same accounts exist in the
app's MockBackend (mobile/lib/features/ovam/data/mock_backend.dart).
"""

from __future__ import annotations

import logging
import os
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

from sqlalchemy import select

from app.core.audit import ActorType, write_admin_action, write_status_log
from app.core.auth.models import CATEGORY_TYPE, Account, AccountStatus, AccountStatusLog, Category, Language, Role, StatusEvent
from app.core.auth.passwords import hash_password
from app.core.config import get_config
from app.core.db import unit_of_work
from app.core.files import ReceivedFile, StoredFile, store_file
from app.core.logging import configure_logging
from app.models import load_all_models

log = logging.getLogger("ne3meh.seed")

SEED_PASSWORD = "Ne3meh-dev-2026"  # development/test only — never used in production

SAMPLE_PDF = (
    b"%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n"
    b"3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 120]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>endobj\n"
    b"4 0 obj<</Length 44>>stream\nBT /F1 14 Tf 20 60 Td (Sample licence) Tj ET\nendstream endobj\n"
    b"5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj\ntrailer<</Root 1 0 R>>\n%%EOF\n"
)


@dataclass(frozen=True)
class SeedAccount:
    email: str
    name: str
    role: Role
    status: AccountStatus
    category: Category | None
    language: Language
    extra: dict = field(default_factory=dict)
    reject_reason: str | None = None


def _org(reg: str | None, address: str, contact: str, phone: str, lat: float | None = None, lng: float | None = None,
         participants: int | None = None, description: str | None = None) -> dict:
    return {"registration_number": reg, "address_text": address, "contact_person_name": contact, "phone": phone,
            "latitude": lat, "longitude": lng, "participant_count": participants, "description": description}


SEED_ACCOUNTS: tuple[SeedAccount, ...] = (
    SeedAccount("admin@ne3meh.test", "Ne3meh Admin", Role.ADMIN, AccountStatus.APPROVED, None, Language.EN),
    SeedAccount("donator@ne3meh.test", "مطعم الياسمين", Role.ORG, AccountStatus.APPROVED, Category.BUSINESS, Language.AR,
                _org("200145", "شارع الرينبو 12، جبل عمّان", "سارة خالد", "+962791234567", 31.9515, 35.9239,
                     description="مطعم عائلي منذ 1998، نتبرع بالوجبات الفائضة يومياً.")),
    SeedAccount("receiver@ne3meh.test", "جمعية الخير الخيرية", Role.ORG, AccountStatus.APPROVED, Category.CHARITY, Language.AR,
                _org("CH-7781", "شارع الجامعة 45، عمّان", "أحمد يوسف", "+962795551234", 32.0136, 35.8711,
                     description="نخدم 300 أسرة في شرق عمّان.")),
    SeedAccount("school@ne3meh.test", "Amman Model School", Role.ORG, AccountStatus.APPROVED, Category.SCHOOL, Language.EN,
                _org("EDU-3321", "Abdoun, Amman", "Rana Haddad", "+962776661234")),
    SeedAccount("university@ne3meh.test", "Al-Balqa Applied University — Volunteers Club", Role.ORG, AccountStatus.APPROVED,
                Category.UNIVERSITY, Language.EN, _org("UNI-0910", "Salt", "Omar Saleh", "+962788881234")),
    SeedAccount("volunteer@ne3meh.test", "Helping Hands Volunteers", Role.ORG, AccountStatus.APPROVED, Category.INDEPENDENT_VOLUNTEER,
                Language.EN, _org(None, "Irbid", "Lina Nasser", "+962799991234", participants=8)),
    SeedAccount("pending@ne3meh.test", "سوبرماركت النور", Role.ORG, AccountStatus.PENDING, Category.BUSINESS, Language.AR,
                _org("301777", "الزرقاء، شارع السعادة", "خالد منصور", "+962797771234", 32.0728, 36.0880)),
    SeedAccount("rejected@ne3meh.test", "Fresh Mart", Role.ORG, AccountStatus.REJECTED, Category.BUSINESS, Language.EN,
                _org("12", "Sweileh, Amman", "Ali Kareem", "+962791110000", 32.0200, 35.8400),
                reject_reason="The licence image is unreadable. Please upload a clear copy."),
)


def _sample_document(uow, owner) -> StoredFile:  # noqa: ANN001
    fd, name = tempfile.mkstemp(suffix=".pdf")
    os.close(fd)  # Windows: an open handle blocks moving the file into the store
    tmp = Path(name)
    tmp.write_bytes(SAMPLE_PDF)
    row = store_file(uow, ReceivedFile(tmp, len(SAMPLE_PDF), "application/pdf", "seed"), purpose="REGISTRATION_DOCUMENT",
                     owner_account_id=owner)
    uow.session.flush()
    return row


def seed() -> list[str]:
    if get_config().env == "prod":
        raise SystemExit("refusing to seed a production database")
    created: list[str] = []
    password_hash = hash_password(SEED_PASSWORD)
    with unit_of_work() as uow:
        s = uow.session
        admin = s.execute(select(Account).where(Account.email == SEED_ACCOUNTS[0].email)).scalar_one_or_none()
        for spec in SEED_ACCOUNTS:
            if s.execute(select(Account.id).where(Account.email == spec.email)).first():
                continue
            org_type, kind = CATEGORY_TYPE[spec.category] if spec.category else (None, None)
            doc = _sample_document(uow, None) if spec.category and spec.category != Category.INDEPENDENT_VOLUNTEER else None
            account = Account(
                email=spec.email, password_hash=password_hash, role=spec.role.value, status=spec.status.value,
                category=spec.category.value if spec.category else None, org_type=org_type.value if org_type else None,
                kind=kind.value if kind else None, name=spec.name, preferred_language=spec.language.value,
                document_file_id=doc.id if doc else None, **spec.extra,
            )
            s.add(account)
            s.flush()
            if doc is not None:
                doc.owner_account_id = account.id
            if spec.role == Role.ADMIN:
                admin = account
            else:
                # GR-10: the history registration and an administrator's decision leave.
                write_status_log(s, AccountStatusLog, account_id=account.id, from_status=None, to_status=AccountStatus.PENDING.value,
                                 event=StatusEvent.REGISTERED.value, actor_type=ActorType.ORGANIZATION, actor_id=account.id)
                if spec.status != AccountStatus.PENDING:
                    event = StatusEvent.REJECTED if spec.status == AccountStatus.REJECTED else StatusEvent.APPROVED
                    write_status_log(s, AccountStatusLog, account_id=account.id, from_status=AccountStatus.PENDING.value,
                                     to_status=spec.status.value, event=event.value, reason=spec.reject_reason,
                                     actor_type=ActorType.ADMIN, actor_id=admin.id)
                    write_admin_action(s, admin_id=admin.id, action=f"ACCOUNT_{event.value}", target_type="account",
                                       target_id=account.id, reason=spec.reject_reason, details={"seed": True})
            created.append(spec.email)
    return created


def main() -> None:
    configure_logging()
    load_all_models()
    created = seed()
    log.info("seed done: %d account(s) created %s", len(created), created)


if __name__ == "__main__":
    main()
