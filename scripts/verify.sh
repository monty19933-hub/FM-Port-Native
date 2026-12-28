#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
build_dir=${FM_BUILD_DIR:-"$repo_root/build"}
# The clocks and picture comparisons need a quiet machine. This runs only
# them, after a run without FM_GRAPHICAL_CLOCKS has covered the rest.
only_graphical=${FM_ONLY_GRAPHICAL:-0}
if [ "$only_graphical" = 1 ]; then
  : "${FM_CACHE:?FM_ONLY_GRAPHICAL needs FM_CACHE}"
  FM_GRAPHICAL_CLOCKS=1
fi

# Godot can return success despite script/parser errors. Require clean logs and
# explicit completion markers instead of trusting the process exit code alone.
verify_godot_log() {
  local log_path=$1
  local marker=${2:-}
  if [ ! -f "$log_path" ]; then
    echo "Godot did not produce its verification log: $log_path" >&2
    exit 1
  fi
  if grep -En 'SCRIPT ERROR:|Parse Error:|ERROR:' "$log_path"; then
    echo "Godot reported an error in $log_path" >&2
    exit 1
  fi
  if [ -n "$marker" ] && ! grep -Fq "$marker" "$log_path"; then
    echo "Godot did not finish the expected check ($marker): $log_path" >&2
    exit 1
  fi
}

"$repo_root/scripts/configure.sh"
cmake --build "$build_dir" --parallel
if [ "$only_graphical" != 1 ]; then
  ctest --test-dir "$build_dir" --output-on-failure
fi

importer=""
for candidate in "$build_dir/components/fmimport/fm-import" "$build_dir/components/fmimport/fm_import" "$build_dir/fm-import" "$build_dir/components/fmimport/fm-import.exe" "$build_dir/Debug/fm-import.exe" "$build_dir/Release/fm-import.exe"; do
  if [ -x "$candidate" ]; then
    importer="$candidate"
    break
  fi
done

bridge=""
for candidate in "$build_dir/components/fmcore/fmcore-bridge" "$build_dir/fmcore-bridge" "$build_dir/components/fmcore/fmcore-bridge.exe" "$build_dir/Debug/fmcore-bridge.exe" "$build_dir/Release/fmcore-bridge.exe"; do
  if [ -x "$candidate" ]; then
    bridge="$candidate"
    break
  fi
done
if [ -z "$bridge" ]; then
  echo "fmcore-bridge was not found in the configured build directory" >&2
  exit 1
fi
if [ -n "${FM_CACHE:-}" ] && ! command -v jq >/dev/null 2>&1; then
  echo "Native lifecycle and UI-cache verification require jq" >&2
  exit 1
fi

if [ -n "${FM_CUE:-}" ] && [ "$only_graphical" != 1 ]; then
  if [ -z "$importer" ]; then
    echo "FM_CUE was supplied but the fm-import executable was not found" >&2
    exit 1
  fi
  "$importer" inspect "$FM_CUE"
  if [ -n "${FM_CACHE:-}" ]; then
    "$importer" verify "$FM_CUE" --cache "$FM_CACHE"
    "$importer" verify-ui "$FM_CUE" --cache "$FM_CACHE"
    ui_v2_json=$("$importer" verify-ui-v2 "$FM_CUE" --cache "$FM_CACHE")
    printf '%s\n' "$ui_v2_json"
    printf '%s\n' "$ui_v2_json" | jq -e '
      .ok == true and
      .source_sha256 == "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c" and
      .base_cache.verified_files == 19 and
      .base_cache.verified_assets == 1444 and
      .retail_ui.schema == "fm.retail-ui-cache.v2" and
      .retail_ui.verified_files == 5 and
      .retail_ui.verified_assets == 4 and
      .retail_ui.manifest_sha256 == "41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7"
    ' >/dev/null
  fi
fi

