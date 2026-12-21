#!/usr/bin/env bash
# Bladebound headless test runner — the exact checks CI runs (.github/workflows/ci.yml).
#
# Usage:
#   bash tools/run_tests.sh [--skip-import] [--parse-only]
#   GODOT=/path/to/godot bash tools/run_tests.sh
#
# Env knobs: GODOT (binary, default: godot on PATH), JOBS (parse parallelism,
# default 4), IMPORT_TIMEOUT (s, default 600), TEST_TIMEOUT (s per scene,
# default 180), STRICT=1 (known-failing scenes also fail the run).
#
# Exit code: 0 = import + parse + all blocking scenes passed.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/bladebound-floating-castle"
GODOT="${GODOT:-godot}"
JOBS="${JOBS:-4}"
IMPORT_TIMEOUT="${IMPORT_TIMEOUT:-600}"
TEST_TIMEOUT="${TEST_TIMEOUT:-180}"
SKIP_IMPORT=0
PARSE_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --skip-import) SKIP_IMPORT=1 ;;
    --parse-only) PARSE_ONLY=1 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
  echo "ERROR: Godot binary not found: '$GODOT' (set GODOT=/path/to/godot)" >&2
  exit 2
fi
echo "Godot: $("$GODOT" --version 2>/dev/null | head -1)"
echo "Project: $PROJECT"

LOGDIR="$(mktemp -d)"
trap 'rm -rf "$LOGDIR"' EXIT
FAILURES=()
WARNINGS=()

# --- 1. Import -------------------------------------------------------------
if [ "$SKIP_IMPORT" -eq 0 ]; then
  echo "== Import (timeout ${IMPORT_TIMEOUT}s)"
  if timeout "$IMPORT_TIMEOUT" "$GODOT" --headless --path "$PROJECT" --import \
       >"$LOGDIR/import.log" 2>&1; then
    echo "PASS import"
  else
    echo "FAIL import (exit $?)"; tail -20 "$LOGDIR/import.log"
    FAILURES+=("import")
  fi
else
  echo "== Import skipped (--skip-import)"
fi

# --- 2. Parse-check every script -------------------------------------------
echo "== Parse check (scripts/ + tests/, $JOBS parallel)"
export GODOT PROJECT LOGDIR
parse_one() {
  local rel="$1"
  local log="$LOGDIR/parse_$(echo "$rel" | tr '/.' '__').log"
  timeout 60 "$GODOT" --headless --path "$PROJECT" --check-only \
    --script "res://$rel" >"$log" 2>&1
  local rc=$?
  if [ "$rc" -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error' "$log"; then
    echo "FAIL parse $rel (exit $rc)"
    grep -E 'SCRIPT ERROR|Parse Error' "$log" | head -5
    echo "$rel" >>"$LOGDIR/parse_failures.txt"
  fi
}
export -f parse_one
: >"$LOGDIR/parse_failures.txt"
(cd "$PROJECT" && find scripts tests -name '*.gd' | sort) \
  | xargs -P "$JOBS" -I{} bash -c 'parse_one "$@"' _ {}
SCRIPT_COUNT="$(cd "$PROJECT" && find scripts tests -name '*.gd' | wc -l)"
PARSE_FAIL_COUNT="$(grep -c . "$LOGDIR/parse_failures.txt" || true)"
if [ "$PARSE_FAIL_COUNT" -eq 0 ]; then
  echo "PASS parse ($SCRIPT_COUNT scripts)"
else
  echo "FAIL parse ($PARSE_FAIL_COUNT of $SCRIPT_COUNT scripts)"
  FAILURES+=("parse")
fi

# --- 3. Headless test scenes -----------------------------------------------
# Blocking: fast logic/regression scenes, green on main. Add new scenes here
# once they pass headless (see bladebound-floating-castle/docs/TESTING.md).
BLOCKING_TESTS=(
  palette_test        # UI contrast / night floors (pure logic)
  hud_layout_test     # ticker safe-area layout math (pure logic)
  light_cap_test      # omni light cap (pure logic + synthetic census)
  death_respawn_test  # death/respawn state reset regression
)
# Non-blocking: run and reported, but known failures on main (issue #8).
# fastfix2_test: 33 pass, 2 known fails ("creator gear_h real 112",
# "fps widget visible"). Flip to blocking once those are fixed, or run
# with STRICT=1 to enforce today.
NON_BLOCKING_TESTS=(
  fastfix2_test
)
# Excluded from CI entirely (documented in docs/TESTING.md):
#   priority_fix_test   screenshot/perf probe; boots full world, waits on
#                       frame_post_draw, times out headless (>240s), 2 fails
#   dusk_shots          screenshot scene, hardcoded output path
#   umbrella_forest_shots  screenshot scene, hardcoded output path
# Run those locally under xvfb when doing visual/perf work.

run_scene() {
  local name="$1" blocking="$2"
  local log="$LOGDIR/$name.log"
  local start=$SECONDS
  timeout "$TEST_TIMEOUT" "$GODOT" --headless --path "$PROJECT" \
    "res://tests/$name.tscn" >"$log" 2>&1
  local rc=$?
  local elapsed=$((SECONDS - start))
  local passes fails
  passes="$(grep -c '^PASS' "$log" || true)"
  fails="$(grep -c '^FAIL' "$log" || true)"
  if [ "$rc" -eq 0 ] && ! grep -q 'SCRIPT ERROR' "$log"; then
    echo "PASS $name (${passes} checks, ${elapsed}s)"
  else
    local label="FAIL"
    [ "$blocking" -eq 0 ] && [ "${STRICT:-0}" != "1" ] && label="WARN (non-blocking)"
    echo "$label $name (exit $rc, ${passes} pass / ${fails} fail, ${elapsed}s)"
    grep -E '^FAIL|SCRIPT ERROR' "$log" | head -10
    if [ "$blocking" -eq 1 ] || [ "${STRICT:-0}" = "1" ]; then
      FAILURES+=("$name")
    else
      WARNINGS+=("$name")
    fi
  fi
}

if [ "$PARSE_ONLY" -eq 0 ]; then
  echo "== Blocking test scenes (timeout ${TEST_TIMEOUT}s each)"
  for t in "${BLOCKING_TESTS[@]}"; do run_scene "$t" 1; done
  echo "== Non-blocking test scenes (known failures, see docs/TESTING.md)"
  for t in "${NON_BLOCKING_TESTS[@]}"; do run_scene "$t" 0; done
fi

# --- Summary ----------------------------------------------------------------
echo "== Summary"
if [ "${#WARNINGS[@]}" -gt 0 ]; then
  echo "Warnings (non-blocking): ${WARNINGS[*]}"
fi
if [ "${#FAILURES[@]}" -gt 0 ]; then
  echo "FAILED: ${FAILURES[*]}"
  exit 1
fi
echo "ALL CHECKS PASSED"
exit 0
