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
build/godot --headless --main-pack build/server.pck -- --server --port="$GAME_PORT" &
pids+=($!)
# Don't advertise a healthy service until the game socket is listening.
until (exec 3<>"/dev/tcp/127.0.0.1/$GAME_PORT") 2>/dev/null; do
    kill -0 "${pids[0]}" 2>/dev/null || exit 1
    sleep 0.2
done
build/caddy run --config server/Caddyfile &
pids+=($!)
wait -n
