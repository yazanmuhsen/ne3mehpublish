"""Outbox pollers: modules with their own outbox tables (SD ED-03: notification, email_outbox, …)
register a function the worker calls on every poll, next to the generic job queue.

A poller claims its own due rows (SKIP LOCKED + lease) and returns how many it handled.
"""

from __future__ import annotations

import logging
from collections.abc import Callable

log = logging.getLogger("ne3meh.pollers")

Poller = Callable[[], int]
_POLLERS: dict[str, Poller] = {}


def outbox_poller(name: str) -> Callable[[Poller], Poller]:
    def register(fn: Poller) -> Poller:
        if name in _POLLERS:
            raise ValueError(f"poller {name!r} already registered")
        _POLLERS[name] = fn
        return fn

    return register


def registered_pollers() -> dict[str, Poller]:
    return dict(_POLLERS)


def run_pollers() -> int:
    """One pass over every poller; a failing poller is logged and never stops the others."""
    handled = 0
    for name, poller in _POLLERS.items():
        try:
            handled += poller()
        except Exception:  # noqa: BLE001
            log.exception("outbox poller %s failed", name)
    return handled
