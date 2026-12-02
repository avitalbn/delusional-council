# Harness Adapter: OpenAI Codex CLI

Optimized for **OpenAI Codex CLI** (`codex`), leveraging its OS-enforced
`read-only` sandbox (`-s read-only`), managed Git worktrees (`--worktree`),
Multi-Agent V2 (`spawn_agent` + `~/.codex/agents/*.toml`), `--output-schema`,
and cross-provider CLI bridging.

---

## Capability Summary

| Capability | Native Codex Mechanism | Notes |
| :--- | :--- | :--- |
| OS-enforced read-only judge | `codex exec -s read-only` or `sandbox_mode = "read-only"` in `~/.codex/agents/*.toml` | Kernel/OS sandbox physically blocks repo writes—strongest read-only guarantee |
| Native multi-agent subagents | `spawn_agent` (`[agents]` / `[features.multi_agent_v2]`) | Spawns parallel fresh child threads with custom `.toml` roles |
| Isolated redesign worker | `codex exec --worktree` (or `codex --worktree`) | Runs Round-`R` optimization inside a dedicated managed Git worktree |
| Clean output capture | `-o <file>` (`--output-last-message`) + `--json` + `--output-schema <file>` | Writes final judge markdown directly to disk for `parse-council-scores.py` |
| Ephemeral / nudgeable runs | `--ephemeral` (no disk state) or capture thread ID → `codex exec resume <id>` once | Never resume a scored thread for Round `R+1` |
| Local / OSS model diversity | `--oss --local-provider ollama\|lmstudio -m <local-model>` | Adds non-OpenAI local judge diversity without extra cloud CLIs |

---

## Important Note on Model-Family Diversity

Native Codex subagents run on OpenAI models (unless using `--oss` with a local
provider).

- **Best practice (Cross-Provider Council):** Run Seat 1 on Codex (`codex exec -s read-only -m <openai-model>`),
  and dispatch Seats 2 & 3 via installed external CLIs (`claude -p`,
  `opencode run -m ...`, `pi -p --model ...`, `hermes chat -m ...`, or
  `codex exec --oss --local-provider ollama -m <model>`) so no single model
  family grades its own work.
- **OpenAI-Only Fallback (when no external CLI/local model is available):**
  Diversify seats across distinct OpenAI models/profiles and **explicitly note
  single-provider judging under "What Was NOT Verified"** in the Honest Final
  Report.

---

## Step-by-Step Execution in Codex CLI

### 1. Recommended Custom Read-Only Judge Profile (`~/.codex/agents/council-judge.toml`)

When using Codex's native Multi-Agent V2 (`spawn_agent`), define a reusable
read-only judge role in `~/.codex/agents/council-judge.toml` (or project
`.codex/agents/council-judge.toml`):

```toml
name = "council-judge"
description = "Independent blind read-only Council judge that reruns production benchmarks and scores out of 10."
model_reasoning_effort = "high"
sandbox_mode = "read-only"
developer_instructions = """
You are a strictly read-only Council Reviewer. Do not attempt to edit tracked
repository files or delegate further. Independently run the production benchmark
and test commands, list every bug, measurement flaw, or remaining headroom, and
end your final response with the exact line: Council score: N/10
"""
```

Note on Codex privilege inheritance: subagents cannot escalate beyond their
parent's sandbox policy, so keep the coordinator in `workspace-write` (for
landing approved edits) while explicitly locking `council-judge` to
`sandbox_mode = "read-only"`.

### 2. Isolated Redesign Worker (`--worktree`)

Run experimental Round-`R` rewrites inside a managed Git worktree so failed
attempts or regressions never touch the main working tree:

```bash
codex exec \
  --worktree \
  -s workspace-write \
  -m "$WORKER_MODEL" \
  -c model_reasoning_effort="high" \
  -o "/tmp/opt-r${ROUND}.md" \
  "$(cat /tmp/opt-r${ROUND}.prompt.md)"
```

Merge the worktree changes only after typecheck, unit, and E2E tests pass (or
match `BASE_COMMIT` with zero new regressions).

### 3. Parallel Read-Only Multi-Model Council Fan-Out (`codex exec`)

Use `-s read-only` and `-o` (`--output-last-message`) so each judge writes its
exact final report cleanly to disk for `parse-council-scores.py`:

```bash
# Seat 1: Codex CLI (OS read-only sandbox, blind)
codex exec \
  -s read-only \
  -m "$CODEX_MODEL" \
  -c model_reasoning_effort="high" \
  --json \
  -o "/tmp/r${ROUND}-perf.md" \
  "$(cat /tmp/r${ROUND}-perf.prompt.md)" > "/tmp/r${ROUND}-perf.events.jsonl" &

# Seat 2 (example cross-provider via Claude Code CLI):
claude -p --model opus --effort high \
  --tools "Read,Bash,Grep,Glob" --disallowedTools "Edit,Write,NotebookEdit" \
  --permission-mode dontAsk --disable-slash-commands --output-format text \
  "$(cat /tmp/r${ROUND}-correctness.prompt.md)" > "/tmp/r${ROUND}-correctness.md" &

# Seat 3 (example cross-provider via OpenCode / Pi / Hermes, or Codex --oss):
codex exec \
  -s read-only \
  --oss --local-provider ollama \
  -m "$LOCAL_MODEL" \
  --ephemeral \
  -o "/tmp/r${ROUND}-arch.md" \
  "$(cat /tmp/r${ROUND}-arch.prompt.md)" &

wait
```

*(If a benchmark must write temporary cache/profile files outside the checkout,
pass `--add-dir /tmp/council-bench` while keeping the repository itself strictly
`read-only`.)*

### 4. Single Nudge (Only If `verdict == "NUDGE_MISSING_SCORE"`)

Extract the thread/session ID from `/tmp/r${ROUND}-<lens>.events.jsonl` and
send **one** targeted nudge (never pass `--ephemeral` if you want resume
support):

```bash
codex exec resume "$THREAD_ID" \
  -s read-only \
  -o "/tmp/r${ROUND}-perf-nudged.md" \
  "Your final report did not end with a score. Repeat your final report in full, ending with the exact line \`Council score: N/10\`, where N is your score for the work you just reviewed."
```

Never resume a scored thread for Round `R+1`—every new round spawns fresh,
blind judges.
