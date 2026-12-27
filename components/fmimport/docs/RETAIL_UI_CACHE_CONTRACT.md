# Private retail UI cache contract v1

`presentation/retail-ui-v1` is an independently versioned, optional extension
to the private cache. It contains only deterministic decodes from the user's
supported USA disc. It does not change `cache_version: 1`, any legacy cache
file, `catalog/native_content.json`, or its normalized gameplay payload hash.

The extension is created and checked with:

```sh
fm-import upgrade-ui game.cue --cache /absolute/private/path/retail-cache-v1
fm-import verify-ui game.cue --cache /absolute/private/path/retail-cache-v1
```

Both commands first perform the complete legacy `fm-import verify`. The upgrade
then stages the extension beside its destination and atomically renames it into
place. A repeated upgrade is idempotent. The exact earlier four-page extension
and the exact eight-page v0.5 extension are recognized byte-for-byte and
promoted with a whole-directory swap; no other pre-existing form is accepted.
If any manifest, PNG, or layout differs from a fresh source decode/contract,
the importer refuses to replace it.

The current extension contains 11 files: one manifest, nine decoded PNG assets,
and one exact title layout. The main-menu atlas is a proven static source page;
it does not add a menu screen layout.

## Files

```text
presentation/retail-ui-v1/
  manifest.json
  pages/
    story-panel-palette-0.png
    story-panel-palette-1.png
    retail-font.png
    general-ui-icons.png
    title-background.png
    title-logo.png
    title-copyright.png
    title-push-start.png
    main-menu-labels.png
  layouts/
    title-screen.json
```

`manifest.json` uses schema `fm.retail-ui-cache.v1`. Paths are relative to the
manifest directory. Every asset records its verified source cache file,
indexed format, source storage layout, page and CLUT offsets, lengths and
hashes, decoded row-major index hash, all raw RGB555/STP palette words, output
dimensions, and PNG SHA-256. Sources are the already verified
`files/DATA/WA_MRG.MRG` and `files/DATA/SU.MRG`; no raw game data is added to
source control.

`layouts/title-screen.json` uses schema `fm.retail-screen-layout.v1` and is
independently SHA-256 locked by the main manifest. It contains only trace facts
and asset references, not screenshot pixels.

## Proven static sources

Offsets are byte offsets within the named ISO logical projection from the
locked USA image. Unqualified rows below use `DATA/WA_MRG.MRG`; title rows use
`DATA/SU.MRG`.

| Asset | Indexed page offset/length | RGB555 CLUT offset/length | PNG SHA-256 |
| --- | --- | --- | --- |
| story panel, palette 0 | `0xF2B800` / `0x8000` | `0xF33800` / `0x20` | `494039aa68c05760ea0fbfc4ff822fd7b842a3354b0b5854e0e2e4399cd85377` |
| story panel, palette 1 | `0xF2B800` / `0x8000` | `0xF33820` / `0x20` | `91867ee1fb01bdc5b9622a74f55daf4aae9eec8b063d542b58e2803ddd743521` |
| retail font | `0xB48000` / `0x8000` | `0xB60700` / `0x20` | `e4c9fe7d1bc1ad99466f559d2526d22c54f0bd6d7c94fb733c4e96ebee6d4366` |
| general UI/icons | `0xB50000` / `0x8000` | `0xB60880` / `0x20` | `2bf7ddf2ff768917acd5d6676e0d190c1c932b98c123bdd5e366913f3175d168` |
| title background | `SU.MRG` `0x28000` / `0x8000` | `0x30800` / `0x20` | `dd578d7f6e46427667259519323a32b7e26fb3c2f3983a0be844078d18572e76` |
| title/logo | `SU.MRG` `0x10000` / `0x10000` P8 | `0x30200` / `0x200` | `998f2a6b5a2e31df4270c51675adbf916441b26b2c3e18b03fb1d8b92c400ab4` |
| title/copyright | same P8 indices | `0x30400` / `0x200` | `cae596381b1ff423d17ac2284801ca0f0c040d7c0d455a5cb6263c569885b419` |
| title/Push Start | same P8 indices | `0x30600` / `0x200` | `a75bb72dea78615a15ecbd825213079a9dfff2af7fb123a721eb63f0e0c1896d` |
| main-menu labels | `SU.MRG` `0x00000` / `0x10000` P8 | `0x30000` / `0x200` | `4656ec5483e9c90abace40c4471b85bae792d3efd0706923eeab946df0c97cb2` |

