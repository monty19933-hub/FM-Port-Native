# Native campaign contract v1

This is the deterministic native campaign process boundary between Godot and
`fmcore`. It launches no emulator and reads no PS1 BIOS. The current default is
an engineering trial that proves New Game, progression, two complete duels,
rewards, failure/retry, completion, save, quit, and continue.

It is deliberately **not** presented as the retail Forbidden Memories story.
Every campaign, node, and edge returned by the default bridge is
`provisional`, and its provenance says which original-game behavior remains
unasserted.

## Commands

```text
fmcore-bridge retail-campaign new <cache> <profile-name> <decimal-seed> <save-file> [cards-per-win]
fmcore-bridge retail-campaign status <cache> <save-file>
fmcore-bridge retail-campaign choose <cache> <save-file> <choice-id>
fmcore-bridge retail-campaign action <cache> <save-file> <action-id>
fmcore-bridge retail-campaign autoplay <cache> <save-file>
```

`cards-per-win` is 1 to 15, by default 1. It is stored as the flag `drops`,
applies to every later duel of the save and cannot be changed. Saves without
the flag continue with one card.

All successful commands emit one `fmcore.retail-campaign.v1` JSON object and
return zero. Errors emit the same schema with `ok:false` and return nonzero.
The save must remain outside the immutable private cache.

`new` creates and atomically saves a profile. `status` verifies and returns a
saved profile. `choose` accepts only an ID from `available_choices`. `action`
accepts only an ID from the embedded duel's `legal_actions`. `autoplay` is a
deterministic test/QA path that chooses the first unlocked route and completes
duels through `fmcore`; it is not a presentation feature or retail AI claim.

## Result shape

Stable top-level fields are:

```json
{
  "schema": "fmcore.retail-campaign.v1",
  "ok": true,
  "engine_version": "0.3.0",
  "profile_name": "Native Profile",
  "campaign_id": "native:provisional-trial",
  "campaign_name": "Native Campaign Trial",
  "campaign_hash": "fnv1a64:...",
  "campaign_source_status": "provisional",
  "campaign_parity_status": "provisional",
  "campaign_provenance": "...",
  "seed": 305419896,
  "seed_provenance": "...",
  "phase": "story",
  "revision": 0,
  "chapter": 0,
  "index": 0,
  "completed_duels": 0,
  "completed_nodes": [],
  "rewards": [],
  "starting_deck": [],
  "starting_deck_source_status": "provisional",
  "starting_deck_provenance": "...",
  "source_bin_sha256": "...",
  "payload_sha256": "...",
  "content_hash": "fnv1a64:...",
  "node": {},
  "available_choices": [],
  "transition": null,
  "events": [],
  "opponent_actions": [],
  "last_duel_result": null,
  "duel": null,
  "save": {"path": "/outside/cache/profile.fmsave", "reloaded": true}
}
```

`phase` is `story`, `duel`, `reward`, `complete`, or `failed`. A node contains
its ID, title, location, presentation-only summary, kind, source/parity status,
provenance, chapter/index, and opponent ID/name. A choice contains its stable
ID, label, target, opponent, `unlocked`, and structured `blocked_reasons`.

Each choice also contains `edge_id`, `source_status`, `parity_status`, and
`provenance` for the exact edge being offered. The selected
`CampaignTransition` repeats those fields. Evidence never inherits from the
target node: promoting a node to traced or retail-verified cannot promote an
untraced way of reaching it. Retry and duel-to-reward/failed transitions use
stable `system:` edge IDs with their own nonempty provisional provenance.

While `phase` is `duel`, `duel` is the complete
`fmcore.retail-duel.v1` result documented in `RETAIL_BRIDGE_V1.md`. Godot may
animate its ordered events, but animation timing cannot mutate campaign or duel
state. Resolving a win changes the phase to `reward`; the reward cards are then
part of the content-locked campaign save. A loss changes the phase to `failed`
and exposes a deterministic `retry` choice.

## Data-driven graph and evidence

The C++ API models a `CampaignDefinition` as namespaced nodes of kind `Story`,
`Duel`, or `Complete`. Each transition may require any combination of:

- a completed node;
- a minimum total win count;
- ownership of a reward card;
- a named integer flag at or above a threshold.

Each declared node-to-node transition must have exactly one
`CampaignEdgeEvidence` record containing a stable namespaced edge ID, explicit
from/to nodes, source status, and nonempty provenance. Definitions are
validated for IDs, targets, opponents, reward references, evidence coverage,
evidence uniqueness, and a completion node. `compute_campaign_hash()` covers
all gameplay and evidence fields. Saves lock that hash, so changed graph or
evidence data blocks continue without overwriting the profile.

## New Game deck provenance

The retail New Game deck research describes seven fragment categories with
sizes `16,16,4,1,1,1,1`, separate 2,048-entry pools, the ANSI-C LCG, rejection
of a fourth duplicate within a fragment, and additional RNG advancement based
on accepted card IDs. The actual pool tables are not yet present in the private
cache, so the bridge cannot honestly reproduce that deck today.

`CampaignCreateOptions::new_game_deck` is the future importer boundary for an
extracted and validated 40-card deck. It carries source status and provenance
into the save and JSON. When no deck is supplied, the bridge uses a temporary
monster-only weighted template and labels it `provisional`; it never calls that
fallback the retail algorithm. The user-supplied decimal seed drives this
native scaffold and is not asserted to equal the retail boot/New Game seed.

## Save and replay locks

`FMCORE_CAMPAIGN 1` stores the profile, campaign ID/hash, source BIN hash,
normalized payload hash, content-pack hash, seed/deck provenance, 40-card
starting deck, phase/revision, completed nodes, rewards, flags, duel-attempt
counters, last result, and any active `FMCORE_FREE_DUEL 1` session.

Loading validates all locks and graph references. An embedded duel is rebuilt
from its replay and every checkpoint is verified. Its opponent, result, phase,
and player starting deck must agree with the campaign node. Malformed or
changed data fails closed and the bridge does not overwrite the save.

## Current default route

`native:provisional-trial` is a five-node linear engineering route:

```text
introduction -> duel one -> checkpoint -> duel two -> completion
```

It uses the first two opponents in the exact imported cache only to exercise
the native lifecycle. Its names, locations, summaries, sequence, and edge
evidence are not claims about the original campaign. Retail nodes or edges
should be promoted only after CD-read/RAM tracing and oracle-backed differential
tests establish story order, conditions, seeds, saves, and dialogue provenance.
