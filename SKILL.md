---
name: delusional-council
description: >-
  Run an order-of-magnitude ("delusional") engineering optimization or radical
  simplification loop backed by a repo-committed production benchmark, hard
  behavioral invariants, and an independent multi-model referee council
  (lowest-score gating, capped rounds, honest final report). Depends on the
  rolling `be-delusional` skill for Stage-1 target framing and adapts agent
  spawning across Antigravity, Claude Code, Codex, OpenCode, OMP (oh-my-pi),
  Pi, DSH (DeepSeek Harness), and Hermes Agent. USE ONLY WHEN explicitly requested (e.g.,
  "delusional council", "optimize to the performance floor", "100x this with
  council", "delete half the codebase safely"). NOT FOR small bug fixes,
  subjective/unmeasurable UI tweaks, tight token budgets, or repos without
  tests and an objective metric.
license: MIT
metadata:
  version: "1.0.0"
  opt_in_only: true
  inspired_by:
    - "Lauren Tan (@poteto) — delusional prompting"
    - "AICodeKing / PandaCode — Council & performance-floor protocol"
  dependencies:
    - name: be-delusional
      source: https://github.com/DannyMac180/skills
      subpath: be-delusional
      ref: main
      policy: rolling
      role: stage-1-prompt-driver
---

# Delusional Council

Push an engineering goal to its true architectural floor instead of settling for a
10–20% local tweak—while preventing reward hacking, broken releases, and
self-grading through an independent multi-model referee council.

**Core rule:** *The goal can be delusional. The verification gate cannot be.*

---

## Modes

Choose the mode that matches the user's intent (default to **Reframe** if the
user hasn't approved an execution target yet):

1. **Reframe Mode (cheap, safe, default):** Sync and apply the `be-delusional`
   dependency to escalate a tame prompt into an order-of-magnitude target +
   hard invariant + proof bar, then **stop for user approval**.
2. **Execute-to-Floor Mode (heavy, explicit):** Run the full loop:
   Pre-flight gate → `be-delusional` target lock → Repo-committed production
   benchmark → Iterative architectural redesign → Multi-model independent
   council (lowest score gates, max rounds capped) → Clean-commit regression
   diff → Honest final report.

---

## Step 0: Resolve & Sync Rolling Dependency (`be-delusional`)

This skill delegates Stage-1 target framing to the rolling `be-delusional`
skill (`DannyMac180/skills`, branch `main`; manifest in
[dependencies.json](./dependencies.json)).

1. Run the sync helper from this skill's directory (fast 24h TTL check; pulls
   rolling upstream changes only when `main` SHA advances; offline-safe):
   ```bash
   ./scripts/sync-dependencies.sh
   ```
   Pass `--force` when the user asks to refresh dependencies immediately, or
   `--offline` in air-gapped environments.
2. Read the `be-delusional/SKILL.md` path printed on stdout.
3. Follow `be-delusional` strictly to produce:
   - **Tame ceiling** (what local-minimum tweak the original prompt invites)
   - **Order-of-magnitude lever** (10x–100x metric leap, radical 50%+ subtraction,
     total systematization, or exhaustive proof/counterexamples — never scope creep)
   - **Hard invariant** (exact behavior that must remain unchanged)
   - **Objective proof bar & honest floor**

If running in **Reframe Mode**, present the rewritten prompt and stop for
approval. Do **not** edit code until the user approves execution.

---

## Step 1: Pre-Flight Gate (When to Refuse)

Before entering **Execute-to-Floor Mode**, inspect the repo and verify all four
preconditions. If any fails, **stop and tell the user** (or offer to build the
missing guardrail first):

1. **Measurable axis:** There is an objective numeric metric (ms, MB, KB, LOC,
   CI seconds, allocations, throughput, proof obligations). Without one, "the
   floor" is meaningless.
2. **Automated safety net:** Automated tests (typecheck, unit, integration/E2E)
   exist and actually catch breakage. For destructive goals (e.g., deleting half
   the codebase), sanity-check that tests go red when behavior breaks.
3. **Token budget acknowledged:** Confirm parameters with the user (defaults:
   `target_score = 9.5`, `max_rounds = 8`, `judges = 3`, `lenses` locked in
   Round 1).
4. **Clean-commit reference:** Record `BASE_COMMIT=$(git rev-parse HEAD)` and
   run the existing verification suite once on `BASE_COMMIT` (or record known
   pre-existing failures) so later failures can be diffed cleanly against it.

---

## Step 2: Production Benchmark First (Committed in Repo)

Read [references/benchmark-discipline.md](./references/benchmark-discipline.md)
before writing any optimization code.

Non-negotiable rules:
- **Build & commit the benchmark inside the repository** (e.g., `benchmarks/`),
  never in `/tmp` or untracked scratch directories.
- **Measure on a production build** (never a dev server or unoptimized debug
  build), recording both **cold** and **warm** runs across multiple iterations
  with median + p95/variance.
- **Same-session interleaved A/B:** When comparing baseline vs. candidate (or
  competitor), interleave runs in the **same session** to eliminate thermal,
  load, and session drift.

---

## Step 3: Detect Active Agent Harness & Load Adapter

Detect which agent harness is running you and read **only** its corresponding
harness guide before spawning any workers or council judges:

