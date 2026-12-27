# Native content verification record

Date: 2026-07-18  
Importer: `fm-import 0.2.0 cache-v1 native-content-v1`  
Supported profile: `usa-slus-01411-v1`

## Source immutability

The supplied source was hashed immediately before and after the native-cache
migration and again after full verification. Values did not change.

| Source | SHA-256 before | SHA-256 after |
| --- | --- | --- |
| BIN | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| CUE | `72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda` | `72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda` |

## Native contract

The existing private version-1 cache was migrated with `upgrade-native`. The
command verified the complete legacy cache first, then atomically added only
`catalog/native_content.json`; it did not rebuild the extracted disc. Running
the migration again was idempotent and left all three hashes below unchanged.

| Item | Verified value |
| --- | --- |
| Schema | `fm.native-content.v1` |
| File size | `3,303,522` bytes |
| Complete file SHA-256 | `bb7150bcac85ab685c076dd4a8100f1913ffb2c13244f451879954e69f02ef53` |
| Normalized gameplay payload SHA-256 | `189ac80f314998beebda402838476fa02806be6b88b7d50cf124bb7454380808` |
| Cards | `722` |
| Duelists | `39` |
| Fusion rules | `25,131` |
| Equipment rules | `34` |
| Duelist deck tables | `39 x 722`, every table totals `2,048` |
| Duelist drop tables | `39 x 3 x 722`, every table totals `2,048` |
| Thumbnail paths | `722` |
| Full-art paths | `722` |

`fm-import verify` reported `verified_files: 19` and
`verified_assets: 1444`. The 19-file total is 9 ISO logical projections, 2
preserved raw extents, and 8 deterministic JSON manifests/catalogs including
the native contract.

The Blue-Eyes acceptance record remained `retail:0001`, 3000 ATK, 2500 DEF,
level 8, Light, password `89631139`, starchip cost `999999`, with cache-relative
thumbnail and full-art paths. The first duelist remained
`retail:duelist:01` / Simon Muran with four complete 722-entry distributions.

## Automated tests

- Release exact-disc suite: 2/2 passed; the supported-disc integration case
  completed in 21.64 seconds.
- Address/undefined-behavior sanitizer exact-disc suite: 2/2 passed; the
  supported-disc integration case completed in 564.60 seconds.
- The integration test imports to a temporary private cache, removes only the
  native contract to create a legacy fixture, migrates it, proves representative
  manifest/WA_MRG/art hashes unchanged, then performs the full verify pass.
- The exact live contract passed the public Draft 2020-12 JSON Schema plus
  independent cardinality, pool-length, pool-total, source-hash, and payload-hash
  assertions.

## Deliberately unavailable

The importer does not claim to provide ritual recipes or runtime card-effect
behavior, duelist AI strategy or duel scripting, campaign/story state, retail
save serialization, `MODEL.MRG` native models/animation, semantic maps for
`SU.MRG` or `SD_SE.DAT`, runtime overlays, or presentation timelines. These
remain reverse-engineering inputs for native gameplay and presentation work.
