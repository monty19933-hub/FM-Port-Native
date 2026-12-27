#!/usr/bin/env python3
"""Reduce private USA battle order chains to moving particle coordinates.

Input: two chains per field (9b4a8, a0608), nonempty packets only with
DMA headers, zero after each chain, then 4 bytes of cursor state. See
VERIFY_V01250 for the contact origins. No card or texture data emitted.
"""
import argparse
import json
from pathlib import Path
import struct
import zlib


def fields(path):
    with path.open("rb") as source:
        while source.peek(1):
            chains = [[], []]
            for chain in chains:
                while True:
                    count = struct.unpack("<I", source.read(4))[0] >> 24
                    if not count:
                        break
                    chain.append(struct.unpack(f"<{count}I", source.read(4*count)))
            source.read(4)
            yield max(chains, key=len)


def motion(packets, shift=0, heavy=False):
    # Keep the fixed spokes and core only. The game emits two randomly
    # oriented rays per heavy particle before the 128 fixed spokes.
    if heavy:
        base = next((i for i,p in enumerate(packets)
                     if len(p)==10 and p[3] >> 16 == 0x3c00), None)
        if base is not None:
            packets = packets[base-128:]
    data = bytearray()
    for p in packets:
        if p[0] != 0xe1000220 or len(p) not in (10, 13):
            continue
        bank = p[3] >> 16
        if bank not in (0x3c00, 0x3c40):
            continue
        stride = 3 if len(p) == 13 else 2
        assert p[1] >> 24 == (0x3e if stride == 3 else 0x2e)
        data.append({0x3c00: 0, 0x3c40: 1}[bank])
        for i in range(4):
            j = i*stride
            tint = p[j+1 if stride == 3 else 1] & 0xffffff
            x, y = struct.unpack("<hh", struct.pack("<I", p[j+2]))
            data += struct.pack("<hhH", x + shift, y, p[j+3] & 65535) + tint.to_bytes(3, "little")
    return data


def return_keys(logs, player):
    # Only fixed-point camera coordinates, UV and lighting. The meshes for
    # opposite sides differ even where the field looks nearly symmetrical.
    result = []
    for name, start in [("counter", 219), ("direct", 100), ("blocked", 160), ("player", 182)]:
        frames = []
        source = player if name == "player" else logs / (name + ".cmd")
        for chain in list(fields(source))[start:start+21]:
            ground, shadows, cards = [], [], []
            for p in chain:
                code = p[0] >> 24
                if code not in (0x34, 0x3c, 0x2e):
                    continue
                stride = 2 if code == 0x2e else 3
                key = [p[2] >> 16]
                for i in range(0, len(p)-1, stride):
                    x, y = struct.unpack("<hh", struct.pack("<I", p[i+1]))
                    key.extend([x, y, p[i+2] & 255, p[i+2] >> 8 & 255,
                                p[0 if stride == 2 else i] & 255])
                if key[0] == 0x3c11:
                    shadows.append(key)
                elif key[0] == 0x3c50:
                    cards.append(key)
                elif key[0] >= 0x7800:
                    ground.append(key)
            assert len(cards) == len(shadows) and ground
            frames.append([ground if name in ("direct", "counter") else [], shadows, cards])
        assert len(frames) == 21
        result.append(frames)
    return json.dumps(result, separators=(",", ":")).encode()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("logs", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--player", type=Path, help="full player-win command log including return")
    args = parser.parse_args()
    tracks = [("small", 39, 33), ("counter", 41, 33), ("heavy", 41, 40),
              ("direct", 36, 33), ("defeated", 40, 33),
              ("counter", 86, 33), ("mutual", 145, 33)]
    keys = []
    for name, origin, count in tracks:
        sequence = list(fields(args.logs / (name + ".cmd")))
        shift = 160 if origin in (86, 145) else 0
        frames = [motion(p, shift, name == "heavy") for p in sequence[origin:origin+count]]
        assert len(frames) == count and all(frames)
        keys.extend(frames)
    offsets = [0]
    for frame in keys:
        offsets.append(offsets[-1] + len(frame))
    payload = struct.pack(f"<{len(offsets)}I", *offsets) + b"".join(keys)
    keys = return_keys(args.logs, args.player or args.logs / "player.cmd")
    args.output.with_name("card_return.fmfx").write_bytes(struct.pack("<I", len(keys)) + zlib.compress(keys, 9))
    args.output.write_bytes(b"FMI2" + struct.pack("<I", len(payload)) + zlib.compress(payload, 9))


if __name__ == "__main__":
    main()
