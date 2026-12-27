#!/usr/bin/env python3
"""Reduce private USA draw lists of the spells to moving light.

Input: one JSON file per effect, written from the console's primitive list
on the table that the duel shows while a spell works:
    {"lead": n, "cuts": [[a, b], ...], "fields": [[primitive, ...], ...]}
A primitive is [code, clut, page, [[x,y,u,v], ...], [colour, ...]]. The cuts
tell how many primitives come before the far and before the near monsters.
Lines have two corners. Only shapes, texture corners and colours are kept. No picture data is emitted.

Output: magic, number of tracks, a name with offset, packed and full size
for each, the list of materials, then every track packed for itself.
"""
import argparse
import json
from pathlib import Path
import struct
import zlib


def pack_track(track, materials):
    frames, places, data = {}, [], bytearray()
    for primitives, (far, near) in zip(track["fields"], track["cuts"]):
        block, starts = bytearray(), []
        for i, (code, clut, page, corners, colours) in enumerate(primitives):
            starts.append(len(block))
            line = code & 0xe0 == 0x40
            material = (code if line else code & 0x3f | 0x20, clut, page)
            if material not in materials:
                materials.append(material)
            block.append(materials.index(material))
            colours = colours if code & 0x10 else colours[:1]
            assert len(colours) == (1 if not code & 0x10 else len(corners)), (hex(code), len(colours))
            for colour in colours:
                block += struct.pack("<I", colour)[:3]
            assert len(corners) == (2 if line else 4 if code & 8 else 3)
            for corner in corners:
                block += struct.pack("<hh", *corner[:2])
                if code & 4 and not line:
                    block += bytes(corner[2:4])
        starts.append(len(block))
        key = bytes(block)
        if key not in frames:
            frames[key] = len(data)
            data += block
        places.append((frames[key], starts[far], starts[near], len(block)))
    head = struct.pack("<HH", len(places), track["lead"])
    return head+b"".join(struct.pack("<4I", *p) for p in places)+bytes(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("traces", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    materials, tracks = [], []
    for path in sorted(args.traces.glob("*.json")):
        raw = pack_track(json.loads(path.read_text()), materials)
        tracks.append((path.stem.encode(), len(raw), zlib.compress(raw, 9)))
    assert tracks and len(materials) < 256
    head = 8+24*len(tracks)+8*len(materials)
    index, body = bytearray(), bytearray()
    for name, full, packed in tracks:
        index += struct.pack("<12sIII", name, head+len(body), len(packed), full)
        body += packed
    listed = b"".join(struct.pack("<BxHHxx", *m) for m in materials)
    args.output.write_bytes(b"FMSP"+struct.pack("<HH", len(tracks), len(materials))+index+listed+body)
    print(len(tracks), "tracks", len(materials), "materials", args.output.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
