#!/bin/bash
# Build command for an x86_64 Render native web service.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
archive=Godot_v4.7-stable_linux.x86_64.zip
curl --retry 3 --fail --location --output "build/$archive" \
  "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/$archive"
echo "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c  build/$archive" | sha256sum -c -
unzip -op "build/$archive" "${archive%.zip}" > build/godot
chmod +x build/godot
rm "build/$archive"
build/godot --headless --import
build/godot --headless --export-pack "Dedicated" build/server.pck

proxy=caddy_2.11.9_linux_amd64.tar.gz
curl --retry 3 --fail --location --output "build/$proxy" \
  "https://github.com/caddyserver/caddy/releases/download/v2.11.9/$proxy"
echo "5b8cb7faf8726a2028ad96a66e54e6e81e8f361bc6175e5d22bbd997cc5177fb  build/$proxy" | sha256sum -c -
tar xzf "build/$proxy" -C build caddy LICENSE
rm "build/$proxy"
build/caddy validate --config server/Caddyfile
