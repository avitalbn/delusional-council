# Harness Adapter: Claude Code

Optimized for **Anthropic Claude Code** (`claude`), combining its native
`Agent` tool (`isolation: "worktree"`, `.claude/agents/*.md`, `--agents`) with
headless `claude -p` budget/tool-restricted execution and cross-provider CLI
bridging for true multi-family Council diversity.

---

## Capability Summary

| Capability | Native Claude Code Mechanism | Notes |
| :--- | :--- | :--- |
| Blind fresh subagent | `Agent` tool (or custom `.claude/agents/*.md`) | Starts in an isolated context window with zero parent history |
| Isolated redesign worker | `Agent` with `isolation: "worktree"` or `claude --worktree <name>` | Blocks `Edit`/`Write`/`NotebookEdit` on main checkout; isolates changes under `.claude/worktrees/<name>/` |
| Read-only judge guardrails | `--tools "Read,Bash,Grep,Glob"` + `--disallowedTools "Edit,Write,NotebookEdit"` | Prevents file mutations while still allowing benchmark execution |
| Cost & effort controls | `--effort high`, `--max-budget-usd <amt>`, `--disable-slash-commands` | Bounds per-judge API spend and prevents recursive skill triggers |
| Single nudge (if score missing) | `--session-id <uuid>` on initial run → `claude -p --resume <uuid>` once | Never pass `--resume` for Round `R+1` |
| True cross-provider diversity | Seat 1 on Claude Code + Seats 2 & 3 via installed CLIs (`codex exec`, `opencode run`, `pi -p`, `hermes chat`) | Prevents single-family (Anthropic-only) blind spots |

---

## Important Note on Model-Family Diversity

Native Claude Code subagents run on Claude models (`opus`, `fable`, `sonnet`,
`haiku`). Even across different tiers, all seats share one provider family.

- **Best practice (Cross-Provider Council):** Run Seat 1 on Claude Code (native
  `Agent` or `claude -p --model opus --effort high`), and dispatch Seats 2 & 3
  via installed external CLIs (`codex exec -s read-only`, `opencode run -m ...`,
  `pi -p --model ...`, or `hermes chat -m ...`) using the exact same blind
  judge prompt template.
- **Claude-Only Fallback (when no external CLI is available):** Diversify seats
  across distinct Claude models (e.g., `opus`, `fable`, `sonnet`) and
  **explicitly note single-provider judging under "What Was NOT Verified"** in
  the Honest Final Report.

---

## Step-by-Step Execution in Claude Code

### 1. Isolated Redesign Worker (`isolation: "worktree"`)

Spawn the Round-`R` optimization worker using the `Agent` tool with
`isolation: "worktree"` so experimental rewrites happen on a separate branch
under `.claude/worktrees/` without risking the main checkout:

- Instruct the worker to commit the production benchmark in the repo first (if
  absent), profile, redesign toward `<GOAL>`, keep `<HARD_INVARIANT>`, and
  verify tests against `BASE_COMMIT`.
- Inspect and merge its worktree branch back into the main checkout **only**
  after all regression checks pass.

### 2. Optional Custom Read-Only Judge Agent (`.claude/agents/council-judge.md`)

For native `Agent` tool dispatches, define a reusable read-only judge profile
in `~/.claude/agents/council-judge.md` (or project `.claude/agents/council-judge.md`):

```markdown
---
name: council-judge
description: Blind read-only Council reviewer that independently reruns production benchmarks and scores out of 10.
tools: Read, Bash, Grep, Glob
disallowedTools: Edit, Write, NotebookEdit
---
You are a strictly read-only Council Reviewer. Never modify tracked repository
files. Independently run the production benchmark and verification commands,
list every bug or remaining headroom, and end with `Council score: N/10`.
```

Dispatch fresh `Agent` calls in parallel per round (never resume a scored
subagent in Round `R+1`, and never pass target scores or prior round scores).

### 3. Headless Multi-Model / Cross-Provider Council Fan-Out (`claude -p`)

When orchestrating from Bash (combining Claude Code with external CLIs or
explicit per-judge budgets):

```bash
UUID_1="$(uuidgen | tr '[:upper:]' '[:lower:]')"

# Seat 1: Claude Code (read-only tools, capped budget, blind)
claude -p \
  --model "opus" \
  --effort high \
  --session-id "$UUID_1" \
  --tools "Read,Bash,Grep,Glob" \
  --disallowedTools "Edit,Write,NotebookEdit" \
  --permission-mode dontAsk \
  --disable-slash-commands \
  --max-budget-usd 3.00 \
  --output-format json \
  --system-prompt "You are an independent, strictly read-only Council Reviewer. Never modify tracked repo files. Re-run the production benchmark yourself and end with: Council score: N/10" \
  "$(cat /tmp/r${ROUND}-perf.prompt.md)" > /tmp/r${ROUND}-perf.json &

# Seat 2 (example cross-provider via Codex CLI, OS read-only sandbox):
codex exec -s read-only -m "$CODEX_MODEL" -c model_reasoning_effort="high" \
  -o /tmp/r${ROUND}-correctness.md \
  "$(cat /tmp/r${ROUND}-correctness.prompt.md)" &

# Seat 3 (example cross-provider via Pi or OpenCode CLI):
pi -p --no-session --mode json --model "$PI_MODEL" --thinking high \
  --tools read,bash,grep,find,ls --no-skills --no-context-files \
  "$(cat /tmp/r${ROUND}-arch.prompt.md)" > /tmp/r${ROUND}-arch.json &

wait
```

Extract the assistant text into `/tmp/r${ROUND}-<lens>.md` and evaluate with
`python3 ./scripts/parse-council-scores.py`.

### 4. Single Nudge (Only If `verdict == "NUDGE_MISSING_SCORE"`)

```bash
claude -p \
  --resume "$UUID_1" \
  --tools "Read,Bash,Grep,Glob" \
  --disallowedTools "Edit,Write,NotebookEdit" \
  --permission-mode dontAsk \
  --output-format json \
  "Your final report did not end with a score. Repeat your final report in full, ending with the exact line \`Council score: N/10\`, where N is your score for the work you just reviewed." \
  > "/tmp/r${ROUND}-perf-nudged.json"
```

### 5. Post-Round Hygiene

- Verify `git status --porcelain` is unchanged after every judge round (since
  `Bash` is enabled to execute benchmarks).
- Never pass `--resume` or `--continue` across rounds; every round gets brand-new
  UUIDs/subagents.
