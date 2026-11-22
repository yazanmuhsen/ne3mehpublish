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

    # AI provider chosen by configuration (NFR-REL-05). Only the stub exists until D-16 is decided.
    ai_provider: Literal["stub"] = "stub"

    file_storage_dir: Path = Path("var/files")
    log_level: str = "INFO"

    # SD ED-13: requests per minute per IP and per email on public endpoints (an engineering value).
    rate_limit_per_minute: int = 10

    # Worker tuning (engineering choices, not business rules).
    worker_poll_seconds: float = 2.0
    job_lease_seconds: int = 300
    job_max_attempts: int = 5

    @property
    def effective_database_url(self) -> str:
        return self.test_database_url if self.env == "test" else self.database_url


@lru_cache
def get_config() -> Config:
    return Config()
