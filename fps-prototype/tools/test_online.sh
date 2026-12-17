#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
port="${TEST_PORT:-24963}"
logs=$(mktemp -d)
echo "Testing in $logs"
pids=()
cleanup() {
    for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
    wait || true
    echo "Logs: $logs"
}
trap cleanup EXIT
"$GODOT" --headless --import >"$logs/import.log" 2>&1
if [[ -z "${TEST_URL:-}" ]]; then
    : >"$logs/server.log"
    "$GODOT" --headless -- --server --port="$port" >"$logs/server.log" 2>&1 &
    pids+=("$!")
    for _ in {1..160}; do
        if grep -q 'Breakline listening' "$logs/server.log"; then break; fi
        sleep 0.1
    done
    grep -q 'Breakline listening' "$logs/server.log" || { cat "$logs/server.log"; exit 1; }
    TEST_URL="ws://127.0.0.1:$port/breakline"
fi
args=(--script res://tools/online_client.gd -- --test-defaults "--url=$TEST_URL" "--code-file=$logs/code")
for role in host guest; do
    display=(--headless)
    if [[ "$role" = host && "${CAPTURE:-0}" = 1 ]]; then display=(--audio-driver Dummy --resolution 1280x720); fi
    "$GODOT" --max-fps 60 "${display[@]}" "${args[@]}" "--$role-player" >"$logs/$role.log" 2>&1 &
    pids+=("$!")
done
status=0
for pid in "${pids[@]: -2}"; do wait "$pid" || status=1; done
cat "$logs/host.log" "$logs/guest.log"
if grep -E 'SCRIPT ERROR|^ERROR:|^FAIL' "$logs"/*.log; then status=1; fi
exit "$status"
