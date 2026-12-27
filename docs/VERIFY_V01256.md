# 0.12.56 — Remastered graphics, autosaves and battle surfaces

Includes [0.12.55 pacing](VERIFY_V01255.md), [0.12.54 return
corrections](VERIFY_V01254.md) and [0.12.53 effects](VERIFY_V01253.md).
Battle comparisons use the supplied USA image and an offline software
renderer with the [firmware limitation](NATIVE_V011.md). They are
reference comparisons, not PlayStation hardware validation. No rules,
save format, camera or cue schedule changed.

## Battle comparison

Six pairs were recorded again from one scripted attack, field by field.
The generator is stepped back three draws at the button press for all
but 558/119; the random camera then agrees with the older recordings.
Sample every 16 ticks of the return, 320×240 RGB555, and keep the
closest of display fields 2t+5 to 2t+8, since a held draw depends on
the exact field of the press. Both builds were scored the same way.

| Pair | Frames | .55 differing pixels | .56 differing pixels |
| --- | ---: | ---: | ---: |
| 072/366 | 17 | 45,324 | 3,136 |
| 072/017 | 9 | 9,092 | 847 |
| 072/058 | 11 | 10,910 | 1,201 |
| 558/119 | 24 | 32,203 | 271 |
| 558/009 | 20 | 34,211 | 4,759 |
| 558/374 | 27 | 91,681 | 88,378 |
| Total | 108 | 223,421 | 98,592 |

These totals cannot be compared with the 143-frame table in .54, which
used other recordings and also covered 494 and 719. In 558/374, ticks 784
and 816 make up 82,733 of the remainder. The earlier recording repeated
an image at both, and the build follows it; the new recording does not
repeat them. The image drawn at tick 784 differs in 387 pixels from the
field that shows it. The table is a sample of the return, not a fidelity
percentage.

## What changed in 3D

- Model faces marked two-sided (bit 0x100000) keep their back side. The
  0x1000000 bit tests each half of a quad separately.
- Arena light on the models is quantized to steps of 16 before shading.
- A spell's own backdrop is drawn before both shadows, and the shadow
  mask ignores the texture marker bit.
- 119 fades its target out during the spell, with no shadow while gone.
- 017 is struck twice more while 072 is still falling.
- Shaded spell lines are dithered like every other shaded primitive.
- 009's refraction reads the picture through the GPU's 32×32 texture
  cache, four texels at a time. Drawing over the source does not refresh
  it. Rows run from the interpolation vertex down, then up. The two
  framebuffer labels in the recorded packets were reversed. Frames in the
  first buffer read the previous picture at their right edge.

The refraction rule was scored on every tick from 408 to 545 of the
558/009 return: 33,148 differing pixels over 138 frames, median 172. In
the opening beam, every fifth tick from 1031 to 1196, 124,425 became
5,584. Recordings of 148, 212, 551 and 611 with the same effect agree
with the reversed labels. 558 vs 002 follows the same sequence with a
different random camera offset until tick 512.

The monster test compares 1,336,960 pixels of original rows across 32
frames. Fingerprints of other native frames were updated only after the
new image was measured to be closer to the recording.

## Battle speed

558 vs 009 took 88 seconds in 0.12.55 on an M5 Max, against 58.2 on the
original's clock. Every frame was shown, but the eight drawing threads
could not keep up, so the battle slowed down and once stopped for more
than a second. The rasterizer tested every pixel of each triangle's
bounding box, and read constant lists shared by all threads for every
pixel. It now walks each row of a triangle once and keeps its tables
local. The threads went from 18.7 to about 85 frames per second.

The new loops give the same pixels. `raster_rows_smoke` draws 3,000
random faces of every kind and compares them with a digest taken from
the old rasterizer; 6,000 were compared directly while changing it. The
0.12.55 source gives the same digest once the shadow correction above is
applied to it.
`measured_clock` plays 558 vs 009 and requires every frame within two
seconds of the expected time. `arena_clock` does the same for the cues
of 072 vs 017.

A battle could also skip up to six frames of its opening. The engine adds
the time spent loading to the next frame, and the battle clock counted it
when the frame before had been slow too. The first battle of a session
loads for about 0.9 seconds, so it was affected most. In five fresh
starts the old clock ran 4.4 to 5.2 frames ahead of real time, the new
one at most 0.2. `measured_clock` now begins with a slow frame and fails
if the opening runs a frame ahead.

## Remaining differences

- The wall torch runs on the console's own clock. Pressing the button two
  fields later changes the flame in the original as well, so its starting
  image is not matched. It is most of what is left in 558/009.
- 072/366 tick 448: about 2,000 pixels are one color level off.
- Repeated frames vary between recordings of one battle, as in 558/374.
- Matchups without recordings still use reconstructed choreography.
- Audio dispatch is checked against the schedule, not at the speakers.

## Remastered

Original is the default and its pixels come from the same code as before.
When Remastered is on, the software renderer also writes a list of what
it draws, and that list is drawn again at window resolution with the
private upscaled textures. If a texture is missing, the original is used.

`hd_parity` draws the lists with 1x textures and compares them with the
software frames at 320×240: menus 12, duel 74, story 64 and arena 88
frames. The limits allow for smoother filtering in perspective; the
opening lens is the largest difference, since the Remastered lens does
not read back its own pixels. `hd_option_smoke` switches all eight
screens on and off, and checks that the choice is saved.

The upscaled look was reviewed by eye on sample frames of each screen.
Upscaling invents detail: small print on card faces is texture in the
original and stays unreadable. The pack builder keeps every upscaled
color within 24 of 255 levels of the original texels around it. Without
that limit the networks drew some dim borders almost white.

Pieces that touch on screen were also searched for lines at the joint
that the original does not have, in 150 menu, duel and story frames at
six window sizes. This found a line in the duel's card bar, where a
mirrored piece picked up the texture beside it, and it is corrected.

## Autosaves

A verified copy of the campaign is kept after every campaign or Free
Duel result and before a new game replaces a campaign. The newest 20 are
kept. `autosave_smoke` finishes three duels through the player, restores
one, continues from it, refuses a damaged copy and checks the order of
several autosaves made in one second.

## Running the checks

Run scripts/verify.sh with FM_CUE, FM_CACHE, FM_FULL_STORY=1 and
FM_GRAPHICAL_CLOCKS=1 on an interactive desktop. Headless checks run side
by side (FM_VERIFY_JOBS, default 6). Clocks and picture comparisons run
alone afterwards; FM_ONLY_GRAPHICAL=1 runs just those. Every check has its
own home folder, so none can reach the player's saves. See [packaged results](RESULTS_V01256.md).
