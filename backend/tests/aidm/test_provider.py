"""2.5 real AI calls (STEP 5) against a fake Anthropic client: what is sent, parsing, failures."""

from __future__ import annotations

import json
from decimal import Decimal

import anthropic
import httpx2
import pytest

from app.core.ai.interface import AiError, ExplainRequest, SameTypePair
from tests.aidie.test_provider import provider, reply

PAIRS = [SameTypePair("p0", "PACKAGED_FOOD", "rice", "basmati rice"), SameTypePair("p1", "PACKAGED_FOOD", "rice", "milk")]


def test_fr_aidm_03_same_type_sends_only_keys_categories_and_masked_names():
    ai, messages = provider(reply({"answers": [{"pair_key": "p0", "same_type": True, "reason": "both rice"},
                                               {"pair_key": "p1", "same_type": False, "reason": "rice vs milk"}]}))
    out = ai.same_type(PAIRS)
    assert (out["p0"].same_type, out["p0"].source, out["p1"].same_type) == (True, "AI", False)
    sent = json.loads(messages.calls[0]["messages"][0]["content"])
    assert sent == {"pairs": [{"pair_key": "p0", "category": "PACKAGED_FOOD", "offer_item": "rice", "request_item": "basmati rice"},
                              {"pair_key": "p1", "category": "PACKAGED_FOOD", "offer_item": "rice", "request_item": "milk"}]}
    assert messages.calls[0]["output_config"]["format"]["schema"]["additionalProperties"] is False


def test_br_aidm_30_a_missing_or_malformed_pair_answer_is_invalid_not_down():
    ai, _ = provider(reply({"answers": [{"pair_key": "p0", "same_type": "yes", "reason": ""}, {"pair_key": "zz", "same_type": True, "reason": ""}]}))
    out = ai.same_type(PAIRS)
    assert out["p0"].same_type is None and out["p1"].same_type is None and set(out) == {"p0", "p1"}


@pytest.mark.parametrize("error", [
    anthropic.APIConnectionError(request=httpx2.Request("POST", "https://x")),
    anthropic.APITimeoutError(request=httpx2.Request("POST", "https://x")),
])
def test_br_aidm_30_a_failed_call_raises_ai_down(error):
    ai, _ = provider(error)
    with pytest.raises(AiError):
        ai.same_type(PAIRS)


def test_fr_aidm_03_explain_sends_components_weights_flags_only_and_falls_back_on_failure():
    ai, messages = provider(reply({"text_en": "Same item and close by.", "text_ar": "نفس الصنف وقريب."}))
    e = ai.explain(ExplainRequest({"S": Decimal(1)}, {"S": 30}, ("PARTIAL", "AI")))
    assert (e.source, e.text_en) == ("AI", "Same item and close by.")
    assert json.loads(messages.calls[0]["messages"][0]["content"]) == {"components": {"S": 1.0}, "weights": {"S": 30}, "flags": ["PARTIAL", "AI"]}
    bad, _ = provider(reply("not json"))
    assert bad.explain(ExplainRequest({}, {}, ())).source == "TEMPLATE"
    down, _ = provider(anthropic.APIConnectionError(request=httpx2.Request("POST", "https://x")))
    assert down.explain(ExplainRequest({}, {}, ())).source == "TEMPLATE"
