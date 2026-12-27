#!/usr/bin/env python3
"""USA attack and counter particles. No pixels, audio, models or palettes.

Use --strike for first blows (blow46_<pair>.raw) and --ribbons for
the 558 camera variations (pot46_<pair>.raw, see VERIFY_V01246).

Run with a directory of private ret47_<pair>.raw logs (see VERIFY_V01247).
A row is the 16-byte phase block, 32-byte camera, age and field (u32),
then (OT distance, DMA header and 12 words) repeated, -1, empty OT count.
For E1 + 3E packets supply the 13-word recaptures uv47 / fxuv47 too.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zlib
from collections import Counter
from concurrent.futures import ProcessPoolExecutor

from arena_light import CONTROLS, ROW, unpack


def records(pattern):
    for path in sorted(CONTROLS.glob(pattern)):
        for line in path.read_text().splitlines():
            match = ROW.fullmatch(line)
            if match:
                yield int(match[1]), json.loads(match[2])


def sources(striker=False, ribbons=False):
    if ribbons:
        for key, item in records("finish_bank*.gd"):
            if key > 1000 and key != 1009:
                yield 557000 + key, item
        return
    if striker:
        for key, item in records("finish_bank*.gd"):
            if key < 1000:
                yield key * 1000 + 9, item
        return
    pairs = dict(records("matchup_keys.gd"))
    for key, item in records("finish_bank*.gd"):
        if key > 1000:
            defender = key - 1000
            if item[3] < 0:
                yield 72000 + defender, pairs[72000 + defender][0]
            else:
                yield 558000 + defender, item


def frames(data, size=52):
    i = 0
    while i < len(data):
        header = i
        age, field = struct.unpack_from("<II", data, i + 48)
        cam = data[i + 16:i + 34] + struct.pack("<hhh", *struct.unpack_from("<iii", data, i + 36))
        i += 56
        parts = []
        while True:
            distance, = struct.unpack_from("<i", data, i)
            i += 4
            if distance == -1:
                break
            parts.append((5119 - distance, data[i:i+size]))
            i += size
        count, = struct.unpack_from("<I", data, i)
        i += 4
        if count != 5184:
            raise ValueError(f"incomplete ordering table at {field}: {count}")
        yield age, cam, data[header + 10], parts


def encode(depth, packet, stats, striker=False):
    cmd = packet[7]
    tiled = cmd == 226 and packet[11] in (44, 46)
    if tiled:
        if (packet[4:7] != bytes.fromhex("180300") or
                struct.unpack_from("<H", packet, 18)[0] != (15522 if striker else 15586) or
                struct.unpack_from("<H", packet, 26)[0] != (179 if striker else 183)):
            raise ValueError("unexpected background")
        packet = packet[4:]
        cmd = packet[7]
    if cmd == 225 and packet[11] in (36, 38, 44, 46, 47, 52, 54, 60, 62):
        packet = packet[4:]
        cmd = packet[7]
    unlit = cmd == 47
    if unlit:
        cmd = 46
    triangle = False
    if cmd == 225 and packet[11] in (42, 50, 58, 98):
        shape = packet[11]
        mode = (packet[4] >> 5) & 3
        if shape in (50, 58):
            bank = 97 if shape == 50 else 98
            points = list(range(12, 36 if shape == 50 else 44, 8))
            raw = b"".join(packet[p-4:p-1]+packet[p:p+4]+b"\0\0" for p in points).ljust(36,b"\0")
        elif shape == 42:
            bank = 99
            points = [12, 16, 20, 24]
            raw = b"".join(packet[8:11]+packet[p:p+4]+b"\0\0" for p in points)
        else:
            x, y, w, h = struct.unpack_from("<hhHH", packet, 12)
            if x+w <= 0 or y+h <= 0 or x >= 320 or y >= 240 or not (w and h):
                return b""
            stats["sprites"] += 1
            return struct.pack("<BBh", 100, mode, depth) + packet[8:11] + packet[12:20] + bytes(25)
    elif cmd == 225:
        if packet[11] not in (66, 82) or packet[4] != 32:
            raise ValueError("unknown line packet")
        color = packet[16:19] if packet[11] == 82 else packet[8:11]
        endpoint = 20 if packet[11] == 82 else 16
        raw = packet[8:11]+packet[12:16]+color+packet[endpoint:endpoint+4]
        points = [12, endpoint]
        if not any(packet[8:11]+color):
            return b""
        bank, mode = 0, 1
    else:
        if cmd not in (36, 38, 44, 46, 52, 54, 60, 62):
            raise ValueError("unknown textured packet")
        triangle = not cmd & 8
        shaded = bool(cmd & 16)
        page, = struct.unpack_from("<H", packet, 26 if shaded else 22)
        clut, = struct.unpack_from("<H", packet, 14)
        tex, mode = page & ~96, (page >> 5) & 3
        if tiled:
            bank = 117
        elif tex == 142 and clut == 15648:
            bank = 1
        elif tex == 15 and clut == 15696:
            bank = 2
        elif striker and tex == 23 and clut == 15586:
            # 009's orbiting lights: only paint on its own model.
            bank = 95
        elif striker and tex in (19, 147) and 15520 <= clut < 15552:
            bank = (3 if tex == 19 else 35) + clut - 15520
        elif striker and 144 <= tex <= 146 and 15360 <= clut < 15872 and clut % 64 == 0:
            bank = 67 + tex - 144 + 3 * ((clut - 15360) // 64)
        elif not striker and tex in (23, 151) and 15584 <= clut < 15616:
            bank = (3 if tex == 23 else 35) + clut - 15584
        elif not striker and 148 <= tex <= 150 and 15376 <= clut < 15888 and clut % 64 == 16:
            bank = 67 + tex - 148 + 3 * ((clut - 15376) // 64)
        elif not striker and tex == 146 and clut == 15360:
            # 072's translucent geometry is present on the return cut.
            bank = 96
        elif tex in (256, 258, 261, 263):
            bank = 91 + (256, 258, 261, 263).index(tex)
        elif tex == (19 if striker else 23) and 256 <= (clut >> 6) <= 511 and (clut & 63) // 4 == tex - 16:
            # The effect sheet also stores CLUTs in its own texels.
            bank = 101
            inline = (clut // 64 - 256) * 4 + clut % 4
        else:
            # Exclude overlays belonging to the survey opponent.
            stats[(tex, clut)] += 1
            return b""
        if not cmd & 2:
            if bank == 101:
                # Inline banks use bits 2..7 of mode for the CLUT.
                mode = 0
                # Inline opaque packets use mode 0 with bit 14 of an
                # otherwise signed 14-bit depth as a separate flag.
                depth = (depth & 0x3fff) | 0x4000
            else:
                mode |= 4
        points = [8 + (12 if shaded else 8)*j for j in range(3 if triangle else 4)]
        color = bytes([128])*3 if unlit else packet[4:7]
        raw = b"".join((packet[p-4:p-1] if shaded else color)
                       + packet[p:p+6] for p in points).ljust(36, b"\0")
    x, y = zip(*(struct.unpack_from("<hh", packet, p) for p in points))
    width, height = max(x)-min(x), max(y)-min(y)
    if max(x) < 0 or min(x) >= 320 or max(y) < 0 or min(y) >= 240 or width > 1023 or height > 511:
        return b""
    if not (width or height) or (bank and not (width and height)):
        return b""
    if bank == 101:
        # 10 bits of palette address. Preserve all four blend modes.
        bank += inline >> 6
        mode |= (inline & 63) << 2
    if triangle:
        bank |= 128
    stats["triangles" if triangle or bank == 97 else ("quads" if bank else "lines")] += 1
    return struct.pack("<BBh", bank, mode, depth) + raw


def full_quads(path, pair, attack):
    # E1 + GT4 is one draw-mode word, twelve polygon words AND the
    # DMA header. Never treat the next quad's bytes as the final UV.
    prefix = "fxuv47" if attack else "uv47"
    for age, _, _, entries in frames((path / f"{prefix}_{pair}.raw").read_bytes(), 56):
        for depth, packet in entries:
            if packet[7] == 225 and packet[11] == 62:
                yield age, depth, packet


def effect_packet(depth, packet, striker):
    cmd, size = packet[7], packet[3]
    if cmd == 225:
        shape = packet[11]
        return (shape in (36, 38, 42, 44, 46, 47, 52, 54, 58, 60, 62, 66, 82, 98)
                or (shape == 50 and depth != 4095))
    if cmd == 226:
        return packet[11] in (44, 46)
    if cmd in (36, 44, 52, 60):
        page, = struct.unpack_from("<H", packet, 22 if cmd < 48 else 26)
        return (page & ~96) in ((19, 147, 142) if striker else (23, 151, 142))
    return (cmd in (38, 54) or (size == 12 and cmd == 62)
            or (size == 9 and cmd == 46 and struct.unpack_from("<H", packet, 22)[0] != 59))


def track(job):
    path, pair, meta, striker, ribbons = job
    key = pair // 1000 if striker else pair % 1000
    prefix = "pot46" if ribbons else "blow46" if striker else "ret47"
    striker = striker or ribbons
    start = 0 if striker else meta[3]
    stop = meta[3] if striker and meta[3] >= 0 else meta[6]
    if ribbons:
        stop = min(stop, 210)
    camera = unpack(meta[-1])[1]
    # A zero sky with default light is a cut to an effects-only
    # background. Survey the stage packets themselves for exact edges.
    blackout = not ribbons and any(row[30] == 0 and row[31] == 168 for row in camera[start:stop])
    if blackout:
        prefix = "whole47"
    stats = Counter()
    parts = {}
    complete = full_quads(path, pair, striker)
    for age, view, table, entries in frames((path / f"{prefix}_{pair}.raw").read_bytes()):
        if not age:
            continue
        tick = (age - 2) // 2
        if age % 2 or age in parts or camera[tick, :24].tobytes() != view:
            raise ValueError(f"camera misalignment {pair} field {age}")
        if blackout:
            stage = any(p[7] == 226 and p[11] == 60 for _, p in entries)
            entries = [(d, p) for d, p in entries if effect_packet(d, p, striker)]
        else:
            stage = True
        for i, (depth, packet) in enumerate(entries):
            if packet[7] == 225 and packet[11] == 62:
                tick_age, z, full = next(complete)
                if (age, depth, packet) != (tick_age, z, full[:52]):
                    raise ValueError(f"recapture mismatch {pair} field {age}")
                entries[i] = (depth, full)
        parts[age] = (table, entries, stage)
    # GP0 data is queued on the other table, one tick after the camera.
    offsets, raw = [0], bytearray()
    holds = bytearray()
    for tick in range(start, stop):
        # The same camera can hold for 3-4 fields on a busy frame.
        # Sampling a fixed +2 would use the preceding particles again.
        age = 2*tick + 2
        next_age = age + 2
        while parts[next_age][0] == parts[age][0]:
            next_age += 2
        # The frame shown two ticks after the camera is the one
        # two actual OT swaps back, not always two game ticks.
        cursor = age + 4
        for _ in range(2):
            while cursor > 2 and parts[cursor][0] == parts[cursor-2][0]:
                cursor -= 2
            cursor = max(2, cursor-2)
        hold = (age-cursor)//2
        if hold < 0 or hold >= 128:
            raise ValueError("unexpected frame delay")
        holds.append(hold | (0 if parts[next_age][2] else 128))
        for depth, packet in parts[next_age][1]:
            if ribbons and (packet[7] != 62 or struct.unpack_from("<H", packet, 26)[0] != 51
                            or struct.unpack_from("<H", packet, 14)[0] != 15520):
                continue
            encoded = encode(depth, packet, stats, striker)
            if striker and encoded and encoded[0] != 95:
                stats["strike primitives"] += 1
            raw.extend(encoded)
        offsets.append(len(raw))
    stats["scanned"] += stop-start
    stats["active"] += sum(a != b for a, b in zip(offsets, offsets[1:]))
    if striker:
        stats["strikers"] += int(stats["strike primitives"] > 0)
    stats["delay ticks"] += sum(bool(delay & 127) for delay in holds)
    stats["no stage"] += sum(delay >> 7 for delay in holds)
    if raw:
        stats["draw tracks"] += 1
    if not raw and striker:
        return key, stats, 0, b"", b""
    data = struct.pack(f"<{len(offsets)}I", *offsets) + raw + holds
    return key, stats, len(offsets)-1, data, zlib.compress(data, 9)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--jobs", type=int, default=4)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--strike", action="store_true")
    mode.add_argument("--ribbons", action="store_true")
    args = parser.parse_args()
    jobs = [(args.directory, k, item, args.strike, args.ribbons)
            for k, item in sources(args.strike, args.ribbons)]
    required = 620 if args.ribbons else 621
    if len(jobs) != required or len({k // 1000 if args.strike else k % 1000 for _, k, *_ in jobs}) != required:
        raise ValueError("missing or duplicate model")
    digest = hashlib.sha256()
    stats = Counter()
    # Direct index by retail ID. Only the chosen monster is read at runtime.
    tag = b"FMR1" if args.ribbons else b"FMH1" if args.strike else b"FMC2"
    header = bytearray(tag + bytes(723 * 16))
    blocks = bytearray()
    with ProcessPoolExecutor(args.jobs) as pool:
        for key, counts, length, raw, compressed in sorted(pool.map(track, jobs)):
            stats.update(counts)
            if not raw:
                continue
            digest.update(raw)
            stats["tracks"] += 1
            struct.pack_into("<IIII", header, 4 + 16 * key, length, len(raw),
                             len(header) + len(blocks), len(compressed))
            blocks.extend(compressed)
    print(stats, digest.hexdigest())
    if args.apply:
        filename = {b"FMR1": "ribbon_keys.fmfx", b"FMH1": "impact_keys.fmfx",
                    b"FMC2": "counter_keys.fmfx"}[tag]
        (CONTROLS / filename).write_bytes(header + blocks)


if __name__ == "__main__":
    main()