if [ -n "${FM_CACHE:-}" ] && [ "$only_graphical" != 1 ]; then
  catalog_json=$("$bridge" retail-catalog "$FM_CACHE")
  printf '%s\n' "$catalog_json" | jq -e '
    .schema == "fmcore.retail-catalog.v1" and
    .ok == true and
    .cache_contract == "fm.native-content.v1" and
    .source_bin_sha256 == "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c" and
    .payload_sha256 == "189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808" and
    .counts.cards == 722 and
    .counts.opponents == 39
  ' >/dev/null

  native_tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/fm-port-native-verify.XXXXXX")
  native_session="$native_tmp_dir/free-duel.fmduel"
  native_output_one="$native_tmp_dir/autoplay-one.json"
  native_output_two="$native_tmp_dir/autoplay-two.json"
  native_status_output="$native_tmp_dir/status.json"
  campaign_save="$native_tmp_dir/campaign.fmprofile"
  campaign_save_first="$native_tmp_dir/campaign-first.fmprofile"
  campaign_new_output="$native_tmp_dir/campaign-new.json"
  campaign_final_one="$native_tmp_dir/campaign-final-one.json"
  campaign_final_two="$native_tmp_dir/campaign-final-two.json"
  campaign_status_output="$native_tmp_dir/campaign-status.json"
  cleanup_native_verify() {
    rm -f "$native_session"
    rm -f "$native_output_one"
    rm -f "$native_output_two"
    rm -f "$native_status_output"
    rm -f "$campaign_save"
    rm -f "$campaign_save_first"
    rm -f "$campaign_new_output"
    rm -f "$campaign_final_one"
    rm -f "$campaign_final_two"
    rm -f "$campaign_status_output"
    if ! rmdir "$native_tmp_dir" 2>/dev/null; then
      echo "Could not remove native verification directory: $native_tmp_dir" >&2
    fi
  }
  trap cleanup_native_verify EXIT

  "$bridge" retail-duel autoplay "$FM_CACHE" retail:duelist:01 305419896 "$native_session" > "$native_output_one"
  "$bridge" retail-duel autoplay "$FM_CACHE" retail:duelist:01 305419896 "$native_session" > "$native_output_two"
  if ! cmp -s "$native_output_one" "$native_output_two"; then
    echo "Native autoplay output diverged for an identical cache, seed, opponent, and session path" >&2
    exit 1
  fi
  jq -e '
    .schema == "fmcore.retail-duel.v1" and
    .ok == true and
    .payload_sha256 == "189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808" and
    .state.winner == 0 and
    .result.winner == 0 and
    (.result.rank | length) > 0 and
    (.result.reward_card_id | startswith("retail:")) and
    (.result.reward_name | length) > 0 and
    .replay.verified == true and
    .replay.actions > 0 and
    .save.reloaded == true and
    (.state_hash | startswith("fnv1a64:"))
  ' "$native_output_one" >/dev/null

  native_state_hash=$(jq -r '.state_hash' "$native_output_one")
  "$bridge" retail-duel status "$FM_CACHE" "$native_session" > "$native_status_output"
  jq -e --arg expected_hash "$native_state_hash" '
    .ok == true and
    .reloaded == true and
    .save.reloaded == true and
    .replay.verified == true and
    .state_hash == $expected_hash and
    .result.winner == 0
  ' "$native_status_output" >/dev/null
  echo "FM_NATIVE_LIFECYCLE_OK · 722 cards · 39 opponents · deterministic duel/reward/save/reload"

  "$bridge" retail-campaign new "$FM_CACHE" "VERIFY DUELIST" 305419896 "$campaign_save" > "$campaign_new_output"
  jq -e '
    .schema == "fmcore.retail-campaign.v1" and
    .ok == true and
    .profile_name == "VERIFY DUELIST" and
    .campaign_id == "native:provisional-trial" and
    .campaign_source_status == "provisional" and
    .campaign_parity_status == "provisional" and
    .phase == "story" and
    .revision == 0 and
    .starting_deck_source_status == "provisional" and
    (.starting_deck | length) == 40 and
    .source_bin_sha256 == "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c" and
    .payload_sha256 == "189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808" and
    .node.source_status == "provisional" and
    (.available_choices | length) > 0 and
    (.available_choices[0].edge_id | length) > 0 and
    .available_choices[0].source_status == "provisional" and
    .available_choices[0].parity_status == "provisional" and
    (.available_choices[0].provenance | length) > 0 and
    .save.reloaded == false
  ' "$campaign_new_output" >/dev/null

  "$bridge" retail-campaign autoplay "$FM_CACHE" "$campaign_save" > "$campaign_final_one"
  cp "$campaign_save" "$campaign_save_first"
  "$bridge" retail-campaign status "$FM_CACHE" "$campaign_save" > "$campaign_status_output"
  if ! cmp -s "$campaign_final_one" "$campaign_status_output"; then
    echo "Completed campaign changed after disk reload" >&2
    exit 1
  fi
  jq -e '
    .schema == "fmcore.retail-campaign.v1" and
    .ok == true and
    .profile_name == "VERIFY DUELIST" and
    .phase == "complete" and
    .completed_duels == 2 and
    (.completed_nodes | length) == 5 and
    (.rewards | length) == 2 and
    .node.kind == "complete" and
    .node.source_status == "provisional" and
    .duel == null and
    .save.reloaded == true
  ' "$campaign_final_one" >/dev/null

  "$bridge" retail-campaign new "$FM_CACHE" "VERIFY DUELIST" 305419896 "$campaign_save" >/dev/null
  "$bridge" retail-campaign autoplay "$FM_CACHE" "$campaign_save" > "$campaign_final_two"
  if ! cmp -s "$campaign_final_one" "$campaign_final_two"; then
    echo "Native campaign output diverged for an identical cache, seed, profile, and save path" >&2
    exit 1
  fi
  if ! cmp -s "$campaign_save_first" "$campaign_save"; then
    echo "Native campaign save bytes diverged for an identical deterministic lifecycle" >&2
    exit 1
  fi
  echo "FM_NATIVE_CAMPAIGN_LIFECYCLE_OK · New Game/choices · 2 campaign duels/rewards · deterministic save/Continue"
