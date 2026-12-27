# Private retail UI v2: name entry

This is an additive `presentation/retail-ui-v2` extension. The existing v1
manifest and gameplay payload are unchanged. Fresh imports generate both UI
extensions; existing installations use `upgrade-ui-v2`. `verify-ui-v2` checks
the complete base cache, exact v1 dependency, and v2. A pre-existing unexpected
v2 extension is rejected without replacing it.

The deterministic v2 manifest SHA-256 is
`41645f368f7682cbd903d386ea17600811fd1060d5c1db4b08487a96a831d6b7`.
It contains four `256x256` PNGs and one manifest. Every page/CLUT match below
was found in the exact supported USA disc's `DATA/WA_MRG.MRG` projection and
verified against initial VRAM from a captured name-entry GPU command stream.

| Asset ID | Page offset / bytes | Palette offset / bytes | GPU page / CLUT |
| --- | --- | --- | --- |
| `name-entry-background-left` | `0xF6F800` / `0x10000`, P8 two columns | `0xF8FE00` / `0x200` | `0x294` / `0x3CD0` |
| `name-entry-background-right` | `0xF7F800` / `0x10000`, P8 two columns | `0xF8FE00` / `0x200` | `0x296` / `0x3CD0` |
| `name-entry-cursor` | `0xF87800` / `0x8000`, P4 | `0xF8F800` / `0x20` | `0x217` / `0x3C10` |
| `retail-font-orange` | `0xB48000` / `0x8000`, P4 | `0xB610A0` / `0x20` | `0x20A` / `0x3B68` |

The two background pages overlap each other by one `128x256` column. The
right page's second column overlaps the cursor P4 page; the background samples
only the right page's first 64 pixel columns. The complete pages are retained
so the imported data describes the original texture-addressing behavior.

The font's top 232 rows match the existing source font exactly. The captured
VRAM differs lower down because runtime palette uploads occupy rows 232-238
and 248-254. Name-entry glyph and command rectangles lie above those rows.
The white font palette at VRAM `(640,232)` matches the already imported
`0xB60700` palette; the orange command palette is a new variant.

The background is drawn with RGB `404040` modulation. The cursor uses GP0
`0x66`, ABR0: every nonzero cursor palette entry has STP set and is rendered
with half foreground plus half background. The PNG retains nonzero texels as
opaque and stores raw palette values in its manifest; the renderer must apply
the recorded draw-command behavior. The orange font sprites use opaque GP0
`0x64`, despite their palette entries also having STP set.

Private evidence fingerprints:

- Raw GPU dump: `e47c55143a7c5a6f88f34f73dcf180b118d2c3fb78ef477b65e1cc59425779e9`.
- Compressed GPU dump: `23f89507943649fac8b3c01d0c9c671397dda47edb41306f072e8cebda3f8ab8`.
- Corresponding high-resolution oracle screenshot: `d288f2624047c3a99914f01b99f42966b1cfcf83e76cdc49337b8ad634ea2c56`.

No trace, screenshot, palette byte array, or extracted PNG is distributed in
the repository. The manifest records evidence and source offsets, while all
decoded data remains in the user's private cache. These page/CLUT matches do
not assert name-entry timing, sound, the original name-dependent starting
deck, or campaign parity.
