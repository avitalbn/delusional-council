#!/usr/bin/env python3
"""
Deterministic Council score parser and round gate evaluator.

Faithfully implements the PandaCode Council rules (aicodeking/pandacode):
  - Tail-parse the last line starting with `Council score` (ignoring leading
    markdown decoration like `*#_>-`~`), accepting 0.0..=10.0.
  - Gate on the LOWEST score (never average): pass iff min(scores) >= target.
  - Enforce Round-1 lens locking (case-insensitive, trimmed).
  - Warn/flag when judges share the same model (diversity check).
  - Emit structured verdict: PASS | FIX_AND_NEXT_ROUND | NUDGE_MISSING_SCORE
    | REPLACE_FAILED_JUDGE | INCOMPLETE_ROUND | ROUND_LIMIT_REACHED.

Input JSON schema (--round-file):
{
  "round": 1,
  "seats": [
    {
      "id": "judge-perf",
      "lens": "performance-benchmark",
      "model": "anthropic/claude-opus",
      "nudged": false,
      "report": "...\nCouncil score: 8.5/10"
    }
  ]
}
(Each seat may specify `"report_file"` instead of inline `"report"`.)
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import sys
from pathlib import Path
from typing import Any

SCORE_TAIL_CHARS = 8192
LABEL = "council score"
PREFIX_STRIP = " \t*#_>-`~"
SEP_STRIP = " \t:*_`="


def parse_council_score(report: str) -> float | None:
    """Parse the last `Council score: N/10` line from the tail of a report."""
    if not report:
        return None
    tail = report[-SCORE_TAIL_CHARS:]
    for raw_line in reversed(tail.splitlines()):
        line = raw_line.lstrip(PREFIX_STRIP)
        if not line.lower().startswith(LABEL):
            continue
        rest = line[len(LABEL):].lstrip(SEP_STRIP)
        m = re.match(r"^(\d+(?:\.\d+)?)(?:\s*/\s*10(?:\.0+)?)?", rest)
        if not m:
            continue
        val = float(m.group(1))
        if math.isfinite(val) and 0.0 <= val <= 10.0:
            return val
    return None


def norm_lens(lens: str) -> str:
    return re.sub(r"\s+", " ", lens.strip()).lower()


def load_seat_report(seat: dict[str, Any], base_dir: Path) -> str:
    if "report" in seat and seat["report"] is not None:
        return str(seat["report"])
    if "report_file" in seat and seat["report_file"]:
        p = Path(seat["report_file"])
        if not p.is_absolute():
            p = base_dir / p
        return p.read_text(encoding="utf-8")
    return ""


def evaluate_round(
    round_data: dict[str, Any],
    base_dir: Path,
    round_num: int,
    target: float,
    max_rounds: int,
    min_judges: int,
    locked_lenses: list[str] | None,
) -> dict[str, Any]:
    seats = round_data.get("seats", [])
    if not isinstance(seats, list):
        raise ValueError("`seats` must be a JSON array")

    parsed_seats: list[dict[str, Any]] = []
    nudge_needed: list[str] = []
    replace_needed: list[str] = []
    scores: list[float] = []
    models_seen: dict[str, list[str]] = {}
    round_lenses_norm: list[str] = []

    for idx, seat in enumerate(seats):
        seat_id = str(seat.get("id") or f"seat-{idx + 1}")
        lens = str(seat.get("lens") or "").strip()
        model = str(seat.get("model") or "unknown").strip()
        nudged = bool(seat.get("nudged", False))
        report = load_seat_report(seat, base_dir)
        score = parse_council_score(report)

        if lens:
            round_lenses_norm.append(norm_lens(lens))
        if model and model.lower() != "unknown":
            models_seen.setdefault(model.lower(), []).append(seat_id)

        status = "scored"
        if score is None:
            if nudged:
                status = "failed_no_score_after_nudge"
                replace_needed.append(seat_id)
            else:
                status = "missing_score_nudge_once"
                nudge_needed.append(seat_id)
        else:
            scores.append(score)

        parsed_seats.append({
            "id": seat_id,
            "lens": lens,
            "model": model,
            "score": score,
            "nudged": nudged,
            "status": status,
        })

    duplicate_models = {m: ids for m, ids in models_seen.items() if len(ids) > 1}
    warnings: list[str] = []
    if duplicate_models:
        warnings.append(
            f"Duplicate judge models detected (violates model diversity): {duplicate_models}"
        )

    missing_lenses: list[str] = []
    extra_lenses: list[str] = []
    if locked_lenses is not None:
        locked_set = {norm_lens(l) for l in locked_lenses if l.strip()}
        current_set = set(round_lenses_norm)
        missing_lenses = sorted(locked_set - current_set)
        extra_lenses = sorted(current_set - locked_set)
        if missing_lenses:
            warnings.append(f"Missing Round-1 locked lenses: {missing_lenses}")
        if extra_lenses:
            warnings.append(f"Unexpected lenses added after Round 1: {extra_lenses}")

    lowest = min(scores) if scores else None
    average = round(sum(scores) / len(scores), 3) if scores else None

    if replace_needed:
        verdict = "REPLACE_FAILED_JUDGE"
        action = (
            "Cancel failed reviewer(s) that missed `Council score: N/10` twice "
            f"({replace_needed}) and dispatch fresh replacement(s) with the same lens."
        )
    elif nudge_needed:
        verdict = "NUDGE_MISSING_SCORE"
        action = (
            f"Send one nudge to {nudge_needed}: "
            "\"Your final report did not end with a score. Repeat your final report "
            "in full, ending with the exact line `Council score: N/10`, where N is "
            "your score for the work you just reviewed.\""
        )
    elif len(scores) < max(2, min_judges) or missing_lenses:
        verdict = "INCOMPLETE_ROUND"
        action = (
            f"Round incomplete: {len(scores)}/{max(2, min_judges)} scored seats"
            + (f"; missing lenses: {missing_lenses}" if missing_lenses else "")
            + ". Dispatch remaining judge seat(s) before gating."
        )
    elif lowest is not None and lowest >= target:
        verdict = "PASS"
        action = (
            f"All {len(scores)} judges met or exceeded target {target}/10 "
            f"(lowest: {lowest}/10). Proceed to Step 5: Honest Final Report."
        )
    elif round_num >= max_rounds:
        verdict = "ROUND_LIMIT_REACHED"
        action = (
            f"Reached max_rounds ({max_rounds}) without passing "
            f"(lowest: {lowest}/10 vs target {target}/10). Stop and deliver "
            "the Honest Final Report with best measured results."
        )
    else:
        verdict = "FIX_AND_NEXT_ROUND"
        action = (
            f"Lowest score {lowest}/10 is below target {target}/10. "
            "Land code fixes for judge blockers, re-run verification tests, "
            f"and convene Round {round_num + 1} with FRESH blind judges."
        )

    return {
        "round": round_num,
        "maxRounds": max_rounds,
        "targetScore": target,
        "minJudges": max(2, min_judges),
        "verdict": verdict,
        "lowestScore": lowest,
        "averageScore": average,
        "passed": verdict == "PASS",
        "seats": parsed_seats,
        "nudgeSeats": nudge_needed,
        "replaceSeats": replace_needed,
        "missingLenses": missing_lenses,
        "extraLenses": extra_lenses,
        "duplicateModels": duplicate_models,
        "warnings": warnings,
        "nextAction": action,
    }


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Parse Council judge reports and compute lowest-score gate verdict."
    )
    parser.add_argument("--round-file", required=True, help="Path to round JSON file")
    parser.add_argument("--round", type=int, default=None, help="Round number (1-based)")
    parser.add_argument("--target", type=float, default=9.5, help="Target score (1..10, default 9.5)")
    parser.add_argument("--max-rounds", type=int, default=8, help="Max rounds cap (default 8)")
    parser.add_argument("--min-judges", type=int, default=3, help="Minimum judges per round (default 3)")
    parser.add_argument(
        "--lenses-file",
        default=None,
        help="Optional JSON file storing Round-1 locked lenses (created on Round 1 if absent)",
    )
    args = parser.parse_args()

    if not (1.0 <= args.target <= 10.0):
        print("Error: --target must be between 1.0 and 10.0", file=sys.stderr)
        return 2
    if args.max_rounds < 1:
        print("Error: --max-rounds must be >= 1", file=sys.stderr)
        return 2

    round_path = Path(args.round_file).resolve()
    round_data = json.loads(round_path.read_text(encoding="utf-8"))
    round_num = args.round if args.round is not None else int(round_data.get("round", 1))

    locked_lenses: list[str] | None = None
    if args.lenses_file:
        lf = Path(args.lenses_file)
        if lf.exists():
            locked_lenses = json.loads(lf.read_text(encoding="utf-8"))
        elif round_num == 1:
            lenses = [str(s.get("lens", "")).strip() for s in round_data.get("seats", []) if str(s.get("lens", "")).strip()]
            lf.parent.mkdir(parents=True, exist_ok=True)
            lf.write_text(json.dumps(lenses, indent=2) + "\n", encoding="utf-8")
            locked_lenses = lenses

    result = evaluate_round(
        round_data=round_data,
        base_dir=round_path.parent,
        round_num=round_num,
        target=args.target,
        max_rounds=args.max_rounds,
        min_judges=args.min_judges,
        locked_lenses=locked_lenses,
    )
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
