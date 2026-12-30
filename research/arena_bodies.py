#!/usr/bin/env python3
"""Take the monsters themselves out of the recorded attack effects.

Everything see-through that a recorded attack drew went into
`impact_keys.fmfx` and `counter_keys.fmfx`, and so did the see-through parts
of the monsters and the flames around 009, seen from the recorded camera.
The player draws those with the monster, from any side. This tool writes both
files again without them, together with the places that belong to the packets
(`impact_places.fmfx`, `counter_places.fmfx`).

    arena_bodies.py FACES.json -o DIRECTORY [--check]

FACES is a private list of the monsters' faces: for each card number the bank,
whether the arena shows through, the blend mode and the texture places of the
corners (u | v << 8) of every face. --check writes nothing, but takes every
track apart and puts it together again, which has to give the same bytes.

A packet goes if its bank and texture places are those of a see-through face
of its own monster and no tick has more of them than the monster has faces.
Banks 95 and 96 are the flames of 009 and the shell of 072 beside other cards.
In the tracks of the cards themselves bank 5 is the flames of 009 and bank 3
the torches of 142, and the golden dots are the glitter of 417, which has 16
levels of light. All else stays as it is.
"""
import argparse
import collections
import json
import struct
import zlib
from compression import zstd  # Python 3.14
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

CONTROLS = Path(__file__).resolve().parent.parent / "app/controls"
CARDS = 723
FACING, STANDING, GLASS = 1, 2, 3
WIDENED = 1 << 31
PULLED, AROUND, REPLACED = 4, 8, 4
AMBIENT = 95, 96
FLAMING = {9: 5, 142: 3}
GLITTERING = 417
GLITTER = {bytes([16 * n - 1, 13 * n, 0]) for n in range(1, 17)}
DOT = 100
NAMES = {"strike": ("impact_keys.fmfx", "impact_places.fmfx", b"FMH1"),
         "reply": ("counter_keys.fmfx", "counter_places.fmfx", b"FMC2")}


def corners(bank):
    return {0: 2, 100: 1}.get(bank, 3 if bank & 128 or bank == 97 else 4)


def length(bank):
    return 18 if bank == 0 else 40


def read(path, card, unpack):
    with open(path, "rb") as file:
        file.seek(4 + 16 * card)
        ticks, size, start, stored = struct.unpack("<4I", file.read(16))
        if not ticks:
            return 0, b""
        file.seek(start)
        raw = unpack(file.read(stored))
    assert len(raw) == size
    return ticks, raw


def split(data, at, end):
    result = []
    while at < end:
        result.append(data[at:at + length(data[at])])
        at += len(result[-1])
    assert at == end
    return result


def sums(parts):
    result = [0]
    for part in parts:
        result.append(result[-1] + sum(map(len, part)))
    return result


