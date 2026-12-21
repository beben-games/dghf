#!/usr/bin/env bash
# Plays a replay saved from the game with F10 (issue #120).
# Usage: scripts/replay.sh <file>                 watch it in a window
#        scripts/replay.sh --check <file> ...     play without a window and say whether the
#                                                 fight still matches each recording
#        scripts/replay.sh --bless <file> ...     rewrite the files' checks from this run, after
#                                                 the game was changed on purpose
set -u
here="$PWD"
cd "$(dirname "$0")/.." || exit 1
source scripts/godot.sh || exit 1
# The first run after a clone has to import the project once.
[ -d .godot ] || "$GODOT_BIN" --headless --path . --import >/dev/null 2>&1

# A path as it was typed, made absolute: Godot runs from the project's folder.
absolute() {
	case "$1" in
		/*|res://*|user://*) printf '%s' "$1" ;;
		*) printf '%s' "$here/$1" ;;
	esac
}

mode=watch
case "${1:-}" in
	--check) mode=check; shift ;;
	--bless) mode=bless; shift ;;
esac
if [ $# -eq 0 ]; then
	sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'
	exit 1
fi
if [ "$mode" = watch ]; then
	exec "$GODOT_BIN" --path . res://scenes/levels/poc_stage/poc_stage.tscn -- "--replay=$(absolute "$1")"
fi
args=()
[ "$mode" = bless ] && args+=(--bless)
for file in "$@"; do
	args+=("$(absolute "$file")")
done
"$GODOT_BIN" --headless --path . -s tools/replay/check.gd --quit-after 2000000 -- "${args[@]}" 2>&1 | grep -v "resources still in use at exit\|at: cleanup\|at: clear\|instances were leaked at exit\|^Godot Engine v\|^$"
exit "${PIPESTATUS[0]}"
