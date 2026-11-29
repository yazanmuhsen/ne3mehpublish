"""NFR-AIQ-01 starter check: runs the configured AI provider over the labelled sample and reports
how often item names and quantities are right, per language, plus latency (NFR-PERF-03).

It goes through the same path as the worker: masking (BR-AIDIE-04) → provider → validation
(BR-AIDIE-06). An item counts as correct when its name matches one of the listed forms
(case-insensitive, either contains the other) and its quantity equals the labelled one.

    cd backend
    AI_PROVIDER=anthropic ANTHROPIC_API_KEY=... uv run python scripts/aidie_accuracy.py [--out report.json]

Each description is one paid API call (40 in the starter set).
"""

from __future__ import annotations

import argparse
import json
import statistics
import time
from decimal import Decimal
from pathlib import Path

from app.core.ai import get_ai
from app.core.ai.interface import AiError
from app.modules.aidie import validation
from app.modules.aidie.jobs import build_request

SAMPLE = Path(__file__).resolve().parents[1] / "tests" / "aidie" / "data" / "extraction_sample.json"
_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")


def name_ok(got: str | None, names: list[str]) -> bool:
    g = (got or "").strip().lower()
    return bool(g) and any(n.lower() in g or g in n.lower() for n in names)


def qty_ok(got: Decimal | None, expected: str) -> bool:
    return got is not None and got == Decimal(expected.translate(_DIGITS))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path)
    args = parser.parse_args()
    samples = json.loads(SAMPLE.read_text(encoding="utf-8"))["samples"]
    ai = get_ai()
    rows, latencies = [], []
    for s in samples:
        start = time.perf_counter()
        try:
            items = validation.validate_items(ai.extract(build_request(s["text"]))).items
            error = None
        except AiError as err:
            items, error = (), err.code.value
        latencies.append(time.perf_counter() - start)
        for i, exp in enumerate(s["items"]):
            got = items[i] if i < len(items) else None
            rows.append({
                "id": s["id"], "lang": s["lang"], "position": i + 1, "error": error,
                "name_ok": got is not None and name_ok(got.item_name, exp["names"]),
                "qty_ok": got is not None and qty_ok(got.quantity, exp["quantity"]),
                "got": None if got is None else {"name": got.item_name, "quantity": str(got.quantity) if got.quantity is not None else None,
                                                 "unit": got.unit},
            })

    def pct(xs: list[bool]) -> float:
        return round(100 * sum(xs) / len(xs), 1) if xs else 0.0

    report = {"items": len(rows)}
    for lang in ("en", "ar"):
        r = [x for x in rows if x["lang"] == lang]
        report[lang] = {"items": len(r), "name_and_quantity_correct_pct": pct([x["name_ok"] and x["qty_ok"] for x in r]),
                        "name_correct_pct": pct([x["name_ok"] for x in r]), "quantity_correct_pct": pct([x["qty_ok"] for x in r])}
    report["overall_correct_pct"] = pct([x["name_ok"] and x["qty_ok"] for x in rows])
    report["latency_seconds"] = {"median": round(statistics.median(latencies), 2),
                                 "p95": round(sorted(latencies)[max(0, int(0.95 * len(latencies)) - 1)], 2)}
    report["misses"] = [x for x in rows if not (x["name_ok"] and x["qty_ok"])]
    text = json.dumps(report, ensure_ascii=False, indent=2)
    print(text)
    if args.out:
        args.out.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