| Harness | Detection Signals (tools / env / files) | Adapter Guide |
| :--- | :--- | :--- |
| **Antigravity** | `swarm`, `invoke_subagent`, `define_subagent`, `~/.gemini/config/` | [references/harness-antigravity.md](./references/harness-antigravity.md) |
| **Claude Code** | `Agent` tool (`isolation: "worktree"`), `.claude/agents/`, `claude` CLI | [references/harness-claude-code.md](./references/harness-claude-code.md) |
| **Codex (OpenAI)** | `spawn_agent` (`multi_agent_v2`), `~/.codex/agents/*.toml`, `codex` CLI | [references/harness-codex.md](./references/harness-codex.md) |
| **OpenCode** | `task` tool + `.opencode/` or `opencode.json`, `opencode` CLI | [references/harness-opencode.md](./references/harness-opencode.md) |
| **OMP (oh-my-pi)** | `task` tool with `tasks[]`/`context`/`outputSchema`/`isolated`, `~/.omp/` | [references/harness-omp.md](./references/harness-omp.md) |
| **Pi (`pi-coding-agent`)** | Minimalist built-in tools (`read`,`bash`,`edit`,`write`), `~/.pi/`, `pi` CLI | [references/harness-pi.md](./references/harness-pi.md) |
| **DSH (DeepSeek Harness)** | `subagent` / `subagent_fork` (`ctx.subagents`), `dsh` CLI / `$DSH_HOME` | [references/harness-dsh.md](./references/harness-dsh.md) |
| **Hermes Agent** | `delegate_task`, `execute_code`, `moa` provider, `~/.hermes/`, `hermes` CLI | [references/harness-hermes.md](./references/harness-hermes.md) |

If running in another harness (e.g., Cursor, Windsurf, Goose, Cline), follow the
generic protocol in [references/council-protocol.md](./references/council-protocol.md)
and shell out to installed CLIs (`claude -p`, `codex exec`, `opencode run`,
`pi -p`, `hermes chat`, `dsh --profile headless`) for cross-model judge diversity.

---

## Step 4: Iterative Redesign + Independent Council Loop

Read [references/council-protocol.md](./references/council-protocol.md) for the
exact judge prompt contract, blind scoring rules, and failure handling.

For `round = 1 .. max_rounds`:

1. **Redesign (Worker):**
   - Profile where time/memory/complexity actually goes; prefer architectural
     wins (algorithmic change, offloading main thread, speculative prefetch,
     deleting layers, swapping bottleneck library) over micro-tweaks.
   - Use isolated workspaces (`share`/git worktree) where the harness supports
     it so failed experiments never pollute the working tree.
2. **Pre-Council Verification Gate:**
   - Run typecheck, unit tests, and E2E/browser tests.
   - Compare any failure against `BASE_COMMIT`. Pre-existing failures must be
     explicitly documented; **any new regression blocks the round** until fixed.
3. **Convene Independent Multi-Model Council:**
   - Spawn `judges` (default 3, minimum 2) **fresh, read-only** reviewers, each
     on a **different model/provider** and assigned a distinct **lens** (1–80
     chars, e.g., `performance-benchmark`, `correctness-invariants`,
     `architecture-simplicity`).
   - **Lens lock:** Round 1 fixes the lenses; every subsequent round MUST reuse
     the exact same lenses.
   - **Blind & fresh:** Never reuse/follow-up a previous round's judge, and
     **never tell judges earlier round scores or the target score**.
   - **Independent measurement:** Every judge MUST rerun the repo-committed
     production benchmark itself (do not let it trust author-reported numbers)
     and end its report with the exact line:
     ```text
     Council score: N/10
     ```
4. **Deterministic Gate Evaluation:**
   - Save judge reports and run:
     ```bash
     python3 ./scripts/parse-council-scores.py \
       --round "$ROUND" \
       --target "$TARGET_SCORE" \
       --max-rounds "$MAX_ROUNDS" \
       --min-judges "$JUDGES" \
       --round-file "$ROUND_JSON" \
       [--lenses-file "$LENSES_JSON"]
     ```
   - **Lowest score counts, never the average.**
   - `NUDGE_MISSING_SCORE`: Nudge that judge **once** to repeat its full report
     ending with `Council score: N/10`. If it misses a second time, cancel and
     replace it with a fresh judge on the same lens.
   - `PASS` (`min_score >= target_score` and all lenses sat): Exit loop → Step 5.
   - `FIX_AND_NEXT_ROUND`: Address every blocker listed by judges, re-verify
     tests, and start `round + 1` with fresh judges (never re-roll a failed
     round without landing changes first).
   - `ROUND_LIMIT_REACHED`: Stop cleanly → Step 5.

---

## Step 5: Honest Final Report (Mandatory)

Never claim victory without proof, and never hide a missed target or unverified
surface. End every run with:

1. **Outcome & Gate Status:** `PASSED` or `STOPPED_AT_CAP` / `BLOCKED_BY_REGRESSION`,
   with `best_lowest_score / target_score` and `rounds_used / max_rounds`.
2. **Measured Results (Production Build, Interleaved):** Table comparing
   `BASE_COMMIT` vs. final candidate (cold & warm median, variance, benchmark
   path, exact command). Report the true total metric—not just a flattering
   sub-component.
3. **Council Trail:** Per-round lenses, distinct judge models, individual scores,
   lowest score, and key bugs/findings caught by the council.
4. **Regression Diff vs. `BASE_COMMIT`:** Typecheck, unit, and E2E status
   (distinguishing pre-existing failures from new regressions). If any new
   regression remains, **do not recommend shipping**.
5. **What Was NOT Verified:** Explicitly list every untested surface (e.g.,
   packaged release binary, native memory, real hardware vs. headless Chrome,
   production traffic skew, hidden edge cases).
