#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
port=${PORT:-29367}
pids=()
host=localhost
transport=()
if [[ ${1:-} == --websocket ]]; then
    host=wss://localhost
    transport=(--websocket)
fi
cleanup() {
    for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
    wait || true
    if grep -Eh 'ERROR|WARNING|PASS|listening' "$scratch"/*.log; then :; fi
    rm -rf "$scratch"
}
trap cleanup EXIT
openssl req -x509 -nodes -newkey rsa:2048 -keyout "$scratch/key.pem" -out "$scratch/cert.crt" \
    -subj /CN=localhost -addext subjectAltName=DNS:localhost -days 1 2>/dev/null
XDG_DATA_HOME="$scratch/host" godot --headless -- --server "${transport[@]}" --port="$port" \
    --cert="$scratch/cert.crt" --key="$scratch/key.pem" > "$scratch/host.log" 2>&1 &
pids+=($!)
sleep 1
for arena in 0 1; do
    for role in owner guest; do
        name="$arena-$role"
        XDG_DATA_HOME="$scratch/$name" ROOM_FILE="$scratch/code-$arena" ARENA="$arena" \
            timeout 50 godot --headless tests/online.tscn -- --host="$host" --port="$port" \
            --ca="$scratch/cert.crt" --"$role" > "$scratch/$name.log" 2>&1 &
        pids+=($!)
    done
done
result=0
for pid in "${pids[@]:1}"; do wait "$pid" || result=1; done
if grep -q ERROR "$scratch"/*.log || [ "$(grep -hl 'PASS:' "$scratch"/*-*.log | wc -l)" != 4 ]; then
    head -n 35 "$scratch"/*.log
    result=1
fi
exit "$result"
