#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
build_dir=${FM_BUILD_DIR:-"$repo_root/build"}

cmake_args=(
  -S "$repo_root"
  -B "$build_dir"
  -G Ninja
  -DCMAKE_BUILD_TYPE=RelWithDebInfo
  "-DFM_IMPORT_INTEGRATION_CUE=${FM_CUE:-}"
  "-DFMCORE_RETAIL_TEST_CACHE=${FM_CACHE:-}"
)

cmake "${cmake_args[@]}"