class Places:
    """A track of a *_places.fmfx file, tick by tick."""

    def __init__(self, raw, ticks, packets):
        self.raw, row = raw, ticks + 1
        middles, beside = struct.unpack_from("<2I", raw)
        self.wide, middles = bool(middles & WIDENED), middles & ~WIDENED
        code_at = struct.unpack_from("<%dI" % row, raw, 8)
        packet_at = struct.unpack_from("<%dI" % row, raw, 8 + 4 * row)
        spot_at = struct.unpack_from("<%dI" % row, raw, 8 + 8 * row)
        head = 8 + 12 * row
        self.steps = raw[head:head + 2 * ticks]
        self.middles = raw[head + 2 * ticks:head + 2 * ticks + 6 * middles]
        self.count = middles
        self.cuts = raw[head + 2 * ticks + 6 * middles:code_at[0]]
        self.codes, self.known = [], []
        for tick in range(ticks):
            at, end = code_at[tick:tick + 2]
            self.known.append(end > at)
            row_codes = []
            for packet in packets[tick] if end > at else []:
                size = self.code_size(raw, at, corners(packet[0]))
                row_codes.append(raw[at:at + size])
                at += size
            assert at == end, "codes"
            self.codes.append(row_codes)
        self.beside, self.spots = [], []
        for tick in range(ticks):
            row_packets = split(raw, beside + packet_at[tick], beside + packet_at[tick + 1])
            at, row_spots = spot_at[tick], []
            for packet in row_packets:
                size = self.spot_size(raw, at, corners(packet[0]))
                row_spots.append(raw[at:at + size])
                at += size
            assert at == spot_at[tick + 1], "spots"
            self.beside.append(row_packets)
            self.spots.append(row_spots)
        self.box, self.shares = b"", [{} for _ in range(ticks)]
        if self.wide:
            at = beside + packet_at[ticks]
            self.box = raw[at:at + 8]
            wide_at = struct.unpack_from("<%dI" % row, raw, at + 8)
            base = at + 8 + 4 * row
            for tick in range(ticks):
                at, end = base + wide_at[tick], base + wide_at[tick + 1]
                while at < end:
                    number, = struct.unpack_from("<H", raw, at)
                    first = len(packets[tick])
                    if number < first:
                        kind = struct.unpack_from("<h", self.codes[tick][number])[0] & 3
                        packet = packets[tick][number]
                    else:
                        kind = struct.unpack_from("<h", self.spots[tick][number - first])[0] & 3
                        packet = self.beside[tick][number - first]
                    size = 3 * (1 if kind == FACING else corners(packet[0]))
                    self.shares[tick][number] = raw[at + 2:at + 2 + size]
                    at += 2 + size
                assert at == end, "shares"

    @staticmethod
    def code_size(raw, at, count):
        code, = struct.unpack_from("<h", raw, at)
        kind = code & 3
        if code == REPLACED or kind not in (FACING, STANDING):
            return 2
        size = 2 + (2 * (count - 1) if kind == STANDING else 0) + (4 if code & AROUND else 0)
        return size + (2 * (1 if kind == FACING else count) if code & PULLED else 0)

    @staticmethod
    def spot_size(raw, at, count):
        code, = struct.unpack_from("<h", raw, at)
        kind = code & 3
        return 2 + 6 * count + (4 if code & AROUND else 0) + (2 * (1 if kind == FACING else count) if code & PULLED else 0)

    def drop(self, packets, gone, gone_beside):
        for tick, (away, away_beside) in enumerate(zip(gone, gone_beside)):
            first, number, moved = len(packets[tick]), 0, {}
            for i in range(first + len(self.beside[tick])):
                if i in away or i - first in away_beside:
                    self.shares[tick].pop(i, None)
                    continue
                if i in self.shares[tick]:
                    moved[number] = self.shares[tick][i]
                number += 1
            self.shares[tick] = moved
            self.codes[tick] = [c for i, c in enumerate(self.codes[tick]) if i not in away]
            self.beside[tick] = [c for i, c in enumerate(self.beside[tick]) if i not in away_beside]
            self.spots[tick] = [c for i, c in enumerate(self.spots[tick]) if i not in away_beside]

    def encode(self):
        ticks = len(self.codes)
        head = 8 + 12 * (ticks + 1) + len(self.steps) + len(self.middles) + len(self.cuts)
        code_at, packet_at, spot_at = sums(self.codes), sums(self.beside), sums(self.spots)
        spot_base = head + code_at[-1]
        packet_base = spot_base + spot_at[-1]
        listed = "<%dI" % (ticks + 1)
        rows = [[struct.pack("<H", i) + share for i, share in sorted(row.items())] for row in self.shares]
        raw = b"".join([
            struct.pack("<2I", self.count | (WIDENED if self.wide else 0), packet_base),
            struct.pack(listed, *[head + v for v in code_at]), struct.pack(listed, *packet_at),
            struct.pack(listed, *[spot_base + v for v in spot_at]), self.steps, self.middles, self.cuts,
            *(c for row in self.codes for c in row), *(c for row in self.spots for c in row), *(c for row in self.beside for c in row)])
        if self.wide:
            raw += self.box + struct.pack(listed, *sums(rows)) + b"".join(r for row in rows for r in row)
        return raw


def key(packet):
    return packet[0] & 127, tuple(sorted(packet[11 + 9 * i] | packet[12 + 9 * i] << 8 for i in range(corners(packet[0]))))


