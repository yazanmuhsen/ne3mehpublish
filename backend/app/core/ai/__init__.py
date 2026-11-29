"""AI provider chosen by configuration (AI_PROVIDER): "stub" (no AI, NFR-REL-05) or "anthropic" (Q-25)."""

from __future__ import annotations

from functools import lru_cache

from app.core.ai.interface import AiProvider
from app.core.ai.stub import StubAi
from app.core.config import get_config


@lru_cache
def get_ai() -> AiProvider:
    provider = get_config().ai_provider
    if provider == "stub":
        return StubAi()
    if provider == "anthropic":
        from app.core.ai.anthropic_provider import AnthropicAi

        return AnthropicAi()
    raise RuntimeError(f"unknown AI_PROVIDER: {provider}")
