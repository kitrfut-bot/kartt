#!/usr/bin/env bash
# Runs every automated check headless. Usage: GODOT=/path/to/godot tools/run_tests.sh
# Exit code is non-zero if any check fails.
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 2
fail=0

# A fresh checkout has no .godot cache; build it first or script classes (Catalog, Bot...) are unknown.
if ! import_log=$("$GODOT" --headless --path . --import 2>&1) || grep -qE "SCRIPT ERROR|^ERROR:" <<< "$import_log"; then
    echo "$import_log" >&2
    exit 1
fi

run() {                       # run <title> <grep-filter> <godot args...>
    local title="$1" filter="$2"; shift 2
    echo "== $title"
    local out code
    out=$("$GODOT" "$@" 2>&1); code=$?
    echo "$out" | sed 's/\x1b\[[0-9;]*m//g' | grep -E "$filter"
    if [ "$code" -ne 0 ] || grep -qE "SCRIPT ERROR|^ERROR:" <<< "$out"; then
        echo "   -> FAILED (exit $code); last lines of the full log:"
        echo "$out" | sed 's/\x1b\[[0-9;]*m//g' | tail -25 | sed 's/^/      | /'
        fail=1
    fi
}

run "unit tests"   "ok|FAIL|passed|failed"      --headless --path . --script res://tools/unit_tests.gd
run "binding audit" "BINDING|Checked"            --headless --path . --script res://tools/audit_bindings.gd
run "smoke test, sandbox half (simulated 60 fps)" "^[A-Z]|ok|FAIL|passed|FAILED|SCRIPT ERROR" --headless --fixed-fps 60 --path . res://tools/smoke_test.tscn -- sandbox --test-defaults
run "smoke test, match half (simulated 60 fps)" "^[A-Z]|ok|FAIL|passed|FAILED|SCRIPT ERROR" --headless --fixed-fps 60 --path . res://tools/smoke_test.tscn -- match --test-defaults
run "practice rules" "ok |FAIL" --headless --fixed-fps 60 --path . res://tools/practice_test.tscn -- --test-defaults
run "practice menu" "ok |FAIL" --headless --path . --script res://tools/practice_menu_test.gd -- --test-defaults
run "round simulation" "ok |FAIL" --headless --path . --script res://tools/round_simulation_test.gd
run "isolated worlds" "ok |FAIL|passed" --headless --fixed-fps 60 --path . res://tools/world_test.tscn -- --test-defaults
for suite in arena frost gear shop weapon combat results down assist camera animation options layout map; do
    run "$suite" "ok|OK|FAIL|passed" --headless --fixed-fps 60 --path . "res://tools/${suite}_test.tscn" -- --test-defaults
done
run "view flow" "ok|FAIL" --headless --fixed-fps 60 --path . res://tools/view_flow.tscn -- --test-defaults
run "audio mixer" "ok|FAIL" --headless --audio-driver Dummy --path . res://tools/audio_test.tscn -- --audio-playback --test-defaults
exit $fail
