#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
destination=${FM_CORE_DIR:-"$repo_root/.cache/runtime/cores"}
machine=$(uname -m)

case "$machine" in
  arm64)
    platform=arm64
    ;;
  x86_64)
    platform=x86_64
    ;;
  *)
    echo "Unsupported macOS architecture: $machine" >&2
    exit 2
    ;;
esac

archive_url="https://buildbot.libretro.com/nightly/apple/osx/$platform/latest/mednafen_psx_hw_libretro.dylib.zip"
download_dir=$(mktemp -d "${TMPDIR:-/tmp}/fm-beetle.XXXXXX")
trap 'rm -rf "$download_dir"' EXIT

echo "Downloading the official Beetle PSX HW nightly for $platform"
curl --fail --location --proto '=https' --tlsv1.2 \
  "$archive_url" --output "$download_dir/core.zip"
unzip -q "$download_dir/core.zip" -d "$download_dir/unpacked"

core_path="$download_dir/unpacked/mednafen_psx_hw_libretro.dylib"
if [ ! -f "$core_path" ]; then
  echo "Downloaded archive did not contain the expected core" >&2
  exit 3
fi

if ! file "$core_path" | grep -q "$machine"; then
  echo "Downloaded core does not contain the current architecture: $machine" >&2
  exit 3
fi

mkdir -p "$destination"
cp "$core_path" "$destination/mednafen_psx_hw_libretro.dylib"
chmod 755 "$destination/mednafen_psx_hw_libretro.dylib"

hash=$(shasum -a 256 "$destination/mednafen_psx_hw_libretro.dylib" | awk '{print $1}')
cat > "$destination/mednafen_psx_hw_libretro.provenance.txt" <<EOF
source=$archive_url
downloaded_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)
sha256=$hash
license=GPL-2.0
source_code=https://github.com/libretro/beetle-psx-libretro
EOF

echo "Installed: $destination/mednafen_psx_hw_libretro.dylib"
echo "sha256: $hash"
echo "The core remains a separately licensed, user-local component; see THIRD_PARTY_NOTICES.md."
