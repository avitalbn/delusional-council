# Harness Adapter: DSH (DeepSeek Harness)

Optimized for **DeepSeek Harness (`dsh` / `@deepseek-ai/dsh`)** and its Cordis
plugin architecture (`ctx.subagents`, `dsh-subagent`, `dsh-tool-subagent`, and
profile-based headless execution).

---

## Capability Summary

| Capability | Native DSH Mechanism | Notes |
| :--- | :--- | :--- |
| Blind fresh judge | `subagent` tool (`provider: "spawn"`) | Clean-slate child session; zero parent history |
| **DO NOT USE for judges** | `subagent_fork` (`provider: "fork"`) | Inherits parent conversation (`seedLength > 0`) — **breaks blind scoring!** |
| Per-judge model routing | `agentOptions.model` + `agentOptions.reasoningEffort` (or named provider bridges: ACP / Codex / Claude Code / DSH SDK) | Distinct model/backend per Council seat |
| Isolated worktree `cwd` | `cwd` argument on `subagent` | Points worker at a clean git worktree |
| Headless CLI fan-out | `dsh --profile headless "$PROMPT"` *(note: legacy `dsh run` was removed)* | Overlay per-judge model via `--patch judge-patch.yml` |

---

## Step-by-Step Execution in DSH

### 1. Strict `spawn` vs. `fork` Rule

In DSH:
- **Always use `spawn` (`subagent` tool)** for Council judges so each judge
  starts with a blank history and cannot see target scores, prior rounds, or
  author claims.
- **Never use `fork` (`subagent_fork`)** for Council judges—forking seeds the
  parent transcript, contaminating blind evaluation.
- You *may* use `fork` only for a redesign helper that needs prior profiling
  context.

### 2. Multi-Model Council via `ctx.subagents` Providers

DSH shines when multiple subagent provider backends are registered in the
Cordis manifest (e.g., `@deepseek-ai/dsh-subagent-spawn-in-process` with
different `model` tiers, plus external CLI/ACP bridges like Codex, Claude Code,
or OpenCode):

- Dispatch all `N` (default 3) judges asynchronously in parallel via `subagent`
  calls—DSH returns child identifiers immediately and wakes the parent turn as
  each judge completes (do not busy-poll).
- Pass distinct `model` / `provider` routes per seat:
  - Seat 1 (`performance-benchmark`): e.g., `provider: "spawn"`, `model: "<model-1>"`, `reasoningEffort: "high"`
  - Seat 2 (`correctness-invariants`): e.g., external bridge provider (e.g., `claude-code` / `codex` / `acp`) or `model: "<model-2>"`
  - Seat 3 (`architecture-simplicity`): e.g., third distinct model/provider (`<model-3>`)
- Explicitly instruct every judge to remain strictly read-only and verify
  `git status --porcelain` is untouched after the round settles.

### 3. Headless Profile + Overlay Patch Fan-Out (CLI Mode)

When running from shell or orchestrating across models without pre-wired
Cordis subagent tools, remember that **`dsh run` has been removed**—always use
`dsh --profile headless` with launcher flags **before** the prompt, plus
`--patch` overlays to pin distinct models:

```bash
# Example minimal overlay patch (/tmp/judge-model-1.patch.yml) overriding model config
dsh --profile headless --patch /tmp/judge-model-1.patch.yml \
  "$(cat /tmp/r${ROUND}-perf.prompt.md)" > /tmp/r${ROUND}-perf.md &

dsh --profile headless --patch /tmp/judge-model-2.patch.yml \
  "$(cat /tmp/r${ROUND}-correctness.prompt.md)" > /tmp/r${ROUND}-correctness.md &

dsh --profile headless --patch /tmp/judge-model-3.patch.yml \
  "$(cat /tmp/r${ROUND}-arch.prompt.md)" > /tmp/r${ROUND}-arch.md &

wait
```

*(Inspect your active profile schema with `dsh --profile headless --dump-config`
before generating `--patch` overlays so model keys match your installed DSH
version.)*

### 4. Single Nudge & Round Hygiene

- If a `spawn` judge supports continuable follow-up (`startContinuable` /
  session ID) and omits `Council score: N/10`, send **one** nudge to that
  child ID.
- If it fails twice, release/cancel it and `spawn` a brand-new judge on the
  same lens.
- Release all Round-`R` subagents before starting Round `R+1`; never reuse a
  scored subagent across rounds.
- Note DSH's 30-minute turn background cap: keep each judge's benchmark run well
  under 5–10 minutes so the council completes cleanly within a single slot.
