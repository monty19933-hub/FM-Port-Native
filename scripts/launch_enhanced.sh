#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
backend=""
profile="original"
cue=""
core=""
bios_dir=""
dry_run=0
expected_hash="6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c"

usage() {
  echo "Usage: $0 --backend duckstation|retroarch --profile original|hd --cue FILE [--core FILE] [--bios-dir DIR] [--dry-run]"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --backend) backend=${2:-}; shift 2 ;;
    --profile) profile=${2:-}; shift 2 ;;
    --cue) cue=${2:-}; shift 2 ;;
    --core) core=${2:-}; shift 2 ;;
    --bios-dir) bios_dir=${2:-}; shift 2 ;;
    --dry-run) dry_run=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ "$profile" != "original" ] && [ "$profile" != "hd" ]; then
  echo "Profile must be original or hd" >&2
  exit 2
fi
if [ ! -f "$cue" ]; then
  echo "CUE not found: $cue" >&2
  exit 2
fi

# The launcher is also a public entry point, so it repeats the exact-disc gate
# instead of trusting UI state or a previously imported manifest. This keeps a
# changed CUE/BIN from being launched accidentally after setup.
importer=${FM_IMPORT_BIN:-}
if [ -z "$importer" ]; then
  for candidate in \
    "$repo_root/build/components/fmimport/fm-import" \
    "$repo_root/build/fm-import" \
    "$repo_root/bin/fm-import" \
    "$repo_root/fm-import"; do
    if [ -x "$candidate" ]; then
      importer="$candidate"
      break
    fi
  done
fi
if [ ! -x "$importer" ]; then
  echo "fm-import is required to validate the current disc before launch. Set FM_IMPORT_BIN." >&2
  exit 3
fi
if ! inspection=$("$importer" inspect "$cue"); then
  echo "The current disc could not be inspected; launch is blocked." >&2
  exit 4
fi
if ! printf '%s\n' "$inspection" | grep -q '"supported": true' || \
   ! printf '%s\n' "$inspection" | grep -q "\"bin_sha256\": \"$expected_hash\"" || \
   ! printf '%s\n' "$inspection" | grep -q '"track_mode": "MODE2/2352"'; then
  echo "Unsupported or changed disc image; Enhanced Original launch is blocked." >&2
  exit 4
fi
echo "Validated exact USA disc: $expected_hash"

case "$backend" in
  duckstation)
    executable=${DUCKSTATION_BIN:-/Applications/DuckStation.app/Contents/MacOS/DuckStation}
    if [ ! -x "$executable" ]; then
      echo "DuckStation was not found. Set DUCKSTATION_BIN." >&2
      exit 3
    fi
    command=("$executable" -batch "$cue")
    ;;
  retroarch)
    executable=${RETROARCH_BIN:-/Applications/RetroArch.app/Contents/MacOS/RetroArch}
    if [ ! -x "$executable" ]; then
      echo "RetroArch was not found. Set RETROARCH_BIN." >&2
      exit 3
    fi
    if [ -z "$core" ]; then
      for candidate in \
        "$repo_root/.cache/runtime/cores/mednafen_psx_hw_libretro.dylib" \
        "$HOME/Library/Application Support/FM Port/cores/mednafen_psx_hw_libretro.dylib" \
        "$HOME/Library/Application Support/RetroArch/cores/mednafen_psx_hw_libretro.dylib" \
        "$HOME/Documents/RetroArch/cores/mednafen_psx_hw_libretro.dylib"; do
        if [ -f "$candidate" ]; then
          core="$candidate"
          break
        fi
      done
    fi
    if [ ! -f "$core" ]; then
      echo "Beetle PSX HW core not found: $core" >&2
      echo "Install a user-local core with scripts/install_beetle_core.sh or pass --core FILE." >&2
      exit 3
    fi
    if [ -z "$bios_dir" ] || [ ! -d "$bios_dir" ]; then
      echo "A valid --bios-dir is required for the isolated Beetle profile." >&2
      exit 3
    fi
    if [ -n "${FM_RUNTIME_CACHE:-}" ]; then
      cache_root=$FM_RUNTIME_CACHE
    elif [ "$(uname -s)" = "Darwin" ]; then
      cache_root="$HOME/Library/Application Support/FM Port/runtime"
    else
      cache_root="${XDG_DATA_HOME:-$HOME/.local/share}/fm-port/runtime"
    fi
    profile_root="$cache_root/$profile"
    shared_saves="$cache_root/shared-saves"
    frontend_cfg="$profile_root/retroarch.cfg"
    if [ "$dry_run" -eq 0 ]; then
      mkdir -p "$shared_saves" "$profile_root/states"
      cp "$repo_root/runtime/retroarch/$profile.opt" "$profile_root/core-options.cfg"
      {
        if [ "$profile" = "hd" ]; then
          printf 'video_driver = "vulkan"\n'
        else
          printf 'video_driver = "metal"\n'
        fi
        printf 'video_fullscreen = "true"\n'
        printf 'aspect_ratio_index = "22"\n'
        printf 'video_scale_integer = "false"\n'
        printf 'video_smooth = "false"\n'
        printf 'core_options_path = "%s"\n' "$profile_root/core-options.cfg"
        printf 'savefile_directory = "%s"\n' "$shared_saves"
        printf 'savestate_directory = "%s"\n' "$profile_root/states"
        printf 'savestate_auto_save = "false"\n'
        printf 'savestate_auto_load = "false"\n'
        printf 'block_sram_overwrite = "true"\n'
        printf 'system_directory = "%s"\n' "$bios_dir"
      } > "$frontend_cfg"
    fi
    command=("$executable" --config "$frontend_cfg" --libretro "$core" --fullscreen "$cue")
    ;;
  *)
    echo "Backend must be duckstation or retroarch" >&2
    usage >&2
    exit 2
    ;;
esac

printf 'Launching:'
printf ' %q' "${command[@]}"
printf '\n'

if [ "$dry_run" -eq 1 ]; then
  exit 0
fi

exec "${command[@]}"
