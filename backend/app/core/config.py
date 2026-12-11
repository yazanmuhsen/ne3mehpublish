"""Process configuration from environment variables / backend/.env.

Business values (Part I §6) are NOT here: they live in the settings tables (core/settings.py).
"""

from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic_settings import BaseSettings, SettingsConfigDict


class Config(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    env: Literal["dev", "test", "prod"] = "dev"
    database_url: str = "postgresql+psycopg://ne3meh:ne3meh@localhost:5432/ne3meh"
    test_database_url: str = "postgresql+psycopg://ne3meh:ne3meh@localhost:5432/ne3meh_test"

    # AI provider chosen by configuration (NFR-REL-05). "stub" works without the AI (tests, offline);
    # "anthropic" is the real provider (Q-25), which needs ANTHROPIC_API_KEY (kept out of git);
    # "demo" is a scripted stand-in for demos and live checks (pattern rules, not a model).
    ai_provider: Literal["stub", "anthropic", "demo"] = "stub"
    anthropic_api_key: str | None = None
    ai_model: str = "claude-opus-5-5"
    # SD ED-21: the extraction call's time limit and when a PROCESSING extraction counts as stuck (Q-24).
    ai_extract_timeout_seconds: float = 15.0
    extraction_stuck_seconds: int = 120
    extraction_lease_seconds: int = 60

    # Browser clients (the Flutter web build) need CORS; the phone app does not. Comma-separated origins,
    # e.g. "http://localhost:8080,https://example.github.io". Empty = no CORS headers (the default).
    cors_origins: str = ""

    file_storage_dir: Path = Path("var/files")
    log_level: str = "INFO"

    # SD ED-13: requests per minute per IP and per email on public endpoints (an engineering value).
    rate_limit_per_minute: int = 10

    # Worker tuning (engineering choices, not business rules).
    worker_poll_seconds: float = 1.0  # SD §11.4: at most 1 s so extraction meets NFR-PERF-03
    job_lease_seconds: int = 300
    job_max_attempts: int = 5

    # Notifications (2.8). Providers chosen by configuration, like the AI (NFR-REL-05).
    # LOG writes the localized message to the log instead of sending it (development, tests).
    push_provider: Literal["LOG", "FCM"] = "LOG"
    fcm_credentials_file: Path | None = None  # Firebase service-account JSON (Q-17), kept out of git
    email_provider: Literal["LOG", "SMTP"] = "LOG"
    smtp_host: str = "localhost"
    smtp_port: int = 1025  # Mailpit in docker compose
    smtp_user: str | None = None
    smtp_password: str | None = None
    smtp_starttls: bool = False
    smtp_from: str = "Ne3meh <no-reply@ne3meh.local>"
    # SD §12.3: back-off 1, 2, 4, 8, 16 min; FAILED after 6 attempts.
    notification_max_attempts: int = 6
    notification_batch_size: int = 50

    @property
    def effective_database_url(self) -> str:
        return self.test_database_url if self.env == "test" else self.database_url


def production_problems(config: Config) -> list[str]:
    """What is unsafe about this configuration for ENV=prod; empty when it is fine (or not prod).

    The API and the worker refuse to start in production while this list is not empty, so a
    forgotten development default (database password, stand-in AI, emails written to the log,
    an open or plain-HTTP browser origin) cannot reach real users unnoticed.
    """
    if config.env != "prod":
        return []
    problems: list[str] = []
    if "ne3meh:ne3meh@" in config.database_url:
        problems.append("DATABASE_URL still uses the development user and password (ne3meh:ne3meh).")
    if config.ai_provider == "demo":
        problems.append("AI_PROVIDER=demo is a scripted stand-in for demos; use stub or anthropic.")
    if config.ai_provider == "anthropic" and not config.anthropic_api_key:
        problems.append("AI_PROVIDER=anthropic needs ANTHROPIC_API_KEY.")
    if config.email_provider == "LOG":
        problems.append("EMAIL_PROVIDER=LOG writes password-reset links to the log instead of sending them; use SMTP.")
    if config.push_provider == "FCM" and config.fcm_credentials_file is None:
        problems.append("PUSH_PROVIDER=FCM needs FCM_CREDENTIALS_FILE.")
    for origin in (o.strip() for o in config.cors_origins.split(",") if o.strip()):
        if origin == "*" or not origin.startswith("https://"):
            problems.append(f"CORS_ORIGINS entry {origin!r} must be one exact https:// origin.")
    return problems


def require_safe_production(config: Config) -> None:
    problems = production_problems(config)
    if problems:
        raise RuntimeError("Unsafe production configuration:\n- " + "\n- ".join(problems))


@lru_cache
def get_config() -> Config:
    return Config()
