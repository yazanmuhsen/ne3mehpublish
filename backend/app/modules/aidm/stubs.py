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


# STUB: replaced by module 2.13
def organization_rating(account: Account) -> dict[str, Any] | None:
    """{"average", "count"} of visible reviews; None = "No ratings yet" (FR-ORR-05)."""
    return None


# STUB: replaced by module 2.14
def featured_placements(session: Session) -> list[dict[str, Any]]:
    """Active placements for the browse slot (FR-ORA-04); none until 2.14."""
    return []


# STUB: replaced by module 2.6
def on_match_confirmed(session: Session, match_id: Any) -> None:
    """SD §7.5: donation_progress and the two handoff_contact rows are created by 2.6/2.7 (C16)."""
    return None
