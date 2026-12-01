# Benchmark & Verification Discipline

Lessons distilled from real delusional-prompting runs (dev-server traps,
`/tmp` benchmarks, cross-session drift, sub-metric illusions, and pre-existing
test noise).

---

## 1. Benchmark Must Live in the Repo

- Commit the benchmark harness under a versioned directory (e.g.,
  `benchmarks/<topic>/`) **before** making optimization edits.
- Include a single reproducible entry command (e.g., `npm run bench:diff`,
  `cargo bench`, `pytest --benchmark-only`, or `benchmarks/run.sh`).
- Never leave benchmark scripts in `/tmp` or untracked scratch folders—fine
  print never replaces a reproducible method.

---

## 2. Production Build Only (Never Dev Server)

- Build the actual production bundle/binary (`NODE_ENV=production`, `--release`,
  minified/bundled assets, production React/framework build).
- Dev servers add HMR, strict-mode double renders, unminified bundles, and
  source-map overhead that completely distort cold-open and main-thread numbers.
- If a packaged desktop/mobile binary exists and you only benchmarked headless
  browser or CLI mode, explicitly record that under **What Was NOT Verified**.

---

## 3. Cold + Warm + Same-Session Interleaved Runs

Machine load, CPU thermals, and OS caches shift 20–30%+ between sessions.

- Measure **both cold** (fresh process / cleared cache) and **warm** (cached /
  steady-state) runs.
- Run **N >= 5** (ideally 9) iterations per condition and report **median**,
  **p95**, and **spread/variance**—never a single best run.
- For final before/after (or A/B) comparisons, **interleave** baseline and
  candidate runs in the **same session** (`A, B, A, B, ...`) rather than
  comparing numbers recorded hours apart.

---

## 4. Measure Total End-to-End Cost (Avoid Proxy Illusions)

- Always measure the **top-level user-facing metric** alongside micro-metrics.
- Example trap: reducing JS scripting/DOM work by 32–68% can yield only a 2.5%
  total main-thread speedup if painting and garbage collection dominate.
- Report the **total** improvement prominently; never headline a flattering
  sub-component while burying the true total.

---

## 5. Clean-Commit Failure Diffing

Before declaring a round ready for the council (or ready to ship):

1. Run the full verification stack: typecheck, unit tests, integration/E2E/browser
   tests.
2. If any test fails, check whether it **also** fails on `BASE_COMMIT` (using a
   clean git worktree at `BASE_COMMIT`, or your recorded Step-1 baseline log).
3. Classify every failure explicitly:
   - **Pre-existing on `BASE_COMMIT`**: Documented; does not falsely blame the
     optimization, though still noted in the report.
   - **New regression**: Hard blocker. Never ship or ignore—even if the
     performance win looks huge.

---

## 6. Anti-Gaming Checklist (For Judges)

Judges should explicitly verify the worker did NOT:
- Skip required work (e.g., dropping syntax highlighting, truncation, lazy
  no-ops, or returning stale cached values).
- Downgrade visual/data fidelity or break interactive handlers (e.g., shared
  click handlers swallowing clicks, tab-switch refetches).
- Hardcode benchmark fixtures or short-circuit test inputs.
- Delete tests, loosen assertions, or narrow test globs to make the suite pass.
