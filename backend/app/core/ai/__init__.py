"""AI provider chosen by configuration (AI_PROVIDER): "stub" (no AI, NFR-REL-05), "anthropic" (Q-25) or
"demo" (scripted stand-in for demos and live checks, no network)."""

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
    if provider == "demo":
        from app.core.ai.demo import DemoAi

        return DemoAi()
    if provider == "anthropic":
        from app.core.ai.anthropic_provider import AnthropicAi

        return AnthropicAi()
    raise RuntimeError(f"unknown AI_PROVIDER: {provider}")
