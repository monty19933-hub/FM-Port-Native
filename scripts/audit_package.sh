#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -eq 0 ]; then
  echo "Usage: $0 <package-directory> [...]" >&2
  exit 2
fi

failures=0
script_dir=$(cd "$(dirname "$0")" && pwd)
for package_root in "$@"; do
  if [ ! -d "$package_root" ]; then
    echo "Package audit target is not a directory: $package_root" >&2
    failures=1
    continue
  fi

  case "$(basename "$package_root")" in
    FM-Port-Native-Windows-*)
      for required in "FM Port Native.exe" "FM Port Native.pck" "FM Card Studio.exe" "FM Card Studio.pck" "support/bin/fm-import.exe" "support/bin/fmcore-bridge.exe"; do
        if [ ! -s "$package_root/$required" ]; then
          echo "Missing Windows runtime file: $package_root/$required" >&2
          failures=1
        fi
      done
      if ! python3 "$script_dir/audit_windows_helpers.py" "$package_root/support/bin/fm-import.exe" "$package_root/support/bin/fmcore-bridge.exe"; then
        failures=1
      fi
      ;;
    FM-Port-Native-macOS-*)
      for player in "FM Port Native" "FM Card Studio"; do
        for required in "Contents/MacOS/$player" "Contents/Resources/support/bin/fm-import" "Contents/Resources/support/bin/fmcore-bridge"; do
          if [ ! -x "$package_root/$player.app/$required" ]; then
            echo "Missing macOS runtime file: $package_root/$player.app/$required" >&2
            failures=1
          fi
        done
        if [ ! -s "$package_root/$player.app/Contents/Resources/$player.pck" ]; then
          echo "Missing game resources for $player" >&2
          failures=1
        fi
      done
      ;;
  esac

  while IFS= read -r -d '' path; do
    relative=${path#"$package_root"/}
    lower=$(printf '%s' "$relative" | tr '[:upper:]' '[:lower:]')
    case "$lower" in
      *.bin|*.cue|*.iso|*.chd|*.mcd|*.mcr|*.srm|*.raw2352|*.xa|*.str|*.webp|*.pth)
        echo "Forbidden user/extracted asset in package: $path" >&2
        failures=1
        ;;
    esac
    case "/$lower/" in
      */retail-cache*/*|*/private-cache*/*|*/presentation/retail-ui-v*/*|*/bios/*|*/extracted/*|*/imports/*|*/hd-pack*/*)
        echo "Forbidden private-data path in package: $path" >&2
        failures=1
        ;;
      */runtime/retroarch/*|*/beetle*/*|*/duckstation*/*)
        echo "Forbidden emulator runtime path in native package: $path" >&2
        failures=1
        ;;
    esac
    case "$lower" in
      *launch_enhanced*|*install_beetle*|*memory_card*)
        echo "Forbidden legacy runtime helper in native package: $path" >&2
        failures=1
        ;;
    esac
  done < <(find "$package_root" -type f -print0)

  while IFS= read -r -d '' link; do
    echo "Unexpected symbolic link in source-clean package: $link" >&2
    failures=1
  done < <(find "$package_root" -type l -print0)
done

if [ "$failures" -ne 0 ]; then
  exit 1
fi

echo "FM_PACKAGE_AUDIT_OK · native-only package with no disc, BIOS, emulator runtime, memory-card, raw XA/STR, or private-cache files"
