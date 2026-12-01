# Council Protocol (Independent Multi-Model Referee)

Adapted from the Council specification in `aicodeking/pandacode`
(`src-tauri/src/architect/council.rs` and `docs/architect-workers.md`) and
generalized for multi-harness execution.

---

## Non-Negotiable Council Invariants

1. **Fresh Reviewers Every Round:** Never follow up on a scored judge from an
   earlier round to ask "is it better now?" Once a seat has a score, that score
   stands. Fix the code, then convene **brand-new** judge sessions.
2. **Blind Scoring:** Never reveal earlier round scores, the target score (e.g.,
   `9.5`), or the author's self-reported benchmark claims to a judge. Knowing
   the target causes score anchoring and rubber-stamping.
3. **Strictly Read-Only:** Judges MUST NOT edit repository files. Any temporary
   build artifacts, screenshots, or profiles go outside the repo (or in a
   disposable temp directory).
4. **Model & Provider Diversity:** Every seat in a round MUST use a different
   model (and preferably different provider/family). One model tends to like its
   own code style and blind spots.
5. **Round-1 Lens Locking:** Choose 2–4 concrete review lenses (1–80 chars each)
   before Round 1. Once Round 1 starts, those lenses are locked for every
   subsequent round—no lens can be quietly dropped later.
   - Default 3-judge lenses for performance/optimization:
     - `performance-benchmark`: Reruns production benchmark cold/warm, checks
       methodology, variance, and whether real floor was reached.
     - `correctness-invariants`: Audits behavioral invariance, edge cases,
       race conditions, leaks, and test/regression coverage.
     - `architecture-simplicity`: Checks whether the solution is a genuine
       architectural improvement rather than brittle hacks or benchmark gaming.
   - Default 3-judge lenses for radical subtraction / codebase deletion:
     - `deletion-completeness`
     - `behavior-invariants`
     - `maintainability-risk`
6. **Lowest Score Gates (Never Average):** A round passes **only** when
   `min(scores) >= target_score`. A 9.8 + 9.7 + 7.2 is a **7.2 (FAIL)**.
7. **No Re-Rolling Without Changes:** Never re-convene a round after a failing
   score until actual code/benchmark changes have landed.
8. **Score Format & Single Nudge:**
   - Every judge report MUST end with:
     ```text
     Council score: N/10
     ```
     (`N` is a float/int in `0..=10`, e.g., `8.5/10`.)
   - If a judge omits the line, send **one** exact nudge to that session:
     > Your final report did not end with a score. Repeat your final report in
     > full, ending with the exact line `Council score: N/10`, where N is your
     > score for the work you just reviewed.
   - If it misses a second time (or hangs/crashes), cancel it and dispatch a
     **fresh replacement** on the same lens.

---

## Standard Judge Prompt Template (Blind & Self-Contained)

Pass this template verbatim (substituting `<...>` placeholders) to every judge
seat. Notice what is **deliberately omitted**: no target score, no prior round
scores, and no author claims.

```markdown
You are an independent, read-only Council Reviewer.

## Your Assigned Lens
`<LENS_NAME>`: <1-sentence focus for this lens>

## Scope Under Review
- Repository / working directory: `<REPO_PATH>`
- Baseline commit: `<BASE_COMMIT>`
- Current diff: inspect `git diff <BASE_COMMIT>...HEAD` (and unstaged changes if any)
- Goal statement: <ORDER_OF_MAGNITUDE_GOAL>
- Hard invariant: <HARD_INVARIANT>
- Benchmark command (production build): `<BENCHMARK_CMD>`
- Verification suite command: `<TEST_CMD>`

## Strict Rules
1. **Read-only.** Do NOT modify, format, or commit any tracked repository files.
   Put any scratch files in `/tmp`.
2. **Verify independently.** Run `<BENCHMARK_CMD>` yourself on the production
   build. Do not trust any claimed numbers you haven't measured directly.
3. **Check for benchmark gaming or dev-build illusions.** Verify the benchmark
   tests realistic production behavior (cold & warm, real workload, no mocked
   hot paths, no skipped rendering/work).
4. **Check regressions & bugs.** Inspect the diff for subtle bugs (blocked
   events, re-fetched data, leaked listeners/processes, broken edge cases) and
   verify `<TEST_CMD>` results against `<BASE_COMMIT>`.
5. **Score honestly out of 10** where `10/10` means the true physical or
   architectural floor has been reached cleanly with zero invariant violations,
   and `<= 7/10` means major headroom, flawed measurement, or real bugs remain.

## Required Output Format
1. **Independent Measurements** (exact commands run and numbers observed)
2. **Findings & Blockers** (ordered by severity: bugs, invariant risks,
   measurement flaws, remaining architectural headroom)
3. **What Could Not Be Verified** (explicit gaps)
4. Final line (exact format, nothing after it):
Council score: N/10
```

---

## Deterministic Gate Check

Write each round's results to a scratch JSON file (outside tracked repo files,
e.g., `/tmp/council-round-<R>.json`):

```json
{
  "round": 1,
  "seats": [
    {
      "id": "r1-perf",
      "lens": "performance-benchmark",
      "model": "<exact-model-1>",
      "nudged": false,
      "report_file": "/tmp/r1-perf.md"
    },
    {
      "id": "r1-correctness",
      "lens": "correctness-invariants",
      "model": "<exact-model-2>",
      "nudged": false,
      "report_file": "/tmp/r1-correctness.md"
    },
    {
      "id": "r1-arch",
      "lens": "architecture-simplicity",
      "model": "<exact-model-3>",
      "nudged": false,
      "report_file": "/tmp/r1-arch.md"
    }
  ]
}
```

Then run:

```bash
python3 ./scripts/parse-council-scores.py \
  --round 1 \
  --target 9.5 \
  --max-rounds 8 \
  --min-judges 3 \
  --lenses-file /tmp/council-lenses.json \
  --round-file /tmp/council-round-1.json
```

Follow the returned `verdict` strictly (`PASS`, `NUDGE_MISSING_SCORE`,
`REPLACE_FAILED_JUDGE`, `INCOMPLETE_ROUND`, `FIX_AND_NEXT_ROUND`, or
`ROUND_LIMIT_REACHED`).
