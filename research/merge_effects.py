#!/usr/bin/env python3
"""Reduce private USA draw lists of the card combinations to moving light.

Input: one JSON file per kind of combination, written from the console's
primitive list: {"base": [r,g,b], "fields": [[primitive, ...], ...]} with
field 0 where the second card starts to approach the first. A primitive is
[code, clut, [[x,y,u,v], ...], [colour, ...]]. Only the added light is
kept: corners, texture corners and brightness. No picture data is emitted.

Rays and sparks leave in directions of chance, so theirs are not kept: a
field only says how bright they are and for how long they have been on their
way. merge_show.gd draws new ones for every scene.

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
# The recording lacks one picture here and shows the next one twice. Every
# shape moves and fades evenly, so it lies in the middle.
MISSED = {"fuse": 82, "equip": 55, "sword": 67}
CHANCE = (RAY, STAR)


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
    """For each field: rise, fall and [kind, shift, own, lit, corners]."""
    base = track["base"]
    fields = []
    for primitives in track["fields"]:
        kinds = [(kind_of(p[0], p[1]), p[2], p[3]) for p in primitives]
        kinds = [k for k in kinds if k[0] is not None]
        rise, fall = level(kinds, base)
        full = [min(rise, max(0, c-fall)) for c in base]
        shapes = []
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
            if kind in CHANCE:
                # The wide half of a ray has half the light of the narrow one.
                assert shift != OWN and lit == (12 if kind == RAY else 15)
                seen = next((s for s in shapes if s[0] == kind), None)
                if seen:
                    seen[1] = min(seen[1], shift)
                    continue
                corners = []
            shapes.append([kind, shift, top[0], lit, [(list(c)+[0, 0])[:4] for c in corners]])
        fields.append([rise, fall, shapes])
    return fields


def between(first, last, base):
    rise, fall = [(first[i]+last[i])//2 for i in (0, 1)]
    full = min(rise, max(0, base[0]-fall))
    shapes = []
    assert len(first[2]) == len(last[2])
    for a, b in zip(first[2], last[2]):
        assert a[0] == b[0] and a[1] == b[1] and a[3] == b[3]
        own = (a[2]+b[2])//2 if a[1] == OWN else full >> a[1]
        shapes.append([a[0], a[1], own, a[3], [[(p+q+1)//2 for p, q in zip(c, d)] for c, d in zip(a[4], b[4])]])
    return [rise, fall, shapes]


def pack(fields):
    age = dict.fromkeys(CHANCE, 0)
    for rise, fall, shapes in fields:
        data = bytearray([rise, fall])
        for kind, shift, own, lit, corners in shapes:
            if kind in CHANCE:
                own, lit = age[kind], 0
                age[kind] += 1
            data += struct.pack("<BBBB", kind, shift, own, lit)
            for corner in corners:
                data += struct.pack("<hhBB", *corner)
        yield bytes(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("traces", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    frames, starts = [], []
    for name in ("fuse", "equip", "sword"):
        starts.append(len(frames))
        track = json.loads((args.traces/(name+".json")).read_text())
        fields = reduce(track)
        if name in HELD:
            fields[HELD[name]] = fields[HELD[name]-1]
        missed = MISSED[name]
        assert fields[missed] == fields[missed+1]
        fields[missed] = between(fields[missed-1], fields[missed+1], track["base"])
        frames += pack(fields)
    starts.append(len(frames))
    offsets = [0]
    for frame in frames:
        offsets.append(offsets[-1]+len(frame))
    payload = struct.pack("<4H", *starts)+struct.pack(f"<{len(offsets)}I", *offsets)+b"".join(frames)
    args.output.write_bytes(b"FMMG"+struct.pack("<I", len(payload))+zlib.compress(payload, 9))
    print(starts, len(payload), args.output.stat().st_size)


if __name__ == "__main__":
    main()