Each output page is `256x256`. P4 pages are row-major with the low nibble as the
left/even pixel and the high nibble as the right/odd pixel, using 16-entry
palettes. Title and menu P8 assets use the reassembly below and 256-entry
palettes. All palettes are little-endian PS1 RGB555/STP words. PNG conversion expands
five-bit color channels to eight bits, maps raw `0x0000` to transparent, and
keeps all other entries opaque. Because a page alone does not specify the GPU
primitive's semi-transparency mode, the STP bit is retained in the manifest but
is not invented as a PNG blend value.

Each P8 source stores two sequential `128x256` columns. For each output
scanline, the importer takes 128 bytes from the first column then 128 bytes from
the second. The title raw source page hash is
`4892af20d7540117cbf378da2460970c3b7985def6c4e8d88eff453934aee42e`;
its reassembled row-major index hash is
`4a4cfad1edcb9206b4c22a5b98c7a70f777c3cbbfde44f1a6395989dc878f411`.
The menu raw source page hash is
`8ff6800b0847f7c8929abef97b3255bcfaf11c1494bcc8bfd11115ce16a1c5c4`;
its reassembled index hash is
`c76f51359977c7cad847ff3c954ad855d71e352826e95bd910fe89796f6c736f`,
and its CLUT SHA-256 is
`a830c7dd2ec7a1e157ef28eb5a95313724c167504347865269a29326cdc1a2c5`.

For the locked source, the complete deterministic manifest SHA-256 is
`f0a179f361ea1c4e17e3927ea1cbfd972c31a3aa45865ca3aac17aad8d3e8efe`.

## Exact USA title-screen layout

The layout contract renders at the native `320x240` viewport in this GPU order:

1. Five P4 background rectangles from `title-background-page`.
2. A GP0 `0x3A`, ABR-2 subtractive vertical gradient over the full viewport.
3. Seven logo, three copyright, and three Push Start P8 rectangles from the
   three palette-specific title decodes.

The layout stores every destination rectangle and UV, page/CLUT VRAM
coordinate, modulation color, GP0 command/draw mode, packet evidence offset,
and both physical framebuffer positions. Its SHA-256 is
`a56ba1375dfe233124a0696a7a315e51a488008e4fe0ba0631f84d102b8dfc69`.
Two consecutive traced frames prove the Push Start modulation changes from
`0x505050` to `0x4E4E4E`; they do not yet prove the complete pulse curve or
timing.

## Source-exact USA main-menu atlas

`main-menu-label-page` contains the selected and unselected retail label
artwork used by the vanilla menu and related native screens. Static packed
pixels, P8 two-column storage, the 256-entry RGB555/STP CLUT, decoded indices,
and output PNG are verified against the locked `SU.MRG` source.

The importer deliberately emits no `layouts/main-menu.json`. The atlas does
not prove the runtime sprite crops, destination rectangles, title dimming,
draw order, CLUT/state sequence, animation, input cadence, or sound timing.
Those remain observed or provisional until a controlled retail GPU/audio trace
promotes them.

## Exactness boundary

The page bytes, palette bytes, storage layout, colors, alpha rule, PNG bytes,
and source provenance above are verified facts. The title screen additionally
has trace-proven rectangles, UVs, screen coordinates, CLUT selection, draw
order, and GPU blend state. Those claims apply only to the title layout. The
story, font, general-icon, and main-menu pages remain static assets until their
own screen layouts are traced, and the complete title pulse/input/transition
timing is not claimed.

The JSON shapes are defined by `schemas/retail-ui-cache.schema.json` and
`schemas/retail-screen-layout.schema.json`. Retail pages and generated PNGs
remain private user data and must never be packaged with the project.
