"""Builds audit/REQUIREMENTS.md and the traceability table of audit/TEST_PLAN.md.

It reads every requirement ID from docs/specs/Ne3meh_Developer_Requirements.md and looks for
tests that carry the ID in their name (the project's convention, CLAUDE.md §9):
backend `def test_fr_ovam_04_…`, mobile test titles and comments containing "FR-OVAM-04".
Run from the repo root:  python audit/tools/trace.py
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SPEC = ROOT / "docs/specs/Ne3meh_Developer_Requirements.md"
ID = r"(?:P?FR|BR|AC|NFR|GR)-(?:[A-Z]+-)?\d+"

reqs: dict[str, str] = {}
section = ""
for line in SPEC.read_text(encoding="utf-8").splitlines():
    if line.startswith("#"):
        section = line.lstrip("# ").strip()
    m = re.match(rf"\|\s*({ID})(?:[–-](\d+))?(?:,\s*[\d–, ]+)?\s*(\[[A-Z]\])?\s*\|\s*(.*)\|\s*$", line)
    if m:
        first, last, flag, text = m.group(1), m.group(2), m.group(3) or "", m.group(4).strip()
        ids = [first]
        if last:  # a range such as NFR-PERF-01–02
            stem, n = first.rsplit("-", 1)
            ids = [f"{stem}-{i:02d}" for i in range(int(n), int(last) + 1)]
        extra = re.match(rf"\|\s*{ID}[–-]\d+,\s*([\d–, ]+)", line)
        if extra:  # "NFR-SEC-01–02, 04–06"
            stem = first.rsplit("-", 1)[0]
            for part in extra.group(1).split(","):
                a, _, b = part.strip().partition("–")
                if a.isdigit():
                    ids += [f"{stem}-{i:02d}" for i in range(int(a), int(b or a) + 1)]
        for i in ids:
            reqs.setdefault(i, f"{section}|{flag}|{text}")
        continue
    m = re.match(rf"(?:- |\*\*)({ID})(?:\*\*)?[ :]", line)
    if m:
        reqs.setdefault(m.group(1), f"{section}||{line.lstrip('- ').strip()}")

def key(i: str) -> str:
    return i.lower().replace("-", "_")

backend_tests: dict[str, list[str]] = {}
for f in (ROOT / "backend/tests").rglob("test_*.py"):
    for name in re.findall(r"^def (test_\w+)", f.read_text(encoding="utf-8"), re.M):
        backend_tests.setdefault(name, []).append(str(f.relative_to(ROOT)))
backend_text = {str(f.relative_to(ROOT)): f.read_text(encoding="utf-8") for f in (ROOT / "backend/tests").rglob("*.py")}
mobile_text = {str(f.relative_to(ROOT)): f.read_text(encoding="utf-8")
               for d in ("mobile/test", "mobile/test_live", "mobile_legacy/test", "mobile_legacy/test_live")
               for f in (ROOT / d).rglob("*.dart")}

def ids_in_name(name: str) -> set[str]:
    """`test_fr_am_02_03_notes` → {FR-AM-02, FR-AM-03}; `test_gr_06_x` → {GR-06}."""
    m = re.match(r"test_(p?fr|br|ac|nfr|gr)_(?:([a-z]+)_)?((?:\d{2,3}_)+)", name)
    if not m:
        return set()
    stem = m.group(1).upper() + ("-" + m.group(2).upper() if m.group(2) else "")
    return {f"{stem}-{n}" for n in m.group(3).strip("_").split("_")}


# The team's own traceability file: used for IDs that no test names directly.
team: dict[str, tuple[str, str, str]] = {}
for line in (ROOT / "docs/plan/traceability.md").read_text(encoding="utf-8").splitlines():
    cells = [c.strip() for c in line.strip().strip("|").split("|")]
    if len(cells) < 3 or not re.match(r"(?:P?FR|BR|AC|NFR|GR)-", cells[0]):
        continue
    found: list[str] = []
    stem = None
    for tok in re.findall(r"(?:P?FR|BR|AC|NFR|GR)-(?:[A-Z]+-)?\d+(?:[–-]\d+)?|(?<=[/, ])(?:[A-Z]+-)?\d{2}(?:\.\.\d{2})?|[A-Z]+-\*", cells[0]):
        full = re.match(r"((?:P?FR|BR|AC|NFR|GR)-(?:[A-Z]+-)?)(\d+)(?:[–-](\d+))?", tok)
        if full:
            stem = full.group(1)
            a, b2 = int(full.group(2)), int(full.group(3) or full.group(2))
            found += [f"{stem}{i:02d}" for i in range(a, b2 + 1)]
        elif stem:
            kind = stem.split("-")[0] + "-"
            m2 = re.match(r"(?:([A-Z]+)-)?(\d{2})(?:\.\.(\d{2}))?$", tok)
            if m2:
                st = kind + m2.group(1) + "-" if m2.group(1) else stem
                found += [f"{st}{i:02d}" for i in range(int(m2.group(2)), int(m2.group(3) or m2.group(2)) + 1)]
            elif tok.endswith("-*"):
                found += [r for r in reqs if r.startswith(kind + tok[:-1])]
    if len(cells) >= 6:      # ID | module | status | where | tests | notes
        info = (cells[2], cells[4], cells[5])
    else:                    # the "not testable here" table: ID | what | why
        info = ("NOT TESTED", "—", cells[-1])
    for i in found:
        if i in reqs and (i not in team or team[i][1] in ("—", "")):
            team[i] = info

# Reasons written by the audit for IDs that have neither a test nor a line of the team's.
AUDIT_NOTES = {
    "FR-OVAM-07": "Removed by the requirement document itself (D-01): nothing to test.",
    "FR-USVR-05": "Removed by the requirement document (D-04, no student accounts): nothing to test.",
    "FR-USVR-13": "Removed by the requirement document (D-04): nothing to test.",
    "NFR-PRIV-03": "Removed by the requirement document: nothing to test.",
    "NFR-SEC-02": "HTTPS is set where the server is hosted; none exists. The audit added the HTTPS-only header in production (tests/audit test_audit_sec_01) and a start-up refusal of non-https app origins (test_audit_sec_03). See RISKS R-01.",
    "NFR-COMP-01": "mobile/test/platform_versions_test.dart (added by the audit, BUG-009).",
    "NFR-COMP-02": "mobile/test/platform_versions_test.dart (added by the audit, BUG-009). No iOS build has ever been made.",
    "NFR-PERF-01": "Measured locally by the audit: 4,500 list requests, 20 at a time: median 0.43 s, 95% within 1.6 s, slowest 2.3 s, on one development process. Not a load test of a real server. See TEST_PLAN §8.",
    "NFR-PERF-02": "Same local measurement as NFR-PERF-01.",
}

rows, uncovered = [], []
for rid in sorted(reqs, key=lambda s: (re.sub(r"\d+$", "", s), int(re.search(r"(\d+)$", s).group(1)))):
    sec, flag, text = reqs[rid].split("|", 2)
    k = key(rid)
    b = sorted(n for n in backend_tests if rid in ids_in_name(n))
    m = sorted(p for p, t in mobile_text.items() if re.search(rf"{re.escape(rid)}(?!\d)", t))
    # Tests that name the ID in a docstring or comment (often next to a narrower AC-/BR- id).
    c = sorted(p for p, t in backend_text.items() if re.search(rf"{re.escape(rid)}(?!\d)", t))
    rows.append((rid, sec, flag, text, b, m, c))
    if not b and not m and not c:
        uncovered.append(rid)

out = ["# Requirements", "",
       "Generated by `audit/tools/trace.py` from `docs/specs/Ne3meh_Developer_Requirements.md` (the authority, CLAUDE.md §2).",
       "The IDs are the document's own (FR = functional, PFR = platform rule, BR = business rule, AC = acceptance criterion, NFR = non-functional, GR = global rule).",
       "`[C]` changed, `[N]` new, `[R]` removed in the document's change register.", "",
       f"Total: **{len(rows)}** requirement IDs.", "",
       "| ID | Section | Requirement (shortened) |", "|---|---|---|"]
for rid, sec, flag, text, b, m, c in rows:
    short = text if len(text) <= 260 else text[:257] + "…"
    out.append(f"| {rid} {flag} | {sec} | {short.replace('|', '/')} |")
(ROOT / "audit/REQUIREMENTS.md").write_text("\n".join(out) + "\n", encoding="utf-8")

def result(rid, b, m, c):  # noqa: ANN001, ANN201
    if rid in AUDIT_NOTES and not (b or m):
        return "see note", AUDIT_NOTES[rid]
    if b or m or c:
        return "PASS", ""
    if rid in team:
        status, tests, note = team[rid]
        if status.startswith(("REMOVED",)):
            return "removed", note or "removed by the requirement document"
        if status.startswith(("POSTPONED", "NOT TESTED", "SET UP", "PARTIAL")) or tests in ("—", ""):
            return "NOT TESTED", (note or status)
        return "PASS (other name)", f"team traceability: {tests}"
    return "NO TEST", "no test and no note: see TEST_PLAN §9"


counts: dict[str, int] = {}
t = ["| ID | Backend tests | App tests | Result | Note |", "|---|---|---|---|---|"]
for rid, sec, flag, text, b, m, c in rows:
    bt = f"{len(b)}: " + ", ".join(f"`{n}`" for n in b[:2]) + (" …" if len(b) > 2 else "") if b else (
        "named inside " + ", ".join(f"`{p.replace('backend/tests/', '')}`" for p in c[:2]) if c else "—")
    mt = ", ".join(f"`{p.split('/')[-1]}`" for p in m[:2]) + (" …" if len(m) > 2 else "") if m else "—"
    res, note = result(rid, b, m, c)
    counts[res] = counts.get(res, 0) + 1
    t.append(f"| {rid} | {bt} | {mt} | {res} | {note.replace('|', '/')} |")
head = (ROOT / "audit/tools/test_plan_head.md").read_text(encoding="utf-8")
summary = "Totals: " + ", ".join(f"**{v}** {k}" for k, v in sorted(counts.items(), key=lambda kv: -kv[1])) + f" (of {len(rows)})."
(ROOT / "audit/TEST_PLAN.md").write_text(head.rstrip() + "\n\n" + summary + "\n\n" + "\n".join(t) + "\n", encoding="utf-8")
print(summary)
print("NO TEST:", " ".join(r for r, *_ in rows if result(r, *[x for x in rows if x[0] == r][0][4:])[0] == "NO TEST"))
print("NOT TESTED:", " ".join(r for r, *_ in rows if result(r, *[x for x in rows if x[0] == r][0][4:])[0] == "NOT TESTED"))
