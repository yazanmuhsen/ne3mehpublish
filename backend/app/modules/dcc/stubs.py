"""Stubs for functions later modules provide, with their real signatures."""

from __future__ import annotations

import uuid

from sqlalchemy.orm import Session


# STUB: replaced by module 2.11
def report_filed(session: Session, report_id: uuid.UUID) -> None:
    """FR-AM-02: the report enters the administrators' queue (2.11 builds the queue screens and
    notifications); the report row itself is already stored by 2.6."""
    return None
