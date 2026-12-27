# Native retail content contract

`catalog/native_content.json` is the only importer document Native Mode needs
to discover the normalized retail registry. Its schema identifier is
`fm.native-content.v1`. The document is deterministic: it contains no absolute
paths, timestamps, host names, or platform-specific values.
The machine-readable JSON Schema is
[`schemas/native-content.schema.json`](../../../schemas/native-content.schema.json).

The importer remains the integrity authority. `fm-import import` creates the
contract, `fm-import upgrade-native` safely adds it to a verified legacy cache,
and `fm-import verify` reproduces every byte from the selected source CUE/BIN
before accepting it.

## Top-level fields

| Field | Contract |
| --- | --- |
| `schema` | Exact string `fm.native-content.v1`. |
| `contract_version` | Integral `1`. |
| `cache_version` | Integral importer cache version. |
| `profile` | Exact supported decode profile, currently `usa-slus-01411-v1`. |
| `source` | Disc serial, CUE/BIN filenames and SHA-256 values, BIN byte and sector counts, and track mode. Filenames are provenance only; runtime paths come from the selected cache root. |
| `normalized_payload_sha256` | SHA-256 of the exact compact JSON emitted by `native_payload_json()`, which is embedded unchanged as `content`. |
| `counts` | Locked record and per-pool cardinalities. All values are integral. |
| `weight_semantics` | Dense table integer type, retail card-ID order, and required table total. |
| `cache_files` | Cache-relative path and SHA-256 for each supporting manifest/catalog. |
| `content` | Complete normalized card, duelist, fusion, and equipment payload. |
| `decode_status` | Explicit lists of available and not-yet-decoded domains. |

The locked USA payload fingerprint is:

```text
189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808
```

Changing field names, order, normalized identifiers, or payload encoding
requires a new contract schema. Formatting outside `content` does not change
the gameplay fingerprint, although it does change the complete file SHA-256
reported by the CLI.

## Cards

`content.cards` contains exactly 722 objects ordered by numeric retail ID.

```json
{
  "id": "retail:0001",
  "retail_id": 1,
  "name": "...",
  "description": "...",
  "attack": 0,
  "defense": 0,
  "guardian_star_1": {"id": 0, "name": "none"},
  "guardian_star_2": {"id": 0, "name": "none"},
  "type": {"id": 0, "name": "dragon"},
  "level": 0,
  "attribute": {"id": 0, "name": "light"},
  "starchip_cost": 0,
  "password": null,
  "images": {
    "thumbnail": "images/thumbnails/0001.png",
    "full": "images/full/0001.png"
  }
}
```

All identifiers used for logic are lower-case ASCII. `name` and `description`
preserve decoded retail display text. `password` is either the exact eight-digit
BCD string or `null`. Artwork paths are relative to the cache root; their
individual hashes and exact dimensions are in `assets_manifest.json`, whose
own hash is bound by `cache_files.assets_manifest`.

## Duelists and weighted pools

`content.duelists` contains exactly 39 objects ordered by numeric retail ID.

```json
{
  "id": "retail:duelist:01",
  "retail_id": 1,
  "name": "...",
  "deck_weights": [0],
  "drop_pools": {
    "sa_pow": [0],
    "bcd_pow": [0],
    "sa_tec": [0]
  }
}
```

The abbreviated arrays above show shape only. Every real array has exactly 722
unsigned integral entries corresponding positionally to `retail:0001` through
`retail:0722`; every complete table totals 2,048. The arrays preserve the
retail distributions losslessly. RNG calls, duplicate-card constraints, rank
calculation, and AI decision code belong to the native gameplay engine and are
not inferred by the importer.

## Fusions and equipment

`content.fusion_rules` contains 25,131 ordered entries. Rule IDs are stable
ordinals `retail:fusion:00001` through `retail:fusion:25131`; material and
result fields are stable card IDs.

`content.equipment_rules` contains 34 entries. Each ID is derived from the
equip card (`retail:equip:NNNN`), `equip_card` is the corresponding card ID,
and `compatible_monsters` contains retail card IDs in decoded table order.

## Integrity procedure

Native Mode should:

1. Require the exact schema and supported profile.
2. Bind the loaded content registry, save, and replay to
   `normalized_payload_sha256`.
3. Resolve every asset path beneath the selected cache root and reject path
   traversal or absolute paths.
4. Require all locked counts and weight cardinalities before starting play.
5. Treat `fm-import verify` as the source-to-cache authority whenever the
   contract or supporting cache files fail validation.

The source CUE/BIN and extracted cache are private user data. This JSON and its
referenced assets must never be copied into the source tree or release package.
