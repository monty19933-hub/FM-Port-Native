# Remaining runtime formats

## `SU.MRG`

Begin with CD-read call sites and destination buffers, then identify the first
consumer after each load. Do not infer record boundaries from repeated bytes
alone. Promote boundaries only when two runtime requests select and consume the
same proposed record independently.

## `SD_SE.DAT`

Correlate disc reads with SPU DMA destinations, voice configuration, pitch,
ADSR, and playback start. A decoded sound must round-trip through a private
cache and reproduce sample count and timing before the format is marked known.

## Story and campaign state

Capture state before and after a single dialogue choice, duel result, reward,
shop transaction, and campaign transition. Diff RAM first, then the 128 KiB
memory card. A field name requires both a controlled mutation and a retail
reload that reproduces the outcome.

## Save format

Transport is raw 128 KiB and lossless `.mcd`/`.mcr`/`.srm` copying is supported.
The Forbidden Memories payload layout is not yet claimed. Missing content packs
in Native Mode must never cause the PS1 card or a native save to be overwritten.

## Battle animation

Trace the command producer separately from GPU presentation. Record the
deterministic command/timeline state that selects a model pose, camera, effect,
and sound. Native animation remains downstream of `fmcore` events and cannot
feed timing or result changes back into gameplay.
