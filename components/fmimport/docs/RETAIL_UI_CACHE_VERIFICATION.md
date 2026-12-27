# Retail UI cache verification record

Date: 2026-07-19  
Importer: `fm-import 0.5.0 cache-v1 native-content-v1 retail-ui-v1`  
Supported profile: `usa-slus-01411-retail-ui-v1`

## Live private-cache upgrade

`fm-import upgrade-ui` was run against the supplied supported disc and existing
private cache. The command completed with the unchanged base result of 19
verified files and 1,444 verified card images, then reported 11 retail-UI files
and 9 retail-UI assets. The generated extension manifest is
`presentation/retail-ui-v1/manifest.json`.
This was a live promotion of the byte-exact earlier 10-file/8-asset extension;
the importer verified that prior contract before swapping in the staged
current directory. The four-page predecessor remains a separately
authenticated migration input.

| Item | SHA-256 |
| --- | --- |
| source BIN | `6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c` |
| source CUE | `72467fb3a7ea6053a1925e33b7be716a95f4e99ebb7c66a767b1a551d8bd3dda` |
| base `WA_MRG.MRG` projection | `2026d85d3f224e04afc74e6fde70938195048883192fe845ffcadb8b286cc3f4` |
| base `SU.MRG` projection | `c34d1eef2445e15ed40d20ad325c9907c55123d03f35b8693e7031966ef52e51` |
| native gameplay contract | `bb7150bcac85ab685c076dd4a8100f1913ffb2c13244f451879954e69f02ef53` |
| retail UI manifest | `f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe` |
| story panel, palette 0 | `494039aa68c05760ea0fbfc4ff822fd7b842a3354b0b5854e0e2e4399cd85377` |
| story panel, palette 1 | `91867ee1fb01bdc5b9622a74f55daf4aae9eec8b063d542b58e2803ddd743521` |
| retail font | `e4c9fe7d1bc1ad99466f559d2526d22c54f0bd6d7c94fb733c4e96ebee6d4366` |
| general UI/icons | `2bf7ddf2ff768917acd5d6676e0d190c1c932b98c123bdd5e366913f3175d168` |
| title background | `dd578d7f6e46427667259519323a32b7e26fb3c2f3983a0be844078d18572e76` |
| title/logo | `998f2a6b5a2e31df4270c51675adbf916441b26b2c3e18b03fb1d8b92c400ab4` |
| title/copyright | `cae596381b1ff423d17ac2284801ca0f0c040d7c0d455a5cb6263c569885b419` |
| title/Push Start | `a75bb72dea78615a15ecbd825213079a9dfff2af7fb123a721eb63f0e0c1896d` |
| main-menu labels | `4656ec5483e9c90abace40c4471b85bae792d3efd0706923eeab946df0c97cb2` |
| exact title layout | `a56ba1375dfe233124a0696a7a315e51a488008e4fe0ba0631f84d102b8dfc69` |

The menu page is locked to `SU.MRG` offset `0x00000000`, length `0x10000`,
with raw page SHA-256
`8ff6800b0847f7c8929abef97b3255bcfaf11c1494bcc8bfd11115ce16a1c5c4`.
Its reassembled row-major index SHA-256 is
`c76f51359977c7cad847ff3c954ad855d71e352826e95bd910fe89796f6c736f`.
The 256-entry CLUT at `0x00030000`, length `0x200`, has SHA-256
`a830c7dd2ec7a1e157ef28eb5a95313724c167504347865269a29326cdc1a2c5`.

The source BIN/CUE hashes and representative base-cache/native hashes match
their pre-upgrade values. No source image, extracted ISO projection, card
image, catalog, or normalized gameplay payload was replaced.

## Automated proof

The release C++20 unit test and opt-in exact-disc integration test passed and
exercised:

- a fresh private-cache import and existing native-contract migration;
- unchanged legacy `verify` counts and native payload fingerprint;
- atomic creation of all nine deterministic retail-UI PNGs, the exact title
  layout, and the manifest;
- locked hashes for every PNG and the complete manifest;
- representative base-cache and native-contract byte preservation;
- a second idempotent `upgrade_retail_ui` call;
- rejection of a deliberately corrupted temporary PNG without overwriting it;
  and
- independent `verify_retail_ui` validation after exact fixture restoration.

The generated pages were also visually inspected at their original `256x256`
resolution. The retail font atlas, UI/icon atlas, both story-panel palette
variants, hieroglyph background, title/logo, copyright, Push Start, and
main-menu label decodes are coherent source pages; no screenshot pixels or
externally sourced art are present. The title layout JSON contains trace facts
only. No main-menu layout is emitted or accepted as exact.

## Remaining runtime gate

The title screen has trace-backed rectangles, UVs, coordinates, draw order,
GPU blend state, CLUT selection, and one observed pulse step. Complete pulse,
transition, and input timing remain open. A private exact-disc software-renderer
capture at settled menu state corroborates the vanilla five-action topology,
initial `NEW GAME` selection, and broad placement; its SHA-256 is
`3c11bfe6fa29eb007f87ec2df3c9d3394df5ab76616903e3e66224fda3225c98`.
The image is not committed or packaged and is not a GPU dump. Menu UVs,
destinations, dimming, draw order, selection animation, and sound timing remain
observed or provisional. Other static pages likewise require their own
CD/RAM/GPU evidence before receiving a screen-level parity claim.

The current native observation profile uses the screenshot-correlated menu
destinations `(110,34,98,32)`, `(132,66,56,32)`, `(132,98,56,32)`,
`(132,130,56,32)`, and `(120,162,80,32)`. It fits the traced title composition
to the screenshot-observed `(10,8,300,224)` active rectangle, uses an observed
piecewise fade from alpha `0.55` through `0.70` to black by title Y `163`, and
draws copyright afterward at `0.30` modulation. The outer framebuffer clears
to exact black. It switches
selected/unselected layers rather than darkening whole selected labels.
Unselected states combine a generic dark frame with the exact gray `LOAD` and
`TRADE` strips or green-glyph grayscale masks for `2P DUEL` and `OPTION`.
These values describe the native reconstruction only; the importer still emits
no exact menu layout.
