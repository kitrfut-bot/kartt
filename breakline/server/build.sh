#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/web
cache="${BREAKLINE_CACHE:-$(mktemp -d)}"
mkdir -p "$cache"
if [[ -z "${BREAKLINE_CACHE:-}" ]]; then
    trap 'rm -rf "$cache"' EXIT
fi
fetch() {
    local file="$cache/$1" url="$2" digest="$3"
    if [[ ! -f "$file" ]]; then
        curl -fsSL --retry 3 "$url" -o "$file.part"
        mv "$file.part" "$file"
    fi
    echo "$digest  $file" | sha256sum -c -
}

release=4.7.2-stable
base="https://github.com/godotengine/godot-builds/releases/download/$release"
editor="Godot_v${release}_linux.x86_64"
fetch "$editor.zip" "$base/$editor.zip" cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
unzip -op "$cache/$editor.zip" "$editor" > build/godot
chmod +x build/godot

# Keep the pack and browser engine at the same exact RPC-compatible release.
templates="Godot_v${release}_export_templates.tpz"
fetch "$templates" "$base/$templates" f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011
export XDG_DATA_HOME="$cache/data"
mkdir -p "$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
unzip -joq "$cache/$templates" templates/web_nothreads_release.zip templates/version.txt \
    -d "$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
touch build/.gdignore
run_godot() {
    build/godot --headless "$@" 2>&1 | tee build/export.log
    if grep -Eq 'SCRIPT ERROR|^ERROR:' build/export.log; then exit 1; fi
}
run_godot --import
run_godot --export-pack Dedicated build/server.pck
run_godot --export-release Web build/web/index.html
test -s build/web/index.wasm && test -s build/web/index.pck || exit 1

proxy=caddy_2.11.9_linux_amd64.tar.gz
fetch "$proxy" "https://github.com/caddyserver/caddy/releases/download/v2.11.9/$proxy" 5b8cb7faf8726a2028ad96a66e54e6e81e8f361bc6175e5d22bbd997cc5177fb
tar xzf "$cache/$proxy" -C build caddy LICENSE
build/caddy validate --config server/Caddyfile
