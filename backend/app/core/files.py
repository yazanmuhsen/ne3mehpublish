"""GR-12 uploads: type from content, size checked while receiving, visible only after commit.

Flow:
1. `receive_upload(request, kind)` streams the multipart body to a temp file, counting bytes
   and aborting past 5 MB (413 FILE_TOO_LARGE); the type comes from magic bytes, never from
   the client's header (415 FILE_TYPE_NOT_ALLOWED).
2. `store_file(uow, received, ...)` moves the bytes to their final key and inserts the
   stored_file row in the caller's transaction. Nothing references the key until the commit,
   so the file is visible only once fully stored and committed; on rollback the bytes are
   deleted. The caller swaps its reference (e.g. account.document_id) in the same transaction,
   so a failure keeps the previous file.
"""

from __future__ import annotations

import hashlib
import urllib.parse
import os
import uuid
from dataclasses import dataclass
from enum import StrEnum
from pathlib import Path

from fastapi import Request
from python_multipart.multipart import MultipartParser, parse_options_header
from sqlalchemy import ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.config import get_config
from app.core.db import Base, CreatedAt, UnitOfWork, UuidPk
from app.core.errors import AppError, ErrorCode, FieldCode, FieldError

MAX_FILE_BYTES = 5 * 1024 * 1024  # GR-12: each file ≤ 5 MB
_MULTIPART_OVERHEAD = 16 * 1024  # boundaries and part headers around the single file
_SNIFF_BYTES = 8


class FileKind(StrEnum):
    DOCUMENT = "DOCUMENT"  # PDF / JPG / PNG
    IMAGE = "IMAGE"  # JPG / PNG


_PDF, _PNG, _JPEG = "application/pdf", "image/png", "image/jpeg"
ALLOWED_TYPES: dict[FileKind, frozenset[str]] = {
    FileKind.DOCUMENT: frozenset({_PDF, _JPEG, _PNG}),
    FileKind.IMAGE: frozenset({_JPEG, _PNG}),
}


def sniff_content_type(head: bytes) -> str | None:
    if head.startswith(b"%PDF-"):
        return _PDF
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return _PNG
    if head.startswith(b"\xff\xd8\xff"):
        return _JPEG
    return None


class StoredFile(UuidPk, CreatedAt, Base):
    __tablename__ = "stored_file"

    owner_account_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("account.id", ondelete="RESTRICT"))
    purpose: Mapped[str] = mapped_column(String(40))
    content_type: Mapped[str] = mapped_column(String(40))
    size_bytes: Mapped[int]
    sha256: Mapped[str] = mapped_column(String(64))
    storage_key: Mapped[str] = mapped_column(String(200), unique=True)


# ---- storage ----------------------------------------------------------------------------------


class LocalFileStore:
    """Private local storage. A cloud bucket implementation can replace it (SD ED-08)."""

    def __init__(self, base_dir: Path) -> None:
        self.base = base_dir
        (self.base / "tmp").mkdir(parents=True, exist_ok=True)
        (self.base / "files").mkdir(parents=True, exist_ok=True)

    def new_temp_path(self) -> Path:
        return self.base / "tmp" / f"{uuid.uuid4().hex}.part"

    def path_for(self, key: str) -> Path:
        path = (self.base / "files" / key).resolve()
        if not path.is_relative_to((self.base / "files").resolve()):
            raise ValueError("invalid storage key")
        return path

    def put(self, temp: Path, key: str) -> None:
        target = self.path_for(key)
        target.parent.mkdir(parents=True, exist_ok=True)
        os.replace(temp, target)

    def delete(self, key: str) -> None:
        self.path_for(key).unlink(missing_ok=True)

    def open(self, key: str):  # noqa: ANN201 — binary file object
        return self.path_for(key).open("rb")


def get_file_store() -> LocalFileStore:
    return LocalFileStore(Path(get_config().file_storage_dir))


# ---- receiving ----------------------------------------------------------------------------------


@dataclass(frozen=True)
class ReceivedFile:
    temp_path: Path
    size_bytes: int
    content_type: str
    sha256: str

    def discard(self) -> None:
        self.temp_path.unlink(missing_ok=True)


class _TooLarge(Exception):
    pass


class _FieldTooLarge(Exception):
    pass


MAX_TEXT_FIELD_BYTES = 4096  # a text part of a multipart form (names, numbers, addresses)
MAX_TEXT_FIELDS = 40


@dataclass(frozen=True)
class ReceivedForm:
    """Text fields of a multipart form plus the one optional file part."""

    fields: dict[str, str]
    file: ReceivedFile | None

    def discard(self) -> None:
        if self.file is not None:
            self.file.discard()


