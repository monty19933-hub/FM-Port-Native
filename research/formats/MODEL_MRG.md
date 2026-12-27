# `MODEL.MRG` research specification

Status: unresolved. The ISO9660 extent is known; no inner record layout is
asserted yet.

## Trace target

Use two deterministic summon routes with visibly different monsters. For each
route record the `MODEL.MRG` CD-read LBA span, destination RAM address, consumer
PC, later buffer transforms, GPU packet PCs, texture-page/CLUT selections, and
animation-frame boundaries. Repeat from the same checkpoint.

## Questions that must be answered by evidence

- Is the archive indexed by card ID, animation set, or a second scene table?
- Which fields delimit vertices, normals, UVs, faces, materials, bones, and
  animation channels?
- Are coordinates fixed-point and are indices local to a chunk or archive-wide?
- Which texture data comes from `MODEL.MRG` versus another archive?
- Does runtime code relocate or decompress records into a different layout?

## Decoder promotion gate

A decoder is experimental until it extracts two different summons, reproduces
their native vertex/face/UV counts across repeated traces, renders without
out-of-bounds reads, and matches GPU-capture silhouettes/material assignment.
Native 3D parity is not claimed until representative campaign and Free Duel
summons pass this route.

