"""Stubs for functions later modules provide, with their real signatures. Each only answers the
neutral value the spec gives until then."""

from __future__ import annotations

from typing import Any

from sqlalchemy.orm import Session

from app.core.auth.models import Account, AccountStatus

VERIFIED = {"code": "VERIFIED", "group": "QUALITY", "name_en": "Verified", "name_ar": "موثّقة", "icon": "verified"}


# STUB: replaced by module 2.15
def organization_tags(account: Account) -> list[dict[str, Any]]:
    """Tags on a public profile: Verified is derived for every Approved account (FR-OQST-03, D-30)."""
    return [VERIFIED] if account.status == AccountStatus.APPROVED.value else []


# replaced by module 2.13
def organization_rating(account: Account) -> dict[str, Any] | None:
    """{"average", "count"} of visible reviews; None = "No ratings yet" (FR-ORR-05)."""
    from sqlalchemy.orm import object_session

    from app.modules.orr.service import rating_summary

    return rating_summary(object_session(account), account.id)


# replaced by module 2.14
def featured_placements(session: Session) -> list[dict[str, Any]]:
    """Active placements for the browse slot (FR-ORA-04)."""
    from app.modules.ora.service import active_placements

    return active_placements(session)


# replaced by modules 2.6 (contacts) and 2.7 (donation_progress)
def on_match_confirmed(session: Session, match_id: Any) -> None:
    """SD §7.5: in the confirmation transaction, both handoff contacts prefilled from the profiles (2.6 C1)
    and the donation's progress row for the handoff timers (2.7 C1)."""
    from app.modules.dcc.service import create_contacts
    from app.modules.thc.service import ensure_progress

    create_contacts(session, match_id)
    ensure_progress(session, match_id)