async def receive_form(
    request: Request,
    kind: FileKind,
    *,
    file_field: str = "file",
    store: LocalFileStore | None = None,
) -> ReceivedForm:
    """Stream a multipart/form-data body: text parts (≤ 4 KB each) and at most one file part
    named `file_field`, written to a temp file while counting bytes (GR-12). The file type is
    checked from its content. A form without the file part returns `file=None`."""
    store = store or get_file_store()
    ctype, params = parse_options_header(request.headers.get("content-type", ""))
    boundary = params.get(b"boundary")
    if ctype == b"application/x-www-form-urlencoded":
        # A form without a file (e.g. an Independent volunteer's registration) may come URL-encoded;
        # the 64 KB body limit applies to it (core/body_limit.py).
        body = (await request.body()).decode("utf-8", errors="replace")
        pairs = urllib.parse.parse_qsl(body, keep_blank_values=True)
        return ReceivedForm({k: val for k, val in pairs}, None)
    if ctype != b"multipart/form-data" or not boundary:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(file_field, FieldCode.FIELD_REQUIRED)])

    declared = request.headers.get("content-length")
    limit = MAX_FILE_BYTES + _MULTIPART_OVERHEAD + MAX_TEXT_FIELDS * MAX_TEXT_FIELD_BYTES
    if declared and declared.isdigit() and int(declared) > limit:
        raise AppError(ErrorCode.FILE_TOO_LARGE)

    temp = store.new_temp_path()
    digest = hashlib.sha256()
    fields: dict[str, bytearray] = {}
    state: dict = {"part": None, "files": 0, "size": 0, "head": b"", "hname": b"", "hval": b"", "headers": {}}
    out = temp.open("wb")

    def on_part_begin() -> None:
        state["headers"] = {}
        state["part"] = None

    def on_header_field(data: bytes, start: int, end: int) -> None:
        state["hname"] += data[start:end]

    def on_header_value(data: bytes, start: int, end: int) -> None:
        state["hval"] += data[start:end]

    def on_header_end() -> None:
        state["headers"][state["hname"].lower()] = state["hval"]
        state["hname"], state["hval"] = b"", b""

    def on_headers_finished() -> None:
        _, disp = parse_options_header(state["headers"].get(b"content-disposition", b""))
        name = disp.get(b"name", b"").decode("utf-8", errors="replace")
        if b"filename" in disp:
            if name == file_field:
                state["files"] += 1
                state["part"] = ("file", name)
            return  # other file parts are ignored
        if len(fields) >= MAX_TEXT_FIELDS and name not in fields:
            raise _FieldTooLarge
        fields[name] = bytearray()
        state["part"] = ("text", name)

    def on_part_data(data: bytes, start: int, end: int) -> None:
        part = state["part"]
        if part is None:
            return
        chunk = data[start:end]
        if part[0] == "text":
            buf = fields[part[1]]
            buf += chunk
            if len(buf) > MAX_TEXT_FIELD_BYTES:
                raise _FieldTooLarge
            return
        if state["files"] > 1:
            return
        state["size"] += len(chunk)
        if state["size"] > MAX_FILE_BYTES:
            raise _TooLarge
        if len(state["head"]) < _SNIFF_BYTES:
            state["head"] += chunk[: _SNIFF_BYTES - len(state["head"])]
        digest.update(chunk)
        out.write(chunk)

    parser = MultipartParser(
        boundary,
        {
            "on_part_begin": on_part_begin,
            "on_header_field": on_header_field,
            "on_header_value": on_header_value,
            "on_header_end": on_header_end,
            "on_headers_finished": on_headers_finished,
            "on_part_data": on_part_data,
        },
    )
    try:
        async for chunk in request.stream():
            parser.write(chunk)
        parser.finalize()
    except _TooLarge:
        out.close()
        temp.unlink(missing_ok=True)
        raise AppError(ErrorCode.FILE_TOO_LARGE) from None
    except _FieldTooLarge:
        out.close()
        temp.unlink(missing_ok=True)
        raise AppError(ErrorCode.VALIDATION_ERROR) from None
    except BaseException:
        out.close()
        temp.unlink(missing_ok=True)
        raise
    out.close()

    text = {k: bytes(v).decode("utf-8", errors="replace") for k, v in fields.items()}
    if state["files"] == 0 or state["size"] == 0:
        temp.unlink(missing_ok=True)
        return ReceivedForm(text, None)
    content_type = sniff_content_type(state["head"])
    if content_type not in ALLOWED_TYPES[kind]:
        temp.unlink(missing_ok=True)
        raise AppError(ErrorCode.FILE_TYPE_NOT_ALLOWED)
    return ReceivedForm(text, ReceivedFile(temp, state["size"], content_type, digest.hexdigest()))


async def receive_upload(
    request: Request,
    kind: FileKind,
    *,
    field_name: str = "file",
    store: LocalFileStore | None = None,
) -> ReceivedFile:
    """Exactly one file part named `field_name` (required)."""
    form = await receive_form(request, kind, file_field=field_name, store=store)
    if form.file is None:
        raise AppError(ErrorCode.VALIDATION_ERROR, fields=[FieldError(field_name, FieldCode.FIELD_REQUIRED)])
    return form.file


def store_file(
    uow: UnitOfWork,
    received: ReceivedFile,
    *,
    purpose: str,
    owner_account_id: uuid.UUID | None,
    store: LocalFileStore | None = None,
) -> StoredFile:
    """Store the bytes, then insert the row in the caller's transaction (store-then-commit)."""
    store = store or get_file_store()
    key = f"{purpose.lower()}/{uuid.uuid4().hex}"
    try:
        store.put(received.temp_path, key)
    finally:
        received.discard()
    uow.on_rollback(lambda: store.delete(key))
    row = StoredFile(
        owner_account_id=owner_account_id,
        purpose=purpose,
        content_type=received.content_type,
        size_bytes=received.size_bytes,
        sha256=received.sha256,
        storage_key=key,
    )
    uow.session.add(row)
    return row
