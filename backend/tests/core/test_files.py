"""GR-12 / NFR-SEC-06 uploads."""

from __future__ import annotations

import pytest
from fastapi import APIRouter, Request
from fastapi.testclient import TestClient

from app.core.db import new_session, unit_of_work
from app.core.files import MAX_FILE_BYTES, FileKind, LocalFileStore, StoredFile, receive_upload, store_file

PNG = b"\x89PNG\r\n\x1a\n" + b"\0" * 100
JPEG = b"\xff\xd8\xff\xe0" + b"\0" * 100
PDF = b"%PDF-1.7\n" + b"\0" * 100


@pytest.fixture(scope="module")
def store(tmp_path_factory) -> LocalFileStore:  # noqa: ANN001
    return LocalFileStore(tmp_path_factory.mktemp("files"))


@pytest.fixture(scope="module")
def upload_client(app, store) -> TestClient:  # noqa: ANN001
    r = APIRouter(prefix="/api/v1/_files")

    @r.post("/image")
    async def image(request: Request) -> dict:
        received = await receive_upload(request, FileKind.IMAGE, store=store)
        with unit_of_work() as uow:
            row = store_file(uow, received, purpose="LOGO", owner_account_id=None, store=store)
        return {"id": str(row.id), "type": row.content_type, "size": row.size_bytes, "key": row.storage_key}

    @r.post("/document")
    async def document(request: Request) -> dict:
        received = await receive_upload(request, FileKind.DOCUMENT, store=store)
        with unit_of_work() as uow:
            row = store_file(uow, received, purpose="DOC", owner_account_id=None, store=store)
        return {"type": row.content_type}

    @r.post("/document-then-fail")
    async def document_then_fail(request: Request) -> dict:
        received = await receive_upload(request, FileKind.DOCUMENT, store=store)
        key = None
        try:
            with unit_of_work() as uow:
                key = store_file(uow, received, purpose="DOC", owner_account_id=None, store=store).storage_key
                raise RuntimeError("later step of the same transaction failed")
        except RuntimeError:
            pass
        return {"exists": store.path_for(key).exists()}

    app.include_router(r)
    return TestClient(app, raise_server_exceptions=False)


def _code(r) -> str:  # noqa: ANN001
    return r.json()["error"]["code"]


def test_gr_12_type_from_content_not_client_header(upload_client, store):
    r = upload_client.post("/api/v1/_files/image", files={"file": ("photo.txt", PNG, "text/plain")})
    assert r.status_code == 200 and r.json()["type"] == "image/png" and r.json()["size"] == len(PNG)
    assert store.path_for(r.json()["key"]).read_bytes() == PNG


def test_gr_12_images_jpg_png_only(upload_client):
    assert upload_client.post("/api/v1/_files/image", files={"file": ("a.jpg", JPEG, "image/jpeg")}).status_code == 200
    r = upload_client.post("/api/v1/_files/image", files={"file": ("a.png", PDF, "image/png")})
    assert r.status_code == 415 and _code(r) == "FILE_TYPE_NOT_ALLOWED"


def test_gr_12_documents_pdf_jpg_png(upload_client):
    for content, expected in ((PDF, "application/pdf"), (JPEG, "image/jpeg"), (PNG, "image/png")):
        assert upload_client.post("/api/v1/_files/document", files={"file": ("d", content, "application/octet-stream")}).json()["type"] == expected
    r = upload_client.post("/api/v1/_files/document", files={"file": ("d.pdf", b"GIF89a....", "application/pdf")})
    assert _code(r) == "FILE_TYPE_NOT_ALLOWED"


def test_gr_12_exactly_5_mb_accepted(upload_client):
    content = PNG[:8] + b"\0" * (MAX_FILE_BYTES - 8)
    assert upload_client.post("/api/v1/_files/image", files={"file": ("big.png", content, "image/png")}).status_code == 200


def test_gr_12_over_5_mb_refused_while_receiving(upload_client, store):
    content = PNG[:8] + b"\0" * (MAX_FILE_BYTES - 7)
    r = upload_client.post("/api/v1/_files/image", files={"file": ("big.png", content, "image/png")})
    assert r.status_code == 413 and _code(r) == "FILE_TOO_LARGE"
    assert not any((store.base / "tmp").iterdir())


def test_gr_12_missing_file_is_validation_error(upload_client):
    r = upload_client.post("/api/v1/_files/image", data={"other": "x"})
    assert r.status_code == 400 and r.json()["error"]["fields"] == [{"field": "file", "code": "FIELD_REQUIRED"}]


def test_gr_12_failed_transaction_leaves_no_file_and_no_row(upload_client, store):
    r = upload_client.post("/api/v1/_files/document-then-fail", files={"file": ("d.pdf", PDF, "application/pdf")})
    assert r.json() == {"exists": False}
    with new_session() as s:
        assert s.query(StoredFile).count() == 0
    assert not any((store.base / "tmp").iterdir())
