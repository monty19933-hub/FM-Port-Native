#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
build_dir=${FM_WINDOWS_BUILD_DIR:-"$repo_root/build-windows-x64"}
if ! command -v x86_64-w64-mingw32-g++ >/dev/null 2>&1; then
  echo "Windows helper build requires x86_64-w64-mingw32-g++ (macOS: brew install mingw-w64)." >&2
  exit 2
fi

cmake -S "$repo_root" -B "$build_dir" -G Ninja \
  "-DCMAKE_TOOLCHAIN_FILE=$repo_root/packaging/windows-x64-toolchain.cmake" \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DFMCORE_BUILD_EXAMPLE=OFF \
  -DFM_IMPORT_INTEGRATION_CUE= -DFMCORE_RETAIL_TEST_CACHE=
cmake --build "$build_dir" --parallel --target fm-import fmcore-bridge
python3 "$repo_root/scripts/audit_windows_helpers.py" \
  "$build_dir/components/fmimport/fm-import.exe" \
  "$build_dir/components/fmcore/fmcore-bridge.exe"
