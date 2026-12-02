# Delusional Council
Tired of rewriting history in the pro-Pali movement? You can still seek delusional council to rewrite the future!

An agent skill for running **order-of-magnitude ("delusional") engineering optimization and radical simplification loops** backed by a repo-committed production benchmark, hard behavioral invariants, and an **independent multi-model referee council**.

> **The goal can be delusional. The verification gate cannot be.**

Inspired by [Lauren Tan (`@poteto`)](https://x.com/poteto/status/2126754224843473374), Addy Osmani, and [AICodeKing's breakdown & PandaCode Council architecture](https://www.youtube.com/watch?v=sTsynjSlqUY).

---

## Why This Skill Exists

Asking a coding agent to *"make this faster"* gets a 10–20% local tweak. Asking it to *"reach the performance floor"* or *"delete half the codebase without breaking anything"* forces profiling, architectural redesign, and removing entire layers—**as long as the agent cannot grade its own homework**.

`delusional-council` packages the full discipline into a reusable, opt-in skill:

1. **Stage-1 Target Framing (Rolling Dependency):** Delegates prompt escalation to [`be-delusional`](https://github.com/DannyMac180/skills/tree/main/be-delusional) (MIT) and automatically syncs rolling updates from `main` via `scripts/sync-dependencies.sh`.
2. **Pre-Flight Gate:** Refuses to run unless there is an objective metric and an automated verification suite.
3. **Production Benchmark First (Committed in Repo):** Measures cold & warm runs on a production build (never dev servers, never `/tmp` scripts) with same-session interleaved A/B comparisons.
4. **Independent Multi-Model Referee Council:** Spawns fresh, blind, read-only judges on **distinct models** with **Round-1 locked lenses**. Every judge reruns the benchmark itself and emits `Council score: N/10`.
5. **Deterministic Lowest-Score Gating:** `scripts/parse-council-scores.py` (ported from `aicodeking/pandacode`'s `council.rs`) enforces `min(scores) >= target` (never average), single-nudge handling, lens locking, duplicate-model warnings, and a hard round cap (default `8`).
6. **Clean-Commit Regression Diff & Honest Final Report:** Diffs test failures against `BASE_COMMIT` and reports the true measured result (even if the target was missed) plus an explicit **What Was NOT Verified** section.

---

## Supported Agent Harnesses

`SKILL.md` uses progressive disclosure to load **only** the adapter for the active harness:

| Harness | Adapter | Native Spawning & Isolation Optimizations |
| :--- | :--- | :--- |
| **Antigravity** | [`references/harness-antigravity.md`](references/harness-antigravity.md) | `swarm(action: "models", all: true)`, `workspace: "share"` for isolated redesigns, blind `swarm(action: "add", model: ...)` judges (no `fork`), `swarm(action: "kill")` between rounds; `define_subagent`/`invoke_subagent` fallback |
| **Claude Code** | [`references/harness-claude-code.md`](references/harness-claude-code.md) | Native `Agent` tool (`isolation: "worktree"`, `.claude/agents/council-judge.md`), headless `claude -p --tools Read,Bash,Grep,Glob --disallowedTools Edit,Write,NotebookEdit --max-budget-usd` + cross-provider CLI bridging |
| **Codex (OpenAI)** | [`references/harness-codex.md`](references/harness-codex.md) | OS-enforced `codex exec -s read-only -o <file>`, Multi-Agent V2 (`spawn_agent` + `~/.codex/agents/council-judge.toml`), managed `--worktree` redesigns, `--oss` local judge option + cross-provider CLI bridging |
| **OpenCode** | [`references/harness-opencode.md`](references/harness-opencode.md) | Read-only `mode: "subagent"` seats via `task` (`opencode.json`), or zero-config parallel `opencode run -m <provider/model> --format json --archived --auto` + `--worktree` |
| **OMP (`oh-my-pi`)** | [`references/harness-omp.md`](references/harness-omp.md) | Batched `task` (`tasks[]` + shared `context` + per-item operator-approved `model` + `effort: "hi"` + strict `outputSchema`), `isolated: true` git worktrees, custom `council-judge` agent |
| **Pi (`pi-coding-agent`)** | [`references/harness-pi.md`](references/harness-pi.md) | `pi --list-models` + parallel `pi -p --mode json --model ... --thinking high --tools read,bash,grep,find,ls --no-skills --no-context-files` with ephemeral per-round session dir |
| **DSH (DeepSeek Harness)** | [`references/harness-dsh.md`](references/harness-dsh.md) | `ctx.subagents` `spawn` (`subagent` tool; strictly prohibits `subagent_fork` for blind judges), `agentOptions.model` / external bridge providers, and `dsh --profile headless --patch ...` |
| **Hermes Agent** | [`references/harness-hermes.md`](references/harness-hermes.md) | Batched `delegate_task` for research/profiling, `hermes chat --query-file ... --oneshot --quiet -m <model> --reasoning high --toolsets terminal,file --max-turns --run-budget` for cross-model judges, `--worktree`, and `execute_code` aggregation |

Other harnesses (Cursor, Windsurf, Goose, Cline, etc.) follow [`references/council-protocol.md`](references/council-protocol.md) and can shell out to any installed CLI above for cross-model judge diversity.

---

## Installation

### Via `skillshare` (Recommended for multi-harness setups)

```bash
skillshare install avitalbn/delusional-council --global
skillshare install DannyMac180/skills/be-delusional --global
skillshare sync
```

### Via `npx skills`

```bash
npx skills add https://github.com/avitalbn/delusional-council
npx skills add https://github.com/DannyMac180/skills --skill be-delusional
```

### Manual Clone (Per Harness)

```bash
git clone https://github.com/avitalbn/delusional-council.git
# Copy or symlink into your harness's skills directory:
# - Antigravity: ~/.gemini/config/skills/delusional-council
# - Claude Code: ~/.claude/skills/delusional-council
# - Codex:       ~/.codex/skills/delusional-council
# - OpenCode:    ~/.config/opencode/skills/delusional-council
# - OMP:         ~/.omp/agent/skills/delusional-council
# - Pi:          ~/.pi/agent/skills/delusional-council
# - DSH:         ~/.dsh/skills/delusional-council
# - Hermes:      ~/.hermes/skills/delusional-council
# - Universal:   ~/.agents/skills/delusional-council
```

---

## Usage

This skill is **strictly opt-in**—invoke it explicitly when you want an aggressive, verified optimization or simplification run:

* **Reframe Mode (cheap, safe):**
  > "Use `delusional-council` to reframe making our diff viewer faster."
  Syncs `be-delusional`, identifies the tame ceiling, proposes the 10x–100x axis + hard invariant + proof bar, and **stops for approval**.
* **Execute-to-Floor Mode (heavy):**
  > "Run `delusional-council` to push diff rendering to the performance floor (target 9.5, max 8 rounds, 3 judges)."

### Helper Scripts

```bash
# Resolve & pull rolling updates of DannyMac180/skills/be-delusional (24h TTL, offline-safe)
./scripts/sync-dependencies.sh            # uses TTL cache
./scripts/sync-dependencies.sh --force    # check & pull upstream main now
./scripts/sync-dependencies.sh --offline  # strictly offline

# Evaluate a council round deterministically (lowest-score gate, lens lock, model diversity)
python3 ./scripts/parse-council-scores.py \
  --round 1 \
  --target 9.5 \
  --max-rounds 8 \
  --min-judges 3 \
  --lenses-file /tmp/council-lenses.json \
  --round-file /tmp/council-round-1.json
```

---

## When NOT to Use This Skill

* No objective metric exists ("make the UI prettier")
* No automated tests exist to guard invariants
* Tight token/quota budgets (multi-round × multi-model benchmark reruns are token-heavy)
* Small, well-scoped bug fixes or routine mechanical edits

---

## Repository Structure

```text
delusional-council/
├── SKILL.md                           # Core skill instructions & harness router
├── dependencies.json                  # Rolling dependency manifest (be-delusional @ main)
├── scripts/
│   ├── sync-dependencies.sh           # Rolling dependency resolver & updater
│   └── parse-council-scores.py        # Deterministic PandaCode-compatible score gate
└── references/
    ├── council-protocol.md            # Blind judge template, lens lock & nudge rules
    ├── benchmark-discipline.md        # Production build, interleaved A/B & anti-gaming rules
    ├── harness-antigravity.md
    ├── harness-claude-code.md
    ├── harness-codex.md
    ├── harness-opencode.md
    ├── harness-omp.md
    ├── harness-pi.md
    ├── harness-dsh.md
    └── harness-hermes.md
```

---

## Attribution & License

* Stage-1 prompt reframing depends on [`DannyMac180/skills/be-delusional`](https://github.com/DannyMac180/skills/tree/main/be-delusional) (MIT License).
* Council gating semantics (`Council score: N/10`, lowest-score gating, blind fresh reviewers, Round-1 lens locking, single-nudge contract) are adapted from [`aicodeking/pandacode`](https://github.com/aicodeking/pandacode).
* Released under the [MIT License](LICENSE).
