# Harness Adapter: Hermes Agent

Optimized for **Nous Research Hermes Agent (`hermes`)**, leveraging its native
`delegate_task` isolated subagents, `hermes chat --oneshot` multi-model CLI
fan-out, `moa` (Mixture of Agents) virtual provider, and `--worktree` isolation.

---

## Capability Summary

| Capability | Native Hermes Mechanism | Notes |
| :--- | :--- | :--- |
| Parallel blind subagents | `delegate_task` (batch) | Children start completely blank ("subagents know nothing") with isolated terminal sessions |
| Exact per-judge model pinning | `hermes chat --query-file - --oneshot --quiet -m <provider/model> --reasoning high` | Guaranteed cross-model diversity even when `delegate_task` inherits a single `delegation.model` |
| Read-only judge guardrails | `--toolsets terminal,file` + read-only prompt + `--max-turns` + `--run-budget` | Bounds cost and runtime per judge |
| Isolated redesign worker | `hermes chat --worktree` (or git worktree + `delegate_task`) | Keeps main repo clean during radical rewrites |
| Optional multi-model synthesis | `--provider moa` (`/model <preset> --provider moa`) | Useful for Stage-1 architectural brainstorming (not a substitute for independent benchmark-running judges) |

---

## Important Hermes Nuance: `delegate_task` Model Inheritance

In standard Hermes configurations, `delegate_task` children inherit the parent
model or a single `delegation.model` from `~/.hermes/config.yaml` unless an
advanced delegation routing plugin (`model_map` / `profile_routes`) is active.

- **If `advanced-delegation` with distinct model profiles is configured:** Use
  batched `delegate_task` calls, assigning each Council seat a distinct profile
  route, self-contained `goal` + `context` (zero target score / prior scores!),
  and strict read-only instructions.
- **Otherwise (default Hermes setup):** Use `delegate_task` for parallel
  research/profiling/benchmark building, and use **headless `hermes chat`
  fan-out** below for the Council round so every judge runs on a genuinely
  different model!

---

## Step-by-Step Execution in Hermes Agent

### 1. Parallel Profiling / Research via `delegate_task`

Before optimizing, fan out read-only discovery via `delegate_task` (respecting
`delegation.max_concurrent_children`):
- Child 1: Profile current bottlenecks and build the repo-committed production
  benchmark.
- Child 2: Audit all existing tests, invariants, and `BASE_COMMIT` baseline
  failures.

Remember Hermes' rule: **subagents know nothing**—include exact file paths,
commands, and constraints in `context`.

### 2. Blind Multi-Model Council via `hermes chat --oneshot`

Use `--query-file` (safe for arbitrary markdown/backticks/quotes), `--oneshot`,
`--quiet`, `--model`, `--reasoning high`, `--max-turns`, and `--run-budget`:

```bash
run_hermes_judge() {
  local lens="$1"
  local model="$2"
  local prompt_file="$3"
  local out_file="$4"
  hermes chat \
    --query-file "$prompt_file" \
    --oneshot \
    --quiet \
    --model "$model" \
    --reasoning high \
    --toolsets terminal,file \
    --max-turns 20 \
    --run-budget 300 \
    --yolo \
    --ignore-rules \
    > "$out_file"
}

run_hermes_judge "performance-benchmark" "$MODEL_1" "/tmp/r${ROUND}-perf.prompt.md" "/tmp/r${ROUND}-perf.md" &
run_hermes_judge "correctness-invariants" "$MODEL_2" "/tmp/r${ROUND}-correctness.prompt.md" "/tmp/r${ROUND}-correctness.md" &
run_hermes_judge "architecture-simplicity" "$MODEL_3" "/tmp/r${ROUND}-arch.prompt.md" "/tmp/r${ROUND}-arch.md" &
wait
```

*(Optionally pass `--format stream-json` if you want structured JSONL logs, or
`--pass-session-id` so you can resume a seat once via `--resume <SESSION_ID>`
for a single `Council score: N/10` nudge.)*

### 3. Single Nudge (Only If `verdict == "NUDGE_MISSING_SCORE"`)

```bash
hermes chat \
  --resume "$JUDGE_SESSION_ID" \
  --oneshot \
  --quiet \
  --model "$MODEL" \
  --yolo \
  -q "Your final report did not end with a score. Repeat your final report in full, ending with the exact line \`Council score: N/10\`, where N is your score for the work you just reviewed." \
  > "/tmp/r${ROUND}-${LENS}-nudged.md"
```

Never pass `--resume` when starting Round `R+1`.

### 4. Programmatic Aggregation (`execute_code`)

When Hermes' `execute_code` tool is enabled, collapse benchmark parsing and
`../scripts/parse-council-scores.py` invocation into one code step instead of
multi-turn tool chatter so the main orchestrator context stays lean across up
to 8 rounds.

### 5. Isolated Redesigns & Post-Judge Cleanliness

- Run risky Round-`R` rewrites with `hermes chat --worktree` (or inside a git
  worktree passed via `--in /tmp/delusional-r${ROUND}`).
- After every Council round, run `git status --porcelain` to verify no read-only
  judge modified tracked repository files.
