from __future__ import annotations

import uuid

from pydantic import Field

from app.core.auth.models import Account, Language
from app.core.schemas import ApiModel, TrimmedStr


class LoginIn(ApiModel):
    email: TrimmedStr = Field(min_length=3, max_length=254)
    password: str = Field(min_length=1, max_length=200)


class MeOut(ApiModel):
    """What the app needs to route by role and status (GR-01) and to apply the language (FR-BIA-03)."""

    id: uuid.UUID
    email: str
    role: str
    status: str
    category: str | None
    org_type: str | None
    kind: str | None
    name: str
    language: Language

    @classmethod
    def of(cls, account: Account) -> MeOut:
        return cls(
            id=account.id,
            email=account.email,
            role=account.role,
            status=account.status,
            category=account.category,
            org_type=account.org_type,
            kind=account.kind,
            name=account.name,
            language=Language(account.language),
        )


class LoginOut(ApiModel):
    token: str
    account: MeOut


class LanguageIn(ApiModel):
    language: Language
