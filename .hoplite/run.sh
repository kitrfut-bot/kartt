#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../breakline"
if [[ ! -f build/web/index.html || ! -f build/server.pck ]]; then
    bash server/build.sh
fi
export PORT="${PORT:-3000}"
export XDG_DATA_HOME="$PWD/build/preview-data"
exec bash server/start.sh
