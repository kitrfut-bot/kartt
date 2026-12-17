#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Render terminates TLS. Only the edge listener accepts public traffic.
export GAME_PORT="${GAME_PORT:-24771}"
pids=()
stop() {
    for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
    wait || true
}
trap stop EXIT
trap 'exit 0' TERM INT
build/godot --headless --main-pack build/server.pck -- --server --websocket --port="$GAME_PORT" &
pids+=($!)
build/caddy run --config server/Caddyfile &
pids+=($!)
wait -n
