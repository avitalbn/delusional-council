# Harness Adapter: OpenCode

Optimized for **OpenCode** (`opencode`), leveraging both its native `task`
subagent delegation (`opencode.json` / `.opencode/agents/`) and headless
multi-model CLI fan-out (`opencode run --model ... --format json --archived`).

---

## Capability Summary

| Capability | Preferred Mechanism | Notes |
| :--- | :--- | :--- |
| Native read-only subagent | `task` tool targeting configured read-only subagent | Fresh isolated child session; zero parent history |
| True cross-model council | `opencode run -m <provider/model>` in parallel (bash) OR multiple `mode: "subagent"` agents in `opencode.json` | Exact `provider/model#variant` pinning per judge |
| Isolated redesign branch | `opencode run --worktree <name>` | Runs experimental redesign in a dedicated git worktree |
| Clean session hygiene | `--archived` flag on `opencode run` | Keeps ephemeral judge runs out of interactive session lists |

---

## Option A: Native Configured Council Subagents (`opencode.json`)

When the user wants reusable native `@council-*` subagents via OpenCode's
`task` tool, define read-only judge seats in `.opencode/opencode.json` (or
`~/.config/opencode/opencode.json`) with distinct models and disabled edit
tools:

```json
{
  "$schema": "https://opencode.ai/config.json",
  "agent": {
    "council-judge-1": {
      "description": "Blind read-only Council judge (seat 1)",
      "mode": "subagent",
      "model": "<provider-1/model-1>",
      "temperature": 0.1,
      "tools": { "write": false, "edit": false, "bash": true, "read": true }
    },
    "council-judge-2": {
      "description": "Blind read-only Council judge (seat 2)",
      "mode": "subagent",
      "model": "<provider-2/model-2>",
      "temperature": 0.1,
      "tools": { "write": false, "edit": false, "bash": true, "read": true }
    },
    "council-judge-3": {
      "description": "Blind read-only Council judge (seat 3)",
      "mode": "subagent",
      "model": "<provider-3/model-3>",
      "temperature": 0.1,
      "tools": { "write": false, "edit": false, "bash": true, "read": true }
    }
  }
}
```

Dispatch all 3 seats concurrently via parallel `task` tool calls (one fresh
session per round; never resume a scored session for Round `R+1`).

---

## Option B: Zero-Config Headless Fan-Out (`opencode run`)

When council agents are not pre-configured in `opencode.json`, fan out blind
judges directly via `opencode run` with distinct `-m provider/model` flags:

```bash
# Write the blind prompt once per lens (no prior scores, no target score)
# Run all 3 judges in parallel against the landed production build:
opencode run \
  --model "$MODEL_1" \
  --format json \
  --archived \
  --auto \
  --title "council-r${ROUND}-perf" \
  "$(cat /tmp/judge-r${ROUND}-perf.prompt.md)" > /tmp/r${ROUND}-perf.json &

opencode run \
  --model "$MODEL_2" \
  --format json \
  --archived \
  --auto \
  --title "council-r${ROUND}-correctness" \
  "$(cat /tmp/judge-r${ROUND}-correctness.prompt.md)" > /tmp/r${ROUND}-correctness.json &

opencode run \
  --model "$MODEL_3" \
  --format json \
  --archived \
  --auto \
  --title "council-r${ROUND}-arch" \
  "$(cat /tmp/judge-r${ROUND}-arch.prompt.md)" > /tmp/r${ROUND}-arch.json &

wait
```

### Handling a Single Nudge in OpenCode

If `parse-council-scores.py` returns `NUDGE_MISSING_SCORE` for a seat, capture
its `sessionID` from the JSON output and send **one** follow-up:

```bash
opencode run --session "$JUDGE_SESSION_ID" --format json --archived --auto \
  "Your final report did not end with a score. Repeat your final report in full, ending with the exact line \`Council score: N/10\`, where N is your score for the work you just reviewed."
```

Never pass `--session` for a new round—every new round MUST create fresh
sessions.

---

## Guardrails Specific to OpenCode

- After headless `opencode run` judges finish, verify `git status --porcelain`
  did not change (since `--auto` grants bash permissions to run benchmarks).
- Use `opencode run --worktree "delusional-r${ROUND}"` when testing radical
  rewrites so failed experiments can be discarded cleanly with `git worktree remove`.
- Beware `OPENCODE_SUBAGENT_MODEL`: unset or override it when convening the
  council so all subagents do not collapse onto the same model.
