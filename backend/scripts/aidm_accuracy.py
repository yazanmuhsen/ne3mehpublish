"""NFR-AIQ-03 starter check: runs the configured AI provider's same_type over the labelled pair sample
and reports agreement per language, invalid answers, and latency of the batched call.

It goes through the same path as a matching run: masking (BR-AIDIE-04) → one batched same_type call →
the engine's answer check (an invalid answer counts as wrong). The AI never decides: this measures the
item-type judgement only; the backend computes every score.

    cd backend
    PYTHONPATH=. AI_PROVIDER=anthropic ANTHROPIC_API_KEY=... uv run python scripts/aidm_accuracy.py [--batch 20] [--out report.json]

Each batch is one paid API call (2 calls for the 40-pair starter set at --batch 20).
"""

from __future__ import annotations

import argparse
import json
import time
from pathlib import Path

from app.core.ai import get_ai
from app.core.ai.interface import AiError, SameTypePair
from app.modules.aidie import masking
from app.modules.aidm.engine import valid_answer

SAMPLE = Path(__file__).resolve().parents[1] / "tests" / "aidm" / "data" / "same_type_sample.json"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--batch", type=int, default=20)
    ap.add_argument("--out")
    args = ap.parse_args()
    rows = json.loads(SAMPLE.read_text(encoding="utf-8"))
    ai = get_ai()
    stats: dict[str, dict[str, int]] = {}
    latencies: list[float] = []
    for start in range(0, len(rows), args.batch):
        chunk = rows[start:start + args.batch]
        pairs = [SameTypePair(f"p{i}", r["category"], masking.mask(r["offer_item"]), masking.mask(r["request_item"])) for i, r in enumerate(chunk)]
        t0 = time.perf_counter()
        try:
            answers = ai.same_type(pairs)
        except AiError as e:
            print(f"batch {start // args.batch + 1}: AI down ({e.code})")
            answers = {}
        latencies.append(time.perf_counter() - t0)
        for p, r in zip(pairs, chunk, strict=True):
            s = stats.setdefault(r["lang"], {"pairs": 0, "correct": 0, "invalid": 0})
            s["pairs"] += 1
            a = answers.get(p.pair_key)
            if not valid_answer(a):
                s["invalid"] += 1
            elif a.same_type == r["same_type"]:
                s["correct"] += 1
    report = {"per_language": {k: {**v, "accuracy": round(v["correct"] / v["pairs"], 3)} for k, v in stats.items()},
              "batch_seconds": [round(x, 2) for x in latencies]}
    print(json.dumps(report, indent=2, ensure_ascii=False))
    if args.out:
        Path(args.out).write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
