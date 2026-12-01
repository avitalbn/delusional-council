# Harness Adapter: Pi (`pi-coding-agent`)

Optimized for Mario Zechner's minimalist **Pi** (`pi`) harness. Because
upstream Pi intentionally omits built-in subagent orchestration in favor of
composability, this adapter uses **Pi's native headless CLI flags** for
read-only, zero-contamination, multi-model judge fan-out (and integrates with
`pi-subagent` MCP / extensions when installed).

---

## Capability Summary

| Capability | Native Pi Mechanism | Notes |
| :--- | :--- | :--- |
| Model catalog discovery | `pi --list-models` | Lists configured `provider/id` models across all active API keys |
| Read-only blind judge | `pi -p --no-session --mode json --tools read,bash,grep,find,ls` | Explicitly strips `edit` and `write` tools! |
| Clean blind context | `--no-skills --no-context-files --system-prompt "..."` | Prevents parent session leakage or accidental skill recursion |
| Distinct model + thinking | `--model "<provider/id>" --thinking high` | Per-judge model and reasoning effort |
| Single nudge (if score missing) | `--session <path>` (ephemeral `/tmp` session file) + `-p` | Lets you send one exact nudge on the same judge session, then delete |

---

## Step-by-Step Execution in Pi

### 1. Discover Distinct Configured Models

```bash
pi --list-models
```

Select `N` (default 3) distinct `provider/id` models from different model
families (e.g., an Anthropic model, an OpenAI/GPT model, and a Google/Kimi/DeepSeek
model).

### 2. Parallel Read-Only Multi-Model Judge Fan-Out

Use an ephemeral per-round session directory under `/tmp/pi-council-r${ROUND}`
so each judge starts 100% blank, cannot edit files (`--tools read,bash,grep,find,ls`),
and can still receive **one** targeted nudge if it forgets `Council score: N/10`:

```bash
SESSION_DIR="/tmp/pi-council-r${ROUND}"
mkdir -p "$SESSION_DIR"

JUDGE_SYS="You are an independent, strictly read-only Council Reviewer. Never modify repository files. Re-run the production benchmark yourself and end your report with the exact line: Council score: N/10"

run_judge() {
  local lens="$1"
  local model="$2"
  local prompt_file="$3"
  local out_file="$4"
  pi -p \
    --mode json \
    --session-dir "$SESSION_DIR" \
    --session "$SESSION_DIR/${lens}.jsonl" \
    --model "$model" \
    --thinking high \
    --tools read,bash,grep,find,ls \
    --no-skills \
    --no-context-files \
    --system-prompt "$JUDGE_SYS" \
    "$(cat "$prompt_file")" > "$out_file"
}

run_judge "performance-benchmark" "$MODEL_1" "/tmp/r${ROUND}-perf.prompt.md" "/tmp/r${ROUND}-perf.json" &
run_judge "correctness-invariants" "$MODEL_2" "/tmp/r${ROUND}-correctness.prompt.md" "/tmp/r${ROUND}-correctness.json" &
run_judge "architecture-simplicity" "$MODEL_3" "/tmp/r${ROUND}-arch.prompt.md" "/tmp/r${ROUND}-arch.json" &
wait
```

Extract each judge's final assistant text from the `--mode json` output into
`/tmp/r${ROUND}-<lens>.md`, then run `python3 ./scripts/parse-council-scores.py`.

### 3. Single Nudge (Only If `verdict == "NUDGE_MISSING_SCORE"`)

Resume that specific ephemeral session **once**:

```bash
pi -p \
  --mode json \
  --session "$SESSION_DIR/${LENS}.jsonl" \
  --model "$MODEL" \
  --tools read,bash,grep,find,ls \
  --no-skills \
  --no-context-files \
  "Your final report did not end with a score. Repeat your final report in full, ending with the exact line \`Council score: N/10\`, where N is your score for the work you just reviewed." \
  > "/tmp/r${ROUND}-${LENS}-nudged.json"
```

When Round `R` ends, delete `$SESSION_DIR` (`rm -rf "$SESSION_DIR"`) so Round
`R+1` is guaranteed to start with fresh, blind judges.

### 4. Isolated Experiments in Pi

Since Pi operates directly on the current working directory, isolate risky
redesigns with standard git worktrees:

```bash
git worktree add "/tmp/delusional-r${ROUND}" -b "delusional/r${ROUND}"
# Run redesign worker inside /tmp/delusional-r${ROUND}
# Merge back only if verification passes; otherwise:
git worktree remove --force "/tmp/delusional-r${ROUND}"
```

### 5. Optional Extension Support

If the user has `pi-subagent` MCP or a Pi subagent extension loaded (`pi list`),
you may use its spawn tool instead of raw bash fan-out **only if** it supports:
1. Per-call model override (distinct models per judge),
2. Fresh non-forked context (blind scoring), and
3. Read-only tool allowlist (`read,bash,grep,find,ls`).

Otherwise, prefer the headless `pi -p` fan-out above—it guarantees all three.