def bodies(packets, card, faces):
    """The numbers of the packets that are the monster itself."""
    counts, gone, seen = faces, set(), collections.Counter()
    for i, packet in enumerate(packets):
        bank = packet[0] & 127
        if bank in AMBIENT or FLAMING.get(card) == bank:
            gone.add(i)
        elif card == GLITTERING and bank == DOT and packet[1] == 1 and packet[4:7] in GLITTER:
            gone.add(i)
        elif 67 <= bank <= 90 and key(packet) in counts:
            seen[key(packet)] += 1
            gone.add(i)
    over = {k: n - counts[k] for k, n in seen.items() if n > counts[k]}
    return gone, over


def work(job):
    kind, card, faces, check = job
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(CONTROLS / keys, card, zlib.decompress)
    if not ticks:
        return card, 0, b"", b"", b"", b"", {}
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    base = 4 * (ticks + 1)
    packets = [split(raw, base + table[t], base + table[t + 1]) for t in range(ticks)]
    clock = raw[base + table[-1]:]
    known, spots = read(CONTROLS / places, card, zstd.decompress)
    track = Places(spots, ticks, packets) if known else None
    assert not known or known == ticks
    tally = collections.Counter(packets=sum(map(len, packets)))
    listed = "<%dI" % (ticks + 1)
    if check:
        assert struct.pack(listed, *sums(packets)) + b"".join(p for row in packets for p in row) + clock == raw, "keys"
        assert not track or track.encode() == spots, "places"
    faces = collections.Counter({(bank, tuple(sorted(uv))): 0 for bank, clear, _mode, uv in faces if clear}) + collections.Counter((bank, tuple(sorted(uv))) for bank, clear, _mode, uv in faces if clear)
    gone, gone_beside, most = [], [], 0
    for tick, row in enumerate(packets):
        away, over = bodies(row, card, faces)
        most = max(most, sum(over.values()))
        gone.append(away)
        gone_beside.append(bodies(track.beside[tick], card, faces)[0] if track else set())
    tally["most over"] = most
    tally["gone"], tally["gone beside"] = sum(map(len, gone)), sum(map(len, gone_beside))
    if track:
        tally["beside"] = sum(map(len, track.beside))
        if tally["gone"] + tally["gone beside"]:
            track.drop(packets, gone, gone_beside)
            spots = track.encode()
    packets = [[p for i, p in enumerate(row) if i not in away] for row, away in zip(packets, gone)]
    if tally["gone"]:
        raw = struct.pack(listed, *sums(packets)) + b"".join(p for row in packets for p in row) + clock
    if check:
        return card, ticks, b"", b"", b"", b"", dict(tally)
    return card, ticks, raw, zlib.compress(raw, 9), spots, zstd.compress(spots, 19) if known else b"", dict(tally)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("faces", type=Path)
    parser.add_argument("-o", "--output", type=Path)
    parser.add_argument("-j", "--jobs", type=int, default=8)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--only", choices=NAMES)
    options = parser.parse_args()
    faces = {int(card): rows for card, rows in json.loads(options.faces.read_text()).items()}
    for kind in [options.only] if options.only else NAMES:
        keys, places, tag = NAMES[kind]
        heads, blocks, total, over = [bytearray(t + bytes(16 * CARDS)) for t in (tag, b"FMP5")], [[], []], collections.Counter(), {}
        at = [4 + 16 * CARDS] * 2
        with ProcessPoolExecutor(options.jobs) as pool:
            for card, ticks, raw, packed, spots, stored, tally in pool.map(work, [(kind, card, faces.get(card, []), options.check) for card in range(1, CARDS)], chunksize=6):
                if tally.pop("most over", 0):
                    over[card] = True
                total.update(tally)
                for i, (plain, block) in enumerate(((raw, packed), (spots, stored))):
                    if block:
                        struct.pack_into("<4I", heads[i], 4 + 16 * card, ticks, len(plain), at[i], len(block))
                        blocks[i].append(block)
                        at[i] += len(block)
        print(kind, dict(total), "bytes", at, "more packets than faces:", sorted(over), flush=True)
        if not options.check:
            for i, name in enumerate((keys, places)):
                (options.output / name).write_bytes(heads[i] + b"".join(blocks[i]))


if __name__ == "__main__":
    main()
