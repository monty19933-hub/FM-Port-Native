#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
godot_bin=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}

if [ ! -x "$godot_bin" ]; then
  echo "Godot was not found at $godot_bin" >&2
  exit 1
fi

if [ "${1:-}" = "--editor" ]; then
  exec "$godot_bin" --editor --path "$repo_root/app"
fi

exec "$godot_bin" --path "$repo_root/app"