fi

if [ -f "$repo_root/app/project.godot" ]; then
  # UI lifecycle tests must never rename the user's duelist or change their
  # configured cache/seed. Each child receives an isolated settings target.
  ui_verify_dir=$(mktemp -d "${TMPDIR:-/tmp}/fm-port-ui-verify.XXXXXX")
  # TMPDIR may end in a slash, and Godot can't open user:// below a path
  # with two slashes in a row.
  ui_verify_dir=$(cd "$ui_verify_dir" && pwd -P)
  godot_bin=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
  godot_version=$("$godot_bin" --version | head -n 1)
  case "$godot_version" in
    4.6.3.*) ;;
    *) echo "Verification requires Godot 4.6.3; found $godot_version" >&2; exit 1 ;;
  esac
  # Godot keeps user:// below HOME (XDG_DATA_HOME on Linux). Every check gets
  # its own, or one that starts a Free Duel would overwrite the player's slot.
  use_home() {
    export HOME="$ui_verify_dir/$1/home" XDG_DATA_HOME="$ui_verify_dir/$1/home"
  }
  use_home editor
  FM_SETTINGS_FILE="$ui_verify_dir/editor-settings.json" \
    "$godot_bin" --headless --path "$repo_root/app" --log-file "$ui_verify_dir/editor.log" --editor --quit
  verify_godot_log "$ui_verify_dir/editor.log"
  # Each check below has its own settings, output folder and log, so the
  # headless ones run side by side. The clocks measure real time and the
  # picture comparisons use the GPU, so those run alone afterwards.
  export FMCORE_BRIDGE_BIN="$bridge" FM_IMPORT_BIN="$importer" FM_BUILD_DIR="$build_dir" FM_IMPORT_CACHE="${FM_CACHE:-}"
  export FM_HD_PACK="$ui_verify_dir/no-pack"
  jobs_limit=${FM_VERIFY_JOBS:-6}
  checks=()
  start_check() {
    local name=$1 marker=$2 frames=$3 script=$4
    shift 4
    local limit=()
    if [ "$frames" != 0 ]; then limit=(--quit-after "$frames"); fi
    while [ "$(jobs -rp | wc -l)" -ge "$jobs_limit" ]; do sleep 0.2; done
    checks+=("$name:$marker")
    mkdir -p "$ui_verify_dir/$name"
    (
      use_home "$name"
      if FM_TEST_OUTPUT_DIR="$ui_verify_dir/$name" FM_SETTINGS_FILE="$ui_verify_dir/$name-settings.json" \
        "$godot_bin" --headless --path "$repo_root/app" --log-file "$ui_verify_dir/$name.log" ${limit[@]+"${limit[@]}"} \
        --script "res://tests/$script.gd" -- "$@" > "$ui_verify_dir/$name.out" 2>&1; then
        echo "finished $name"
      else
        echo "failed $name" | tee "$ui_verify_dir/$name.failed"
      fi
    ) &
  }
  finish_checks() {
    wait
    local item name
    for item in "${checks[@]}"; do
      name=${item%%:*}
      if [ -e "$ui_verify_dir/$name.failed" ]; then
        tail -n 40 "$ui_verify_dir/$name.out" >&2
        exit 1
      fi
      verify_godot_log "$ui_verify_dir/$name.log" "${item#*:}"
      grep -Fh "${item#*:}" "$ui_verify_dir/$name.log" | head -n 1
    done
    checks=()
  }
  if [ "$only_graphical" != 1 ]; then
    start_check headless FM_NATIVE_SMOKE_OK 0 headless_smoke
    start_check cards FM_RETAIL_CARD_SMOKE_OK 0 retail_card_smoke
    start_check merge-light FM_MERGE_LIGHT_OK 0 merge_light_smoke
    start_check turning-cards FM_TURNING_CARDS_OK 0 turning_cards_smoke
    start_check carried-cards FM_CARRIED_CARDS_OK 0 carried_cards_smoke
  fi
  if [ -z "${FM_CACHE:-}" ]; then
    start_check name-entry FM_RETAIL_NAME_ENTRY_SMOKE_SKIPPED 0 retail_name_entry_smoke
    finish_checks
  else
    if [ "$only_graphical" != 1 ]; then
      start_check model FM_MONSTER_OK 600 monster_smoke
      start_check battle FM_BATTLE_OK 0 battle_smoke
      start_check frames FM_STORY_FRAMES_OK 0 story_frames_smoke
      start_check stage FM_STORY_STAGE_OK 0 story_stage_smoke
      start_check story FM_PACK_CAMPAIGN_OK 600 pack_campaign_smoke
      start_check duel FM_DUEL_RASTER_OK 600 duel_raster_smoke
      start_check rows FM_RASTER_ROWS_OK 0 raster_rows_smoke
      start_check world FM_WORLD_PAN_OK 0 world_pan_smoke
      start_check impact FM_CARD_IMPACT_OK 0 card_impact_smoke
      start_check chamber FM_CHAMBER_OK 0 chamber_smoke
      start_check magic FM_MAGIC_OK 600 magic_smoke
      start_check inventory FM_INVENTORY_OK 600 inventory_smoke
      start_check studio FM_WORKSHOP_SMOKE_OK 600 workshop_smoke
      start_check name-entry FM_RETAIL_NAME_ENTRY_SMOKE_OK 0 retail_name_entry_smoke
      start_check music FM_MUSIC_OK 0 music_smoke
      start_check autosave FM_AUTOSAVE_OK 0 autosave_smoke
      start_check camera FM_TABLE_CAMERA_OK 0 table_camera_smoke
      start_check lanes FM_LANES_OK 0 lanes_smoke
      start_check two-player FM_TWO_PLAYER_OK 0 two_player_smoke
      start_check two-pads FM_TWO_PLAYER_OK 0 two_player_smoke --pads
      start_check spoils FM_SPOILS_OK 0 spoils_smoke
      # Every screen with nothing but the events of a controller.
      for part in start menus win options; do
        start_check "controller-$part" FM_CONTROLLER_OK 0 controller_smoke "--part=$part"
      done
      start_check menu FM_MENU_OK 0 menu_smoke
      start_check opening FM_OPENING_OK 0 opening_smoke
      # Whole 2P DUELs played with the buttons of both players.
      for seed in 3 9 11; do
        start_check "versus-$seed" FM_VERSUS_OK 0 versus_smoke "--seeds=$seed"
      done
      # Two more with decks made for them: rituals, and traps that spring.
      start_check versus-rituals FM_VERSUS_OK 0 versus_smoke --aim=rituals --seeds=5 --moves=140 --life=8000
      start_check versus-traps FM_VERSUS_OK 0 versus_smoke --aim=traps --seeds=5 --moves=140 --life=8000
      # Duels against the computer, played with buttons on the same table.
      start_check solo-1 FM_SOLO_OK 0 solo_smoke --duels=12:3,30:4 --moves=40
      start_check solo-2 FM_SOLO_OK 0 solo_smoke --duels=7:4,21:9 --moves=40
      start_check solo-3 FM_SOLO_OK 0 solo_smoke --duels=1:5,38:6 --moves=40
      start_check solo-calm FM_SOLO_OK 0 solo_smoke --calm --duels=11:33 --moves=70
      finish_checks
    fi
    if [ "${FM_FULL_STORY:-0}" = 1 ] && [ "$only_graphical" != 1 ]; then
      "$build_dir/components/fmcore/fmcore_journey" "$FM_CACHE" --ending "$ui_verify_dir/earned-fixture"
      export FM_EARNED_FIXTURE="$ui_verify_dir/earned-fixture"
      start_check earned FM_EARNED_OK 600 earned_ending
      if [ "${FM_REPLAY_STORY:-0}" = 1 ]; then
        start_check route FM_EARNED_ROUTE_OK 90000 earned_route
      fi
      for route in rescue late guest farewell maze map-first drawing-first; do
        start_check "journey-$route" FM_JOURNEY_OK 2400 story_journey "--$route"
      done
      finish_checks
    fi
    if [ "${FM_GRAPHICAL_CLOCKS:-0}" = 1 ]; then
      # After an interrupted run macOS asks about reopening windows and waits
      # for an answer before the check can start.
      no_prompt=(-ApplePersistenceIgnoreState YES)
      # macOS stops drawing a window that others cover, and these checks wait
      # for pictures. The limit ends a check that never gets any.
      in_front=(--always-on-top --quit-after 60000)
      for clock_test in battle arena measured; do
        use_home "$clock_test-clock"
        FM_SETTINGS_FILE="$ui_verify_dir/$clock_test-clock.json" \
          "$godot_bin" "${in_front[@]}" --audio-driver Dummy --resolution 960x720 --path "$repo_root/app" \
          --log-file "$ui_verify_dir/$clock_test-clock.log" --script "res://tests/${clock_test}_clock.gd" -- "${no_prompt[@]}"
        verify_godot_log "$ui_verify_dir/$clock_test-clock.log" "FM_$(tr '[:lower:]' '[:upper:]' <<< "$clock_test")_CLOCK_OK"
      done
      # Remastered: the switch on the real screens, then the display lists
      # against the software frames. Both use the imported 1x pictures. The
      # limits allow for smoother filtering of textures drawn in perspective.
      use_home hd
      FM_HD_PACK="" FM_TEST_OUTPUT_DIR="$ui_verify_dir/hd" FM_SETTINGS_FILE="$ui_verify_dir/hd-settings.json" \
        "$godot_bin" "${in_front[@]}" --audio-driver Dummy --resolution 1280x960 --path "$repo_root/app" \
        --log-file "$ui_verify_dir/hd-option.log" --script res://tests/hd_option_smoke.gd -- "${no_prompt[@]}"
      verify_godot_log "$ui_verify_dir/hd-option.log" FM_HD_OPTION_OK
      for group in menus:3 moving:16 duel:10.5 combine:16 story:10.5 versus:15 arena:38; do
        use_home "hd-${group%%:*}"
        "$godot_bin" "${in_front[@]}" --audio-driver Dummy --resolution 640x480 --path "$repo_root/app" \
          --log-file "$ui_verify_dir/hd-${group%%:*}.log" --script res://tests/hd_parity.gd -- "--group=${group%%:*}" "--limit=${group#*:}" "${no_prompt[@]}"
        verify_godot_log "$ui_verify_dir/hd-${group%%:*}.log" FM_HD_PARITY_OK
      done
    fi
    use_home self-test
    FM_TEST_OUTPUT_DIR="$ui_verify_dir/self-test" FM_SETTINGS_FILE="$ui_verify_dir/self-test-settings.json" \
      "$godot_bin" --headless --path "$repo_root/app" --log-file "$ui_verify_dir/self-test.log" -- --self-test 2>&1 |
      tee "$ui_verify_dir/self-test.out"
    # The output also has what Godot reports after it closed its log: scripts
    # that load each other in a ring stay in memory.
    verify_godot_log "$ui_verify_dir/self-test.out" FM_NATIVE_SELF_TEST
    sed -n 's/^FM_NATIVE_SELF_TEST //p' "$ui_verify_dir/self-test.log" | jq -e '.ok == true' >/dev/null
  fi
  echo "UI verification evidence: $ui_verify_dir"
fi
