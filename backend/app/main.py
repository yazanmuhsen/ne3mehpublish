"""FastAPI application: `uvicorn app.main:app`."""

from __future__ import annotations

import logging
import uuid
from collections.abc import Awaitable, Callable

from fastapi import APIRouter, FastAPI, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.exc import InterfaceError, OperationalError

from app.api import health
from app.core.body_limit import BodySizeLimit
from app.core.config import get_config
from app.modules.aidie import router as aidie_router
from app.modules.aidm import router as aidm_router
from app.modules.dcc import router as dcc_router
from app.modules.thc import router as thc_router
from app.modules.itr import router as itr_router
from app.modules.ora import router as ora_router
from app.modules.oqst import router as oqst_router
from app.modules.usvr import router as usvr_router
from app.modules.am import router as am_router
from app.modules.orr import router as orr_router
from app.modules.cnm import router as cnm_router
from app.modules.dcm import router as dcm_router
from app.modules.na import router as na_router
from app.modules.ovam import router as ovam_router
from app.core.errors import AppError, ErrorCode, error_response, install_error_handlers
from app.core.logging import configure_logging, request_id_var
from app.models import load_all_models

API_PREFIX = "/api/v1"  # GR-04
log = logging.getLogger("ne3meh.api")


def create_app() -> FastAPI:
    configure_logging()
    load_all_models()
    app = FastAPI(title="Ne3meh API", version="0.1.0", openapi_url=f"{API_PREFIX}/openapi.json", docs_url=f"{API_PREFIX}/docs", redoc_url=None)
    install_error_handlers(app)

    @app.middleware("http")
    async def request_context(request: Request, call_next: Callable[[Request], Awaitable[Response]]) -> Response:
        rid = request.headers.get("x-request-id") or uuid.uuid4().hex
        token = request_id_var.set(rid)
        try:
            response = await call_next(request)
        except (OperationalError, InterfaceError) as exc:
            # Database unreachable or connection lost: nothing was changed (System Design §10.3).
            log.error("database unavailable", exc_info=exc, extra={"method": request.method, "path": request.url.path})
            response = error_response(AppError(ErrorCode.SERVICE_UNAVAILABLE))
        except Exception as exc:  # noqa: BLE001 — the user only ever receives a code
            log.error("unhandled error", exc_info=exc, extra={"method": request.method, "path": request.url.path})
            response = error_response(AppError(ErrorCode.SERVER_ERROR))
        finally:
            request_id_var.reset(token)
        response.headers["X-Request-ID"] = rid
        return response

    app.add_middleware(BodySizeLimit)  # SD §13.4: JSON bodies ≤ 64 KB (Q-10)
    origins = [o.strip() for o in get_config().cors_origins.split(",") if o.strip()]
    if origins:  # only for browser clients (web build of the app); off by default
        app.add_middleware(CORSMiddleware, allow_origins=origins, allow_methods=["*"], allow_headers=["*"],
                           expose_headers=["X-Request-ID", "Content-Disposition"])

    api = APIRouter(prefix=API_PREFIX)
    api.include_router(health.router)
    api.include_router(ovam_router.router)  # 2.1 (also login, logout, /me, language)
    api.include_router(na_router.router)  # 2.8
    api.include_router(dcm_router.router)  # 2.2
    api.include_router(cnm_router.router)  # 2.4
    api.include_router(aidie_router.router)  # 2.3
    api.include_router(aidm_router.router)  # 2.5
    api.include_router(dcc_router.router)  # 2.6
    api.include_router(thc_router.router)  # 2.7
    api.include_router(itr_router.router)  # 2.10
    api.include_router(orr_router.router)  # 2.13
    api.include_router(ora_router.router)  # 2.14
    api.include_router(oqst_router.router)  # 2.15
    api.include_router(usvr_router.router)  # 2.16
    api.include_router(am_router.router)  # 2.11
    app.include_router(api)
    return app


app = create_app()
