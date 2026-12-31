#!/usr/bin/env bash
# Runs the headless tests and says, test by test, whether each one passed.
# Usage: scripts/test.sh                  every tests/*_test.gd, then every kept replay
#                                         (tests/replays/*.json)
#        scripts/test.sh mana way_out     only those tests (mana_test and tests/mana_test.gd
#                                         work too), and no replay
# Exits 1 if a test or a replay failed, if the import failed, or if no test ran. The pull
# request check (.github/workflows/tests.yml) runs this same script.
#
# Godot exits with code 0 even when a script fails to parse or a scene fails to load, so
# the exit code alone proves nothing: each test's output is read. A test passes only if
#   - it printed the line "all passed",
#   - none of its lines matches $bad_lines below, apart from the ones in $ignored,
#   - Godot exited with code 0, by itself, before the time limit.
#
# A kept replay is a play session saved from the game (tests/replays/README.md). Each one
# is played again by tools/replay/check.gd, the checker behind scripts/replay.sh --check,
# and passes on the same three conditions, its line being "ok  <file>: N checks...": the
# fight matched the recording on every check. One that fails means the fight no longer
# plays out as it did; the README says what to do then.
#
# TEST_TIMEOUT is the time limit for one test, in whole seconds (120 by default). It is
# there to stop a test that hangs, not to time a slow one: the slowest test takes about
# 20 seconds on an Apple M4 and has taken more than 40 on GitHub's runner, whose speed
# changes from run to run (issue #130). It runs out before --quit-after does, on purpose:
# headless Godot sleeps 6.9 ms a frame, so the 24000 frames given to a test last about
# 165 seconds. A test that printed "all passed" but never called quit() would otherwise
# leave through --quit-after with code 0 and look fine.
set -u
cd "$(dirname "$0")/.." || exit 1
source scripts/godot.sh || exit 1

timeout_s="${TEST_TIMEOUT:-120}"
import_timeout_s="${TEST_IMPORT_TIMEOUT:-300}"
case "$timeout_s$import_timeout_s" in
  *[!0-9]*) echo "test: TEST_TIMEOUT and TEST_IMPORT_TIMEOUT are whole seconds"; exit 1 ;;
esac
# 200 frames for each second allowed (24000 by default): about 1.4 times the time limit.
quit_after=$((timeout_s * 200))

# A line that matches this fails the test: the tests' own "FAILED: ..." and "3 failed",
# and Godot's ERROR, SCRIPT ERROR, USER ERROR, "Parse Error" and "Could not find type"
# (a class_name the class cache doesn't know). WARNING lines never fail a test.
bad_lines='ERROR|FAILED|[Ff]ailed|Parse Error|Could not find type'

# The only lines matching $bad_lines that are noise. Each pattern matches a whole line and
# has its reason. Keep this list as short and as exact as it can be: a pattern that is too
# wide hides real failures.
ignored=(
  # Headless Godot's dummy audio driver counts every stream that was ever played as still
  # in use when the program ends, however it was stopped or freed (docs/STATUS.md, "Things
  # that have bitten us"). Printed by the five tests that play a sound. The matching
  # "WARNING: N ObjectDB instances were leaked at exit" needs no entry: warnings don't fail.
  '^ERROR: [0-9]+ resources still in use at exit \(run with --verbose for details\)\.$'
)
ignore_args=()
for pattern in "${ignored[@]}"; do
  ignore_args+=(-e "$pattern")
done

tmp="$(mktemp -d "${TMPDIR:-/tmp}/dghf-tests.XXXXXX")" || exit 1
trap 'rm -rf "$tmp"' EXIT
esc="$(printf '\033')"

# run_limited <seconds> <log> <command...>: runs the command with its output in <log> and
# kills it after <seconds>. Sets $status, $timed_out (1 if it was killed) and $took.
run_limited() {
  local seconds="$1" log="$2" started="$SECONDS" pid watchdog
  shift 2
  rm -f "$log.timed_out"
  "$@" >"$log" 2>&1 </dev/null &
  pid=$!
  (
    trap 'kill "$sleeper" 2>/dev/null; exit 0' TERM
    sleep "$seconds" &
    sleeper=$!
    wait "$sleeper"
    : >"$log.timed_out"
    kill -9 "$pid"
  ) >/dev/null 2>&1 &
  watchdog=$!
  wait "$pid" 2>/dev/null
  status=$?
  kill "$watchdog" 2>/dev/null
  wait "$watchdog" 2>/dev/null
  timed_out=0
  [ -f "$log.timed_out" ] && timed_out=1
  took=$((SECONDS - started))
}

