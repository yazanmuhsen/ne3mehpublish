"""NFR-SEC-01: salted Argon2id hashes (SD ED-06). Rules (≥ 8, a letter and a digit) are BR-OVAM-04."""

from __future__ import annotations

import hashlib
import re
import secrets

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError, VerifyMismatchError

_hasher = PasswordHasher()
# Verified when the email is unknown, so both answers take the same time (FR-OVAM-04).
_DUMMY_HASH = _hasher.hash(secrets.token_urlsafe(16))

_LETTER = re.compile(r"[^\W\d_]")
_DIGIT = re.compile(r"\d")


def password_meets_rules(password: str) -> bool:
    return len(password) >= 8 and bool(_LETTER.search(password)) and bool(_DIGIT.search(password))


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password_hash: str | None, password: str) -> bool:
    try:
        return _hasher.verify(password_hash or _DUMMY_HASH, password) and password_hash is not None
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False


def needs_rehash(password_hash: str) -> bool:
    return _hasher.check_needs_rehash(password_hash)


def new_session_token() -> tuple[str, str]:
    """(token for the client, SHA-256 hex stored on the server). 256 bits of randomness."""
    token = secrets.token_urlsafe(32)
    return token, hash_token(token)


def hash_token(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()
