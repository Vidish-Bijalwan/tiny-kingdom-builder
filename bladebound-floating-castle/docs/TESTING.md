# Testing — Bladebound: Floating Castle

CI (issue #8) runs on every pull request and on pushes to `main`/`dev`
once the owner adds `.github/workflows/ci.yml` — the exact file and
one-step instructions are in `docs/CI_WORKFLOW.md` (the contributor
integration token cannot push workflow files). It downloads a pinned Godot **4.3-stable** headless
build (SHA-256 verified) and runs `tools/run_tests.sh` from the repo root.
Run the identical checks locally before opening a PR:

```bash
GODOT=/path/to/Godot_v4.3-stable_linux.x86_64 bash tools/run_tests.sh
# faster reruns once assets are imported:
GODOT=/path/to/godot bash tools/run_tests.sh --skip-import
# parse-check only:
GODOT=/path/to/godot bash tools/run_tests.sh --parse-only
```

Exit code 0 means import + parse + all blocking scenes passed. Knobs:
`JOBS` (parse parallelism), `IMPORT_TIMEOUT`, `TEST_TIMEOUT` (per scene),
`STRICT=1` (known-failing scenes also fail the run).

## What runs

1. **Import** — `godot --headless --import` (600 s cap; ~1 min locally).
2. **Parse check** — `--check-only` on every `.gd` under `scripts/` and
   `tests/`, 4 parallel, fails on `SCRIPT ERROR` / `Parse Error`.
3. **Blocking test scenes** (180 s cap each, must exit 0, no `SCRIPT ERROR`):

   | Scene | Covers |
   |---|---|
   | `tests/palette_test.tscn` | UI text contrast, night readability floors, saturation budget (pure logic) |
   | `tests/hud_layout_test.tscn` | HUD ticker safe-area / hotbar overlap layout math at 720p + 1080p (pure logic) |
   | `tests/light_cap_test.tscn` | Live omni-light cap + synthetic town census (pure logic) |
   | `tests/death_respawn_test.tscn` | Death/respawn: stale screen, dead-state input, state reset, enemy/boss reset scope |

4. **Non-blocking scenes** — run and reported, failures don't fail CI yet:

   | Scene | Known state on main |
   |---|---|
   | `tests/fastfix2_test.tscn` | 33 pass, 2 known fails: `creator gear_h real 112`, `fps widget visible`. Move to blocking once fixed (or enforce now with `STRICT=1`). |

## Excluded from CI (run locally under xvfb for visual/perf work)

| Scene | Why excluded |
|---|---|
| `tests/priority_fix_test.tscn` | Screenshot/perf probe: boots the full world and waits on `frame_post_draw`; times out headless (>240 s) and has 2 failing checks (`fps_visible_default`, `player_height_sane`). |
| `tests/dusk_shots.tscn` | Screenshot scene with a hardcoded output path; needs a real renderer. |
| `tests/umbrella_forest_shots.tscn` | Screenshot scene with a hardcoded output path; needs a real renderer. |

## Adding a test

Write a scene in `tests/` that prints `PASS: <name>` / `FAIL: <name>` lines
and quits with `get_tree().quit(0 if fails.is_empty() else 1)`. Prefer
pure-logic probes (no world boot) so CI stays fast. Once it passes headless
on main, add it to `BLOCKING_TESTS` in `tools/run_tests.sh` and to the
table above in the same PR.

## Note on QA-AUDIT.md

`docs/QA-AUDIT.md` describes ~25 logic suites and a `qa_audit_test` harness
from a local audit lane; those files are **not in this repo**, so that sweep
cannot be reproduced from a fresh clone. Only the scenes listed above exist
in-tree. If the audit suites are committed later, wire them into
`tools/run_tests.sh` in the same PR.
