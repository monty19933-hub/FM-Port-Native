#!/usr/bin/env python3
"""Reduce private USA draw lists of the card combinations to moving light.

Input: one JSON file per kind of combination, written from the console's
primitive list: {"base": [r,g,b], "fields": [[primitive, ...], ...]} with
field 0 where the second card starts to approach the first. A primitive is
[code, clut, [[x,y,u,v], ...], [colour, ...]]. Only the added light is
kept: corners, texture corners and brightness. No picture data is emitted.

The colour of the light follows one rule for every card:
    min(rise, base - fall) >> shift
so a single recording serves all equip cards. Everything is checked
against the recording before it is written.
"""
import argparse
import json
from pathlib import Path
import struct
import zlib

FLASH, RAY, STAR, RING, SPOKE, FILL, BLADE = range(7)
CLUTS = {0x3c00: FLASH, 0x3c40: RAY, 0x3c41: STAR, 0x3c80: RING, 0x3c43: BLADE, 0x3c44: BLADE}
OWN = 255


# The picture before the burst stays for one more field: the original is still
# busy with the light that follows.
HELD = {"equip": 42, "sword": 54}


def split(colour):
    return [colour >> shift & 255 for shift in (0, 8, 16)]


def kind_of(code, clut):
    if code == 0x3a:
        return SPOKE
    if code == 0x2a:
        return FILL
    return CLUTS.get(clut)


def level(kinds, base):
    """The one (rise, fall) of a field that explains all its colours."""
    seen = {tuple(max(split(c) for c in colours)) for kind, _, colours in kinds
            if kind in (FLASH, RAY, STAR, SPOKE)}
    if not seen:
        return 255, 0
    for fall in range(256):
        for rise in ((255,) if fall else range(255, -1, -1)):
            full = [min(rise, max(0, c-fall)) for c in base]
            if all(any([c >> s for c in full] == list(value) for s in range(4)) for value in seen):
                return rise, fall
    raise SystemExit(f"No common level for {seen}")


def reduce(track):
    base = track["base"]
    for primitives in track["fields"]:
        kinds = [(kind_of(p[0], p[1]), p[2], p[3]) for p in primitives]
        kinds = [k for k in kinds if k[0] is not None]
        rise, fall = level(kinds, base)
        full = [min(rise, max(0, c-fall)) for c in base]
        data = bytearray([rise, fall])
        for kind, corners, colours in kinds:
            assert len(corners) == 4
            colours = colours*4 if len(colours) == 1 else colours
            top = max(split(c) for c in colours)
            shift = next((s for s in range(4) if [c >> s for c in full] == top), OWN)
            if kind in (RING, FILL, BLADE) or shift == OWN:
                assert len(set(top)) == 1, (kind, top, full)
                shift = OWN
            lit = sum(1 << i for i, c in enumerate(colours) if split(c) == top)
            assert all(split(c) == top or not c for c in colours)
            data += struct.pack("<BBBB", kind, shift, top[0], lit)
            for corner in corners:
                x, y, u, v = (list(corner)+[0, 0])[:4]
                data += struct.pack("<hhBB", x, y, u, v)
        yield bytes(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("traces", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    frames, starts = [], []
    for name in ("fuse", "equip", "sword"):
        starts.append(len(frames))
        track = list(reduce(json.loads((args.traces/(name+".json")).read_text())))
        if name in HELD:
            track[HELD[name]] = track[HELD[name]-1]
        frames += track
    starts.append(len(frames))
    offsets = [0]
    for frame in frames:
        offsets.append(offsets[-1]+len(frame))
    payload = struct.pack("<4H", *starts)+struct.pack(f"<{len(offsets)}I", *offsets)+b"".join(frames)
    args.output.write_bytes(b"FMMG"+struct.pack("<I", len(payload))+zlib.compress(payload, 9))
    print(starts, len(payload), args.output.stat().st_size)


if __name__ == "__main__":
    main()
