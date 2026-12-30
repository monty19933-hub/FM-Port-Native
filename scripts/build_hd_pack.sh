#!/usr/bin/env bash
# Build the private texture pack for the Remastered graphics option from the
# player's own import cache, on this computer. Nothing is uploaded, and the
# pack must never be added to the source or to a package.
#
#   FM_CACHE=... FM_HD_PYTHON=... FM_HD_MODELS=... bash scripts/build_hd_pack.sh
#
# FM_HD_PYTHON needs torch, spandrel, numpy, scipy and Pillow.
# FM_HD_MODELS holds RealESRGAN_x4plus.pth and RealESRGAN_x4plus_anime_6B.pth.
# FM_HD_OUT is the finished pack; by default the app's own private folder.
# FM_HD_UPDATE=1 adds what an existing pack does not have yet, for example
# after an update of the game with new pages. Its pictures stay as they are,
# except the few that a newer builder draws better (REDONE in build_pack.py).
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
godot_bin=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
python_bin=${FM_HD_PYTHON:-python3}
models=${FM_HD_MODELS:?Set FM_HD_MODELS to the folder with the two Real-ESRGAN models}
cache=${FM_CACHE:?Set FM_CACHE to the private import cache}
out=${FM_HD_OUT:-"$HOME/Library/Application Support/Godot/app_userdata/FM Port Native/hd-pack-v1"}
work=${FM_HD_WORK:-$(mktemp -d "${TMPDIR:-/tmp}/fm-hd-pack.XXXXXX")}
survey_jobs=${FM_HD_SURVEY_JOBS:-8}
build_jobs=${FM_HD_BUILD_JOBS:-3}

for model in RealESRGAN_x4plus.pth RealESRGAN_x4plus_anime_6B.pth; do
  if [ ! -f "$models/$model" ]; then echo "Missing $models/$model" >&2; exit 2; fi
done
"$python_bin" -c 'import torch, spandrel, numpy, scipy, PIL' || exit 2
case "$out" in
  "$repo_root"/user-data/*) ;;
  "$repo_root"/*) echo "The pack is private and cannot be written into the source: $out" >&2; exit 3 ;;
esac
update=0
if [ -e "$out" ]; then
  if [ "${FM_HD_UPDATE:-0}" != 1 ]; then
    echo "Preserving the existing pack: $out. Move it aside first, or set FM_HD_UPDATE=1 to add what it lacks." >&2
    exit 3
  fi
  if [ ! -f "$out/index.json" ]; then echo "No index in $out" >&2; exit 3; fi
  update=1
fi
export FM_IMPORT_CACHE="$cache"
mkdir -p "$work/survey" "$work/pack"
if [ "$update" = 1 ] && [ ! -e "$work/pack/index.json" ]; then cp "$out/index.json" "$work/pack/index.json"; fi
echo "Working folder: $work"

survey() {
  if ! FM_SETTINGS_FILE="$work/settings-$1-$2.json" "$godot_bin" --headless --audio-driver Dummy --path "$repo_root/app" \
    --script res://tests/hd_survey.gd -- "--group=$1" "--shard=$2/$3" "--file=$work/survey/$1-$2.json" --steps=14 \
    > "$work/survey/$1-$2.log" 2>&1 || ! grep -q FM_HD_SURVEY_OK "$work/survey/$1-$2.log"; then
    echo "$1 $2" >> "$work/survey.failed"
  fi
}
echo "1/3  Listing the textures each screen uses"
for plan in screens:1 basics:1 moving:1 places:1 arenas:1 cards:8 tales:8 models:80; do
  count=${plan#*:}
  for ((i = 0; i < count; i++)); do
    while [ "$(jobs -rp | wc -l)" -ge "$survey_jobs" ]; do sleep 0.2; done
    survey "${plan%%:*}" "$i" "$count" &
  done
done
wait
if [ -e "$work/survey.failed" ]; then echo "Survey failed:"; cat "$work/survey.failed"; exit 4; fi

echo "2/3  Upscaling (this takes a while; it can be resumed with FM_HD_WORK=$work)"
for ((i = 0; i < build_jobs; i++)); do
  (
    "$python_bin" "$repo_root/tools/hd/build_pack.py" --cache "$cache" --survey "$work/survey" --models "$models" \
      --out "$work/pack" --part "$i/$build_jobs" --resume || echo "$i" >> "$work/build.failed"
  ) &
done
wait
if [ -e "$work/build.failed" ]; then rm "$work/build.failed"; echo "Upscaling failed; see above." >&2; exit 4; fi
"$python_bin" "$repo_root/tools/hd/build_pack.py" --out "$work/pack" --merge

echo "3/3  Installing"
if [ "$update" = 1 ]; then
  # An update never takes anything away.
  "$python_bin" - "$out/index.json" "$work/pack/index.json" <<'CHECK' || exit 5
import json, sys
old, new = (json.load(open(path))["textures"] for path in sys.argv[1:])
lost = len(old.keys() - new.keys())
if lost or not new:
    sys.exit(f"The new index lacks {lost} textures of the installed one. Nothing was changed.")
CHECK
fi
mkdir -p "$(dirname "$out")"
if [ "$update" = 0 ]; then mkdir "$out"; fi
# The index comes last, so an interrupted update leaves the pack usable.
(cd "$work/pack" && tar --exclude 'part-*' --exclude 'report-*' --exclude ./index.json -cf - .) | (cd "$out" && tar -xf -)
cp "$work/pack/index.json" "$out/index.json.new"
mv "$out/index.json.new" "$out/index.json"
echo "FM_HD_PACK_INSTALLED · $out"
