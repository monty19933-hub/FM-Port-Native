#!/usr/bin/env bash
set -euo pipefail

# Use isolated sessions; never read from or write to the player's save slots.
bridge=${1:?expected fmcore-bridge path}
cache=${2:?expected path to private retail cache}
test_root=$(mktemp -d "${TMPDIR:-/tmp}/fm-roster.XXXXXXXX")
echo "Roster evidence: $test_root"
actions=0
for number in {1..39}; do
  printf -v id 'retail:duelist:%02d' "$number"
  session="$test_root/$number.fmduel"
  played=$("$bridge" retail-duel autoplay "$cache" "$id" 305419896 "$session")
  hash=$(jq -er --arg id "$id" '
    select(.ok and .opponent_id==$id and .save.reloaded and .replay.verified and
      .result.rank!="" and .replay.actions>0 and .replay.checkpoints==.replay.actions+1)
    | .state_hash' <<< "$played")
  count=$(jq -er '.replay.actions' <<< "$played")
  actions=$((actions+count))
  "$bridge" retail-duel status "$cache" "$session" |
    jq -e --arg hash "$hash" --arg id "$id" '
      .ok and .opponent_id==$id and .replay.verified and .save.reloaded and .state_hash==$hash' >/dev/null
done
echo "FM_ROSTER_OK 39 opponents $actions actions"
