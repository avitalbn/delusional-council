# Harness Adapter: OMP (`oh-my-pi`)

Optimized for **Oh My Pi (`omp`)** (`can1357/oh-my-pi`), taking full advantage
of its native `task` tool: batch spawning (`tasks[]`), shared `context`,
per-call `model` overrides, `isolated` git worktrees, `outputSchema` structured
verdicts, and custom read-only agent definitions.

---

## Capability Summary

| Capability | Native OMP Mechanism | Notes |
| :--- | :--- | :--- |
| Parallel multi-model judges | `task` with `tasks[]` + shared `context` + per-item `model` | Single tool call fans out all judges concurrently with blank context |
| Structured judge output | `outputSchema` + `schemaMode: "strict"` | Guarantees typed `score`, `measurements`, `blockers`, `unverified` |
| Isolated redesign worker | `task` with `isolated: true` | Runs worker in an isolated git worktree; only verified changes apply |
| Custom read-only judge agent | `~/.omp/agent/agents/council-judge.md` or `.omp/agents/council-judge.md` | Restricts tools to read + bash (no edit/write) |
| Effort tuning | `effort: "hi"` | Maximizes architectural reasoning for judges and redesign workers |

---

## Step-by-Step Execution in OMP

### 1. Check Operator-Approved Models

Inspect the `Approved:` model list advertised in OMP's `task` tool prompt.
- Write **exact** `provider/model-id[@upstream][:level]` strings (never globs,
  roles, or partial IDs).
- Pick 3 **distinct** approved models across different families/providers.
- If a requested model is unavailable, stop and report—never silently collapse
  all seats onto the same model.

### 2. Isolated Redesign Worker (`isolated: true`)

Spawn the Round-`R` optimization worker in an isolated worktree so failed
experiments never corrupt the parent tree:

```json
{
  "agent": "task",
  "name": "OptRound1",
  "isolated": true,
  "effort": "hi",
  "solutionSpace": "open architectural redesign to reach performance floor without breaking invariants",
  "task": "# Target\n<files and benchmark path>\n# Change\nBuild/commit production benchmark if absent, profile, and redesign toward <GOAL> keeping <INVARIANT>.\n# Acceptance\nProduction cold/warm benchmark results + typecheck/unit/E2E clean vs BASE_COMMIT."
}
```

*(Note: Omit `agent` to use OMP's default coding agent; never name the default
agent explicitly.)*

### 3. Batch-Spawn Blind Multi-Model Council (`tasks[]` + `context`)

Put the shared repo/benchmark/invariant context **once** in `context` (never
repeat it per task, and **never include prior round scores or target score**).
Assign `agent`, distinct `model`, and distinct lens inside each `tasks[]` item:

```json
{
  "context": "# Goal\n<ORDER_OF_MAGNITUDE_GOAL>\n# Hard Invariant\n<HARD_INVARIANT>\n# Repo & Baseline\nBASE_COMMIT=<BASE_COMMIT>, benchmark=`<BENCHMARK_CMD>`, tests=`<TEST_CMD>`.\n# Rules\nStrictly read-only. Re-run the production benchmark yourself. End your report with `Council score: N/10`.",
  "outputSchema": {
    "type": "object",
    "required": ["lens", "measurements", "blockers", "unverified", "score", "report"],
    "properties": {
      "lens": { "type": "string" },
      "measurements": { "type": "string" },
      "blockers": { "type": "array", "items": { "type": "string" } },
      "unverified": { "type": "array", "items": { "type": "string" } },
      "score": { "type": "number", "minimum": 0, "maximum": 10 },
      "report": { "type": "string" }
    }
  },
  "tasks": [
    {
      "name": "JudgeR1Perf",
      "agent": "council-judge",
      "model": "<approved-provider-1/model-1>",
      "effort": "hi",
      "task": "Review strictly through lens `performance-benchmark`. Re-run `<BENCHMARK_CMD>` cold & warm on production build; check for dev-build illusions, session drift, and remaining headroom. End report with `Council score: N/10`."
    },
    {
      "name": "JudgeR1Correctness",
      "agent": "council-judge",
      "model": "<approved-provider-2/model-2>",
      "effort": "hi",
      "task": "Review strictly through lens `correctness-invariants`. Audit `git diff <BASE_COMMIT>...HEAD` and run `<TEST_CMD>` for regressions, leaks, race conditions, and invariant breaks. End report with `Council score: N/10`."
    },
    {
      "name": "JudgeR1Arch",
      "agent": "council-judge",
      "model": "<approved-provider-3/model-3>",
      "effort": "hi",
      "task": "Review strictly through lens `architecture-simplicity`. Verify the win comes from real design simplification/redesign, not brittle hacks or benchmark gaming. End report with `Council score: N/10`."
    }
  ]
}
```

### 4. Recommended Custom Read-Only Judge Agent (`~/.omp/agent/agents/council-judge.md`)

If `council-judge` is not yet defined, omit `agent` (or use `scout` for pure
read-only code inspection without shell execution), or create this reusable
agent definition in `~/.omp/agent/agents/council-judge.md`:

```markdown
---
name: council-judge
description: Independent blind read-only Council judge that runs benchmarks and scores out of 10.
tools: [read, bash, grep, find, ls]
---
You are a strictly read-only Council reviewer. Never edit tracked files.
Always execute the production benchmark yourself and end with `Council score: N/10`.
```

### 5. Async & Large-Payload Hygiene

- When `async.enabled = true`, let all batch tasks run in parallel and await
  completion notifications—do not busy-poll.
- Pass large diffs or benchmark logs via `local://<path>` references instead of
  inlining huge blobs in `task`.
- Never reuse an OMP agent session across rounds; always spawn fresh `JudgeR<N>*`
  tasks for Round `N`.
