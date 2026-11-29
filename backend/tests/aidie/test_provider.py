"""The real provider without the network (Q-25): request shape, answer parsing, error mapping."""

from __future__ import annotations

import json
from types import SimpleNamespace

import anthropic
import httpx2
import pytest

from app.core.ai.anthropic_provider import AnthropicAi, extract_schema, parse_extract
from app.core.ai.interface import AiError, ExtractRequest
from app.modules.aidie.jobs import INSTRUCTION, build_request


class FakeMessages:
    def __init__(self, answer) -> None:  # noqa: ANN001
        self.answer = answer
        self.calls: list[dict] = []

    def create(self, **kwargs):  # noqa: ANN003, ANN201
        self.calls.append(kwargs)
        if isinstance(self.answer, Exception):
            raise self.answer
        return self.answer


def provider(answer) -> tuple[AnthropicAi, FakeMessages]:  # noqa: ANN001
    messages = FakeMessages(answer)
    return AnthropicAi(client=SimpleNamespace(beta=SimpleNamespace(messages=messages))), messages


def reply(payload: object, stop_reason: str = "end_turn") -> SimpleNamespace:
    text = payload if isinstance(payload, str) else json.dumps(payload)
    return SimpleNamespace(stop_reason=stop_reason, content=[SimpleNamespace(type="text", text=text)])


GOOD = {"items": [{"item_name": "rice", "quantity": "20", "unit": "KG", "category": "PACKAGED_FOOD", "expiry_date": None,
                   "notes": None, "ambiguous_fields": []}]}


def test_q_25_request_carries_only_the_instruction_codes_and_masked_text():
    ai, messages = provider(reply(GOOD))
    ai.extract(build_request("20 kg rice, call 0791234567"))
    call = messages.calls[0]
    assert call["messages"] == [{"role": "user", "content": "20 kg rice, call [phone]"}]
    assert INSTRUCTION in call["system"] and "PACKAGED_FOOD" in call["system"] and "LITRES" in call["system"]
    assert call["output_config"]["format"]["type"] == "json_schema"
    assert call["fallbacks"] == "default" and call["betas"] == ["server-side-fallback-2026-07-01"]
    assert call["model"] == "claude-opus-5-5"


def test_q_25_answer_is_parsed_exactly():
    ai, _ = provider(reply(GOOD))
    result = ai.extract(build_request("20 kg rice"))
    it = result.items[0]
    assert (it.name, str(it.quantity), it.unit, it.category, it.ambiguous_fields) == ("rice", "20", "KG", "PACKAGED_FOOD", ())


def test_fr_aidie_06_anything_outside_the_agreed_structure_is_ai_response_invalid():
    for bad in ("not json", {"things": []}, {"items": ["rice"]}, {"items": [{"item_name": 5}]}):
        with pytest.raises(AiError) as e:
            parse_extract(bad if isinstance(bad, str) else json.dumps(bad))
        assert e.value.code == "AI_RESPONSE_INVALID"
    for stop in ("refusal", "max_tokens"):
        ai, _ = provider(reply(GOOD, stop_reason=stop))
        with pytest.raises(AiError) as e:
            ai.extract(build_request("x"))
        assert e.value.code == "AI_RESPONSE_INVALID"


def test_fr_aidie_06_provider_errors_map_to_failure_codes():
    request = httpx2.Request("POST", "https://api.anthropic.com/v1/messages")
    cases = [
        (anthropic.APITimeoutError(request=request), "AI_TIMEOUT"),
        (anthropic.APIConnectionError(request=request), "AI_UNAVAILABLE"),
        (anthropic.InternalServerError("boom", response=httpx2.Response(500, request=request), body=None), "AI_UNAVAILABLE"),
        (anthropic.RateLimitError("slow down", response=httpx2.Response(429, request=request), body=None), "AI_UNAVAILABLE"),
    ]
    for exc, expected in cases:
        ai, _ = provider(exc)
        with pytest.raises(AiError) as e:
            ai.extract(build_request("x"))
        assert e.value.code == expected


def test_br_aidie_06_quantity_that_is_not_a_number_stays_empty_later():
    result = parse_extract(json.dumps({"items": [{**GOOD["items"][0], "quantity": "ten or twelve"}]}))
    assert not result.items[0].quantity.is_finite()  # 2.3 validation turns it into an empty field (AMBIGUOUS)


def test_q_25_schema_is_closed():
    schema = extract_schema(("A",), ("KG",))
    item = schema["properties"]["items"]["items"]
    assert schema["additionalProperties"] is False and item["additionalProperties"] is False
    assert set(item["required"]) == {"item_name", "quantity", "unit", "category", "expiry_date", "notes", "ambiguous_fields"}


def test_nfr_rel_05_same_type_and_explain_still_fall_back():
    ai, _ = provider(reply(GOOD))
    assert ai.explain(None).source == "TEMPLATE"  # type: ignore[arg-type]
    assert ai.same_type([]) == {}
    assert ExtractRequest("t", (), ()).instruction == ""
