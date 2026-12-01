# Harness Adapter: Antigravity

Optimized for **Google Antigravity**'s native `swarm` (multi-model shared board
with isolated `share` workspaces) and `define_subagent` / `invoke_subagent`
capabilities.

---

## Capability Summary

| Capability | Preferred Tool | Notes |
| :--- | :--- | :--- |
| Model catalog discovery | `swarm(action: "models", all: true)` | Lists every exact model name/display name available for pinning |
| Multi-model blind judges | `swarm(action: "add", model: "<distinct>", workspace: "inherit")` | Starts fresh with zero coordinator history (blind by default!) |
| Isolated redesign worker | `swarm(action: "add", workspace: "share")` | Gives worker its own repo working copy (like a git worktree) |
| Retiring Round-N judges | `swarm(action: "kill", name: "...")` | Permanently removes old judges before convening Round N+1 |
| Fallback (no swarm) | `define_subagent(EnableWriteTools: false)` + `invoke_subagent` | Supports `Model: "pro" \| "flash" \| "inherit"` |

---

## Step-by-Step Execution in Antigravity

### 1. Discover Distinct Judge Models

Call `swarm` first to see every distinct model available to pin:

```json
{ "action": "models", "all": true }
```

Select `N` (default 3) **distinct models** (prefer different model families/tiers
when available). Set a clear swarm title:

```json
{ "action": "title", "title": "delusional-council-<topic>" }
```

### 2. Optional: Spawn Worker in Isolated `share` Workspace

For risky architectural redesigns or radical deletion, spawn the optimization
worker with `workspace: "share"` so the coordinator's working copy stays clean
until tests pass:

```json
{
  "action": "add",
  "name": "opt-r1",
  "workspace": "share",
  "brief": "Own Round 1 architectural optimization for <GOAL>. Commit benchmark in repo first if absent, verify production build cold/warm, keep invariant <INVARIANT>. Report branch/commit and measured numbers when done."
}
```

Once the worker finishes and tests pass, land/merge its branch into the main
workspace before calling `swarm(action: "kill", name: "opt-r1")` (killing
deletes the `share` workspace!).

### 3. Convene Fresh Blind Council (Round `R`)

Spawn all judges in parallel in a single turn using `workspace: "inherit"`
(read-only reviewers share the landed repo view; **do NOT pass `fork`** so
judges start completely blind to coordinator history, target score, and earlier
rounds):

```json
{
  "action": "add",
  "name": "r1-judge-perf",
  "model": "<distinct-model-1>",
  "workspace": "inherit",
  "brief": "<STANDARD_JUDGE_PROMPT for lens: performance-benchmark>"
}
```

Repeat for `r1-judge-correctness` (`<distinct-model-2>`) and `r1-judge-arch`
(`<distinct-model-3>`).

**Important reactive-wait rule:** After spawning workers/judges, stop calling
tools and wait for board messages—never poll in a loop.

### 4. Score, Nudge, and Retire Judges

1. Save each judge's report to `/tmp/r<R>-<lens>.md` and run
   `python3 ./scripts/parse-council-scores.py`.
2. If `verdict == "NUDGE_MISSING_SCORE"`, reply once on the board `@mention`ing
   that judge with the exact PandaCode nudge sentence.
3. Once Round `R` settles, **kill all Round-`R` judges** via `swarm(action: "kill")`
   before starting Round `R+1`. Never reuse a scored judge in the next round.

### 5. Fallback When `swarm` Is Unavailable or Single-Model

1. Define a read-only judge type once:
   ```json
   define_subagent({
     "Name": "council-judge",
     "Description": "Read-only independent benchmark reviewer",
     "EnableWriteTools": false,
     "SystemPrompt": "You are a strictly read-only Council judge. Never edit files; verify benchmarks and end with `Council score: N/10`."
   })
   ```
   *(Note: if judges need to execute the benchmark command via shell, use
   `EnableWriteTools: true` with explicit read-only repo instructions and verify
   `git status --porcelain` is unchanged after each judge completes.)*
2. Invoke judges across available `Model` tiers (`"pro"`, `"flash"`, `"inherit"`),
   or shell out to installed external CLIs (`opencode run`, `pi -p`,
   `hermes chat`) via `run_command` to guarantee true cross-model diversity.
