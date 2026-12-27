# Supported-disc format notes

These notes distinguish confirmed structures from research hypotheses. All
offsets below are byte offsets within the ISO-extracted file, not raw-BIN
offsets.

## Confirmed ISO and sector geometry

- Raw sectors are 2,352 bytes: 12-byte sync, 4-byte header, duplicated 4-byte
  Mode 2 XA subheader, then data and integrity fields.
- ISO9660 logical data begins at raw-sector offset 24. The primary volume
  descriptor is at LBA 16.
- The supported image contains 9 files. `SLUS_014.11` is at LBA 24 and
  `DATA/WA_MRG.MRG` is at LBA 10102.
- The submode Form 2 bit is `0x20`. Every sector touched by the ISO inventory
  is checked for sync, Mode 2, and identical subheader copies.
- `MASTER.XA` and `MOVIE.STR` are mixed Form 1/Form 2 extents. Exact raw-sector
  preservation is mandatory; a 2048-byte-only extraction loses part of every
  Form 2 payload.

## Confirmed USA retail tables

`SLUS_014.11`:

| Data | Offset | Shape |
| --- | ---: | --- |
| packed card stats | `0x1C4A44` | 722 little-endian `u32` |
| level/attribute | `0x1C5B33` | 722 bytes |
| card-name pointers | `0x1C6002` | 722 little-endian `u16` |
| duelist-name pointers | `0x1C6652` | 39 little-endian `u16` |
| description pointers | `0x1B0A02` | 722 little-endian `u16` |

The custom text encoding is frequency ordered, `0xFE` is newline, and `0xFF`
terminates a string. Unknown bytes are retained visibly as `[XX]` instead of
being silently discarded.

`DATA/WA_MRG.MRG`:

| Data | Offset | Shape |
| --- | ---: | --- |
| thumbnails | `0x000000` | 722 records x `0x800` |
| full art | `0x169000` | 722 records x `0x3800` |
| equipment | `0xB85000` | terminated variable records in `0x2800` |
| fusions | `0xB87800` | pointer/compressed-pair table in `0x10000` |
| duelists | `0xE9B000` | 39 records x `0x1800` |
| starchips/passwords | `0xFB9808` | 722 records x 8 bytes |

Thumbnail records store 1,280 8-bit indices at `+0x000` and a 64-color RGB555
CLUT at `+0x500`. Full-art records store 9,792 8-bit indices at `+0x000` and a
256-color RGB555 CLUT at `+0x2640`.

## Confirmed USA static presentation pages

The following `DATA/WA_MRG.MRG` offsets are complete `256x256` PS1 P4 pages.
They use row-major pixels, low nibble first, and 16-entry little-endian PS1
RGB555/STP CLUTs:

| Data | P4 page | CLUT |
| --- | ---: | ---: |
| retail font | `0xB48000` (`0x8000` bytes) | `0xB60700` (`0x20` bytes) |
| general UI/icons | `0xB50000` (`0x8000` bytes) | `0xB60880` (`0x20` bytes) |
| story panels, palette 0 | `0xF2B800` (`0x8000` bytes) | `0xF33800` (`0x20` bytes) |
| story panels, palette 1 | `0xF2B800` (`0x8000` bytes) | `0xF33820` (`0x20` bytes) |

`fm-import upgrade-ui` decodes these pages into the independently versioned
private `presentation/retail-ui-v1` cache extension.

The USA title and main-menu presentation pages are sourced from `DATA/SU.MRG`:

| Data | Indexed page | CLUT |
| --- | ---: | ---: |
| main-menu label P8 indices | `0x00000` (`0x10000` bytes) | `0x30000` (`0x200` bytes) |
| title/logo P8 indices | `0x10000` (`0x10000` bytes) | logo `0x30200`, copyright `0x30400`, Push Start `0x30600` (each `0x200` bytes) |
| hieroglyph background P4 | `0x28000` (`0x8000` bytes) | `0x30800` (`0x20` bytes) |

The P8 indices are stored as two sequential `128x256` columns. Reassembling
the left and right 128-byte rows produces the exact row-major `256x256` VRAM
page. A GPU-frame trace additionally proves the title screen's `320x240`
rectangles, UVs, CLUT coordinates, draw order, subtractive lower-screen
gradient, and one prompt-pulse modulation step. Other static offsets still do
not by themselves establish screen layout or runtime behavior. In particular,
the source-exact menu atlas does not prove menu crops, destination rectangles,
dimming, draw order, animation, or sound timing. See
[`RETAIL_UI_CACHE_CONTRACT.md`](RETAIL_UI_CACHE_CONTRACT.md).

## Deliberately unresolved

- Ritual recipes, terrain affinity tables, spell/trap runtime effects, rank
  calculation, and the original AI strategy are executable/runtime behaviors;
  the decoded card type and duelist distributions do not prove those systems.
- `MODEL.MRG`: archive/index, model primitives, texture binding, animation,
  and embedded audio require CD-read/RAM/GPU correlation before a native
  decoder can be claimed.
- `SU.MRG`: title-screen pages/CLUTs and the static main-menu label atlas are
  proven, but the menu's runtime layout plus the file's wider scene/script
  relationship and any runtime overlay payloads remain unproven.
- `SD_SE.DAT`: container boundaries and sound-effect metadata remain unproven.
- Story/campaign state and save format: the importer does not infer these from
  static byte patterns.
- Runtime overlays and animation: a static match is not enough; trace records
  must connect CD LBA/range, destination RAM address, overlay entry point, GPU
  upload, and observed scene/action.

Recommended trace records are JSON Lines containing disc hash, executable
hash, emulator/tool version, scene, triggering input, CD LBA and sector count,
RAM destination/range, call-site PC, GPU upload coordinates/format, and a hash
of the captured raw bytes. PCSX-Redux traces and Ghidra labels should use the
same stable record IDs so a claim can be reproduced without checking disc data
into the repository.