# why_failed <log> <seconds allowed> <the line it must print, as a pattern for the whole
# line, or nothing>: prints what is wrong with the run that just ended, indented, and
# nothing at all if it passed.
why_failed() {
  local log="$1" limit="$2" must_print="$3" clean="$1.clean" offending wrong=0
  # Colour codes and Windows line ends out, then the ignored lines.
  tr -d '\r' <"$log" | sed "s/${esc}\[[0-9;]*[A-Za-z]//g" | grep -Ev "${ignore_args[@]}" >"$clean"
  if [ "$timed_out" = 1 ]; then
    echo "    still running after ${limit}s, killed: it hangs, or never calls quit()"
    wrong=1
  elif [ "$status" != 0 ]; then
    echo "    Godot exited with code $status"
    wrong=1
  fi
  # The offending lines, each with the indented lines under it: Godot's "at: file:line".
  offending="$(awk -v bad="$bad_lines" '$0 ~ bad { print; under = 1; next } under && /^[ \t]/ { print; next } { under = 0 }' "$clean")"
  if [ -n "$offending" ]; then
    echo "$offending" | head -n 40 | sed 's/^/    > /'
  fi
  if [ "$must_print" = 'all passed' ] && ! grep -qx 'all passed' "$clean"; then
    echo "    it never printed 'all passed'"
    wrong=1
  elif [ -n "$must_print" ] && ! grep -Eqx "$must_print" "$clean"; then
    wrong=1
  fi
  # Something is wrong and there is no line to point at: show where the output stopped.
  if [ "$wrong" = 1 ] && [ -z "$offending" ]; then
    echo "    its output ended with:"
    tail -n 15 "$clean" | sed 's/^/    | /'
  fi
}

report() {
  local name="$1" why="$2"
  if [ -z "$why" ]; then
    printf '%-*s pass  %3ds\n' "$width" "$name" "$took"
    return 0
  fi
  printf '%-*s FAIL  %3ds\n' "$width" "$name" "$took"
  echo "$why"
  return 1
}

tests=()
if [ $# -eq 0 ]; then
  for file in tests/*_test.gd; do
    [ -f "$file" ] && tests+=("$file")
  done
else
  for arg in "$@"; do
    name="$(basename "$arg" .gd)"
    tests+=("tests/${name%_test}_test.gd")
  done
fi
if [ ${#tests[@]} -eq 0 ]; then
  echo "test: no tests/*_test.gd found, nothing ran"
  exit 1
fi
# The kept replays, on a full run only.
replays=()
if [ $# -eq 0 ]; then
  for file in tests/replays/*.json; do
    [ -f "$file" ] && replays+=("$file")
  done
fi
# The first column is as wide as the longest name.
width=22
for file in ${replays[@]+"${replays[@]}"}; do
  name="replays/$(basename "$file" .json)"
  [ ${#name} -gt "$width" ] && width=${#name}
done

echo "test: $("$GODOT_BIN" --version 2>/dev/null </dev/null | head -n 1) ($GODOT_BIN)"
started_all="$SECONDS"
passed=0
failed=0
failed_names=""

# The import comes first, every time: it builds the class cache, without which a new
# class_name is "Could not find type", and a fresh clone has no .godot folder at all.
run_limited "$import_timeout_s" "$tmp/import.log" "$GODOT_BIN" --headless --path . --import
if ! report "import" "$(why_failed "$tmp/import.log" "$import_timeout_s" '')"; then
  failed=$((failed + 1))
  failed_names="$failed_names import"
fi

for file in "${tests[@]}"; do
  name="$(basename "$file" .gd)"
  if [ ! -f "$file" ]; then
    took=0
    report "$name" "    there is no $file"
  else
    run_limited "$timeout_s" "$tmp/$name.log" "$GODOT_BIN" --headless --path . -s "$file" --quit-after "$quit_after"
    report "$name" "$(why_failed "$tmp/$name.log" "$timeout_s" 'all passed')"
  fi
  if [ $? -eq 0 ]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    failed_names="$failed_names $name"
    # On GitHub, also put the failure on the pull request's summary.
    [ -n "${GITHUB_ACTIONS:-}" ] && echo "::error file=$file,title=$name::$name failed, see the log of this step"
  fi
done

for file in ${replays[@]+"${replays[@]}"}; do
  name="replays/$(basename "$file" .json)"
  log="$tmp/replay_$(basename "$file" .json).log"
  run_limited "$timeout_s" "$log" "$GODOT_BIN" --headless --path . -s tools/replay/check.gd --quit-after "$quit_after" -- "res://$file"
  why="$(why_failed "$log" "$timeout_s" 'ok +.*')"
  # The checker's own line says it best: the tick where the fight differs, or why the file can't be read.
  verdict="$(grep -E '^(DIFFERS|UNREAD) ' "$log.clean")"
  [ -n "$why" ] && [ -n "$verdict" ] && why="$(echo "$verdict" | sed 's/^/    > /')"
  if report "$name" "$why"; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    failed_names="$failed_names $name"
    if grep -q '^DIFFERS' "$log.clean"; then
      echo "    The fight no longer plays out as this session recorded it. If this change alters the"
      echo "    fight on purpose, watch it (scripts/replay.sh $file) and accept it in the"
      echo "    same pull request: scripts/replay.sh --bless $file. If nothing was meant"
      echo "    to change, the change broke something. More in tests/replays/README.md."
    fi
    [ -n "${GITHUB_ACTIONS:-}" ] && echo "::error file=$file,title=$name::$name failed, see the log of this step"
  fi
done

echo "test: $passed passed, $failed failed, in $((SECONDS - started_all))s"
if [ "$failed" -gt 0 ]; then
  echo "test: failed:$failed_names"
  exit 1
fi
if [ "$passed" -eq 0 ]; then
  echo "test: no test ran"
  exit 1
fi
