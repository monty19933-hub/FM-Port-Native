#!/usr/bin/env python3
"""Add the plain triangles to the recorded attack effects.

The recording of the attacks (`arena_counter.py`) knew textured packets, lines
and plain shapes with a blend mode of their own. Plain triangles without one,
which are the solid sides of spikes, rocks and splinters, and single-colored
see-through ones were left out. This tool puts them into `impact_keys.fmfx`
and `counter_keys.fmfx`, and where they stand into `impact_places.fmfx` and
`counter_places.fmfx`. The same goes for sparks: lines without length, which
the recording dropped, and dots of one or two pixels, of which it had only
the see-through ones and those without a place in the arena. All other cards
and packets stay byte for byte.

    arena_shards.py STRIKES REPLIES --tracks DIRECTORY -o DIRECTORY
    arena_shards.py --flashes [--tracks DIRECTORY] -o DIRECTORY
    arena_shards.py STRIKES REPLIES --unlit [--tracks DIRECTORY] -o DIRECTORY
    arena_shards.py --strips [--tracks DIRECTORY] -o DIRECTORY
    arena_shards.py --glows [--tracks DIRECTORY] -o DIRECTORY
    arena_shards.py --nearest [--tracks DIRECTORY] -o DIRECTORY

STRIKES and REPLIES are folders of private measurements, compressed pickles as
`arena_places.py` describes them, with one entry more:

    missing       tick -> packets on the screen that the recording has not:
                  (bank, mode, depth, kind, corners before the camera, corners
                  on the screen, colors, along, turns around, shares). Dots
                  have two equal corners, and as mode (mode, width, height)
    dots          tick -> (number, kind, corner, along) of the recorded dots

The tracks have to be those that `arena_places.py` and `arena_bodies.py` made:
on its own output this tool would add everything a second time.

Where a newer measurement took the place of the recording it brought no flash
over the whole screen. Those of the recording stay there. --flashes does only
that, for all cards, and changes nothing the second time.

--unlit adds the textured packets that the original draws without any shading:
bolts of lightning and the bright discs of 426. The recording dropped them,
wherever it had them on the picture. The measurements for it have only such
packets in `missing`, with the texture places of the corners in place of the
colors, in `extra` a mark at the end that says whether a packet is one, and

    looks         tick -> (bank, texture places, colors, unlit) -> how many of
                  them the replay drew, by which those beside the picture that
                  an older measurement brought are found and taken out

A bolt is a strip of faces. Both ends of each stand in the arena, so that the
strip stays whole whatever camera looks at it.

A beam is a strip of faces too, but each was measured on its own, and now and
then one seemed to turn to the camera or to go along with the opponent less
than its neighbors. Seen from elsewhere it broke away from them. --strips looks
for faces that shared an edge, and where some of a strip stand and some do not
it lets all of them stand in the arena, with one place and one pull for each
shared corner. Only looks of which most faces stand and meet are touched.

A round glow is four quarters around one middle. Of one that lay partly
outside of every replay some were never seen. --glows adds them: each is the
opposite one turned around. It also follows every glow from tick to tick, and
where the pull of the opponent was lost on the way it takes the usual one.

Most effects of the original leave a face out as soon as a corner is closer
than half the lens, 150 units, or too far beside the screen. Others go on up to
the glass. --nearest finds out from the finished tracks which lights do so:
those of a texture that came up to 150 units, but never closer. Where none came
near, a light does what three in four of its kind do with the other cards. It
writes them into the places, two bytes each: the bank, the kind in bits 8 and 9, and bit 10
for lights without shading.

`extra` has those beside the picture, of which only plain triangles, sparks
and dots are taken. Nothing of the game is in this file, only numbers go through it.
"""
import argparse
import collections
import pickle
import struct
import zlib
from compression import zstd  # Python 3.14
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np

from arena_bodies import AROUND, CARDS, CONTROLS, FACING, GLASS, NAMES, PULLED, REPLACED, STANDING, Places, read, split, sums
from arena_places import BY_PLACE, base, project, pull_bytes, true_depth

LINE = 0
PLAIN = 97
DOT = 100
FLAT = 98, 99
BOLTS = 35, 116
SOLID = 4
SLICES = 20


def packet_of(bank, mode, depth, corners, colors):
    if bank == DOT:
        mode, *size = mode
        return struct.pack("<BBh", bank, mode, depth) + struct.pack("<I", colors[0])[:3] + struct.pack("<2h2H", *map(int, corners[0]), *size) + bytes(25)
    if bank == LINE:
        ends = [struct.pack("<I", colors[k if len(colors) > 1 else 0])[:3] + struct.pack("<2h", *map(int, corners[k])) for k in (0, 1)]
        return struct.pack("<BBh", bank, mode, depth) + b"".join(ends)
    looks = [struct.pack("<I", colors[k if len(colors) > 1 else 0])[:3] for k in range(len(corners))]
    body = b"".join(c + struct.pack("<2h", *map(int, xy)) + bytes(2) for c, xy in zip(looks, corners))
    # A single color is drawn without dithering.
    return struct.pack("<BBh", bank, mode | (8 if len(colors) == 1 else 0), depth) + body.ljust(36, b"\0")


def single(packet):
    """Marks a plain triangle of one color that was taken over before."""
    if packet[0] == PLAIN and packet[4:7] == packet[13:16] == packet[22:25]:
        return packet[:1] + bytes([packet[1] | 8]) + packet[2:]
    return packet


def code_of(depth, kind, spots, along):
    """Where a packet of the picture stands, as `arena_places.py` writes it."""
    away = np.array([p[2] for p in spots], float) - base(depth)
    half = round(float(away.mean() if kind == FACING else away[0])) >> 1
    if kind == GLASS:
        return struct.pack("<h", GLASS)
    if kind not in (FACING, STANDING) or abs(half) > 2040:
        return struct.pack("<h", 0)
    pull = pull_bytes(along, 1 if kind == FACING else len(away)) if along else b""
    code = struct.pack("<h", half << 4 | (PULLED if pull else 0) | kind)
    if kind == STANDING:
        code += struct.pack("<%dh" % (len(away) - 1), *[round(float(z) - 2 * half) for z in away[1:]])
    return code + pull


def spot_of(kind, spots, along):
    pull = pull_bytes(along, 1 if kind == FACING else len(spots)) if along else b""
    return struct.pack("<h", kind | (PULLED if pull else 0)) + b"".join(struct.pack("<3h", *(round(float(v)) for v in p)) for p in spots) + pull


def slices(pieces):
    """How many see-through triangles of one color share a depth."""
    count = collections.Counter(p[2] for p in pieces if p[0] == PLAIN and not p[1] & 4 and len(p[6]) == 1)
    return max(count.values(), default=0)


def level(measure):
    """Puts a beam that is cut into slices at the one depth that it is drawn at.

    It is a flat figure on the screen. Measured one by one the slices would
    stand a little nearer or farther, and the beam would look ribbed.
    """
    def at(flat, depth):
        z = base(depth)
        return [((x - 160) * z / 300, (y - 120) * z / 300, z) for x, y in flat]

    for tick, pieces in measure["missing"].items():
        measure["missing"][tick] = [p[:3] + (FACING, at(p[5], p[2]), p[5], p[6], None, None, None) if p[0] == PLAIN else p for p in pieces]
    for tick, pieces in enumerate(measure["extra"]):
        measure["extra"][tick] = [p[:3] + (FACING, at(project(np.array(p[4], float)), p[2]), p[5], p[6], None, None) if p[0] == PLAIN and p[3] in (FACING, STANDING) else p for p in pieces]


def nowhere(ticks):
    """The places of a track without any light."""
    head = 8 + 12 * (ticks + 1) + 2 * ticks
    row = "<%dI" % (ticks + 1)
    return struct.pack("<2I", 0, head) + struct.pack(row, *[head] * (ticks + 1)) + bytes(4 * (ticks + 1)) + struct.pack(row, *[head] * (ticks + 1)) + bytes(2 * ticks)


def add(kind, card, measure, tracks):
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    if not known:
        known, spots = ticks, nowhere(ticks)
    assert ticks == known == measure["ticks"], (card, ticks, known)
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    clock = raw[start + table[-1]:]
    track = Places(spots, ticks, packets)
    tally = collections.Counter()
    if not track.count:
        # A track without any light had no steps either.
        steps, last = [], 0
        for tick in range(ticks):
            last = measure["at"].get(tick, last)
            steps.append(last)
        middles = [m[1 if kind == "strike" else 0] for m in measure["centers"]]
        track.steps, track.count = struct.pack("<%dh" % ticks, *(min(s, len(middles) - 1) for s in steps)), len(middles)
        track.middles = b"".join(struct.pack("<3h", *m) for m in middles)
    shares = []
    sliced = max(map(slices, measure["missing"].values()), default=0) >= SLICES
    if sliced:
        level(measure)
        for tick in range(ticks):
            stays = [i for i, p in enumerate(track.beside[tick]) if p[0] != PLAIN]
            assert len(stays) == len(track.beside[tick]) or not track.shares[tick], (card, tick)
            track.beside[tick] = [track.beside[tick][i] for i in stays]
            track.spots[tick] = [track.spots[tick][i] for i in stays]
    for tick in range(ticks):
        new = []
        # What the original adds later it draws earlier.
        for bank, mode, depth, how, corners, flat, colors, along, hub, _room in reversed(measure["missing"].get(tick, [])):
            if bank not in (LINE, PLAIN, DOT):
                continue
            if bank == DOT:
                corners, along = corners and corners[:1], along and along[:1]
            assert hub is None or corners[0] == corners[-1], (card, tick, bank)
            new.append((packet_of(bank, mode, depth, flat, colors), code_of(depth, how, corners, along) if how else struct.pack("<h", 0)))
            tally["placed" if how else "without a place"] += 1
        old = packets[tick]
        have = {p[:4] for p in track.beside[tick]}
        # The sparks beside the picture are known, unless the older
        # measurement ended before them. Where it took the place of the
        # recording it has all of them.
        known = tick in measure["fresh"] or any(p[0] == LINE for p in track.beside[tick])
        wanted = (PLAIN, DOT) if known else (LINE, PLAIN, DOT)
        beside = []
        for bank, mode, depth, how, corners, _uv, colors, along, hub in reversed(measure["extra"][tick]):
            if bank == DOT:
                if how == FACING or how == STANDING:
                    beside.append((packet_of(bank, (mode, *_uv), depth, [(0, 0)], colors), spot_of(how, corners[:1], along and along[:1])))
                    tally["dots beside"] += 1
                continue
            if bank not in wanted or how not in (FACING, STANDING) or struct.pack("<BBh", bank, mode, depth) in have:
                continue
            assert hub is None or corners[0] == corners[-1], (card, tick, bank)
            beside.append((packet_of(bank, mode, depth, [(0, 0)] * len(corners), colors), spot_of(how, corners, along)))
            tally["beside"] += 1
        # The numbers of the shares count the packets of the picture first.
        shares.append({i + (len(new) if i >= len(old) else 0): v for i, v in track.shares[tick].items()})
        dots = {number: code_of(struct.unpack_from("<h", old[number], 2)[0], how, corner, along) for number, how, corner, along in measure.get("dots", {}).get(tick, [])}
        # Where the replay throws its dots elsewhere they take the place of the
        # recorded ones.
        if "dots" in measure and (tick in measure["fresh"] or measure["stats"].get("dot not found")):
            dots = {i: dots.get(i, struct.pack("<h", REPLACED)) for i, packet in enumerate(old) if packet[0] == DOT}
        if (new or dots) and not track.codes[tick]:
            track.codes[tick] = [struct.pack("<h", 0)] * len(old)
        for number, code in dots.items():
            assert old[number][0] == DOT, (card, tick, number)
            track.codes[tick][number] = code
        tally["dots placed"] += len(dots)
        if track.codes[tick] or not old:
            track.codes[tick] = track.codes[tick] + [code for _packet, code in new]
        packets[tick] = old + [packet for packet, _code in new]
        track.beside[tick] = [single(p) for p in track.beside[tick]] + [packet for packet, _spot in beside]
        track.spots[tick] = track.spots[tick] + [spot for _packet, spot in beside]
    track.shares = shares
    tally["flashes"] = keep_flashes(track, packets)
    listed = "<%dI" % (ticks + 1)
    raw = struct.pack(listed, *sums(packets)) + b"".join(p for row in packets for p in row) + clock
    return ticks, raw, track.encode(), dict(tally)


def flat_on_glass(packet):
    """A straight rectangle without a texture over the picture, not in the arena."""
    if packet[0] not in FLAT or struct.unpack_from("<h", packet, 2)[0] > 1:
        return False
    (ax, ay), (bx, by), (cx, cy), (dx, dy) = (struct.unpack_from("<2h", packet, 7 + 9 * k) for k in range(4))
    return max(abs(ax - cx), abs(bx - dx), abs(ay - by), abs(cy - dy)) <= 1


def keep_flashes(track, packets):
    """Shows the recorded flashes that nothing took the place of.

    What stands askew is no flash, but came close to the camera, like the rings
    of 427 and the splinters of 134.
    """
    count = 0
    for own, codes, beside in zip(packets, track.codes, track.beside):
        if any(map(flat_on_glass, beside)):
            continue
        for i, code in enumerate(codes):
            if code == struct.pack("<h", REPLACED) and flat_on_glass(own[i]):
                codes[i] = struct.pack("<h", 0)
                count += 1
    return count


def unlit_packet(bank, mode, depth, corners, uv):
    if mode >= 256:
        mode, depth = mode - 256, (depth & 0x3FFF) | 0x4000
    body = b"".join(b"\x80\x80\x80" + struct.pack("<2hH", *map(int, xy), place) for xy, place in zip(corners, uv))
    return struct.pack("<BBh", bank | (128 if len(corners) == 3 else 0), mode, depth) + body.ljust(36, b"\0")


def look_of(packet):
    """Texture and colors of a packet, as `looks` has them."""
    count = 3 if packet[0] & 128 else 4
    colors = [int.from_bytes(packet[4 + 9 * k:7 + 9 * k], "little") for k in range(count)]
    return packet[0] & 127, tuple(struct.unpack_from("<H", packet, 11 + 9 * k)[0] for k in range(count)), tuple(colors[:1] if len(set(colors)) == 1 else colors)


def steady(measure, tick):
    """The pulls of the bolts of a tick, all since the same step.

    How far an end goes along with the opponent is measured well, since when
    is not. A bolt is made anew in each step, so one answer goes for all. An
    end without an answer goes along the more the closer it is.
    """
    rows = [p[7] for p in measure["missing"].get(tick, [])] + [p[7] for p in measure["extra"][tick] if p[9]]
    known = [pull for row in rows if row for pull in row if pull[0] is not None and pull[0] >= 0.5]
    ago = int(np.median([pull[1] for pull in known])) if known else 0
    height = float(np.median([pull[2] for pull in known])) if known else 1.0

    def even(along, count):
        if along is None:
            return [(None, ago, height)] * count if known else None
        return [(None if share is None else min(share, 1.125), ago, height) for share, _ago, _height in along]
    return even


def unlit(job):
    """Adds the packets without shading to a track."""
    kind, path, tracks = job
    card = int(path.stem[1:])
    measure = pickle.loads(zlib.decompress(path.read_bytes()))
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    assert ticks == known == measure["ticks"], (card, ticks, known)
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    clock = raw[start + table[-1]:]
    track = Places(spots, ticks, packets)
    tally = collections.Counter()
    banks = {look[0] for looks in measure["looks"].values() for look in looks if look[3]}
    gone = []
    for tick in range(ticks):
        looks = measure["looks"].get(tick, {})
        # Of what is drawn with and without shading alike the shaded stays.
        shaded = {(b, uv, colors[:1] if len(set(colors)) == 1 else colors) for b, uv, colors, plain in looks if not plain}
        away = {i for i, p in enumerate(track.beside[tick]) if p[0] & 127 in banks and look_of(p) not in shaded}
        tally["taken out"] += len(away)
        gone.append(away)
    track.drop(packets, [set()] * ticks, gone)
    shares = []
    for tick in range(ticks):
        old, new, beside = packets[tick], [], []
        even = steady(measure, tick)
        for bank, mode, depth, how, corners, flat, uv, along, _hub, _room in reversed(measure["missing"].get(tick, [])):
            tally["placed" if how else "by its depth"] += 1
            if not how:
                # Only the recorded camera saw it, because it was too close to the others.
                away = base(depth)
                how, corners = STANDING, [((x - 160) * away / 300, (y - 120) * away / 300, away) for x, y in flat]
            new.append((unlit_packet(bank, mode, depth, flat, uv), code_of(depth, how, corners, even(along, len(corners)))))
        for bank, mode, depth, how, corners, uv, _colors, along, _hub, plain in reversed(measure["extra"][tick]):
            if plain and how in (FACING, STANDING):
                beside.append((unlit_packet(bank, mode, depth, [(0, 0)] * len(corners), uv), spot_of(how, corners, even(along, len(corners)))))
                tally["beside"] += 1
        shares.append({i + (len(new) if i >= len(old) else 0): v for i, v in track.shares[tick].items()})
        if new and not track.codes[tick]:
            track.codes[tick] = [struct.pack("<h", 0)] * len(old)
        if track.codes[tick]:
            track.codes[tick] = track.codes[tick] + [code for _packet, code in new]
        packets[tick] = old + [packet for packet, _code in new]
        track.beside[tick] = track.beside[tick] + [packet for packet, _spot in beside]
        track.spots[tick] = track.spots[tick] + [spot for _packet, spot in beside]
    track.shares = shares
    listed = "<%dI" % (ticks + 1)
    raw = struct.pack(listed, *sums(packets)) + b"".join(p for row in packets for p in row) + clock
    spots = track.encode()
    return card, dict(tally), (ticks, (raw, zlib.compress(raw, 9)), (spots, zstd.compress(spots, 19)))


def flashes(job):
    kind, card, tracks = job
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    if not known:
        return card, 0, b"", 0
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    track = Places(spots, ticks, packets)
    count = keep_flashes(track, packets)
    return card, count, zstd.compress(track.encode(), 19) if count else b"", len(spots)


class Face:
    """A packet with four corners and what is known of its place, to be changed."""

    def __init__(self, packet, code, own, shares):
        self.packet, self.own, self.changed = packet, own, False
        head, = struct.unpack_from("<h", code)
        self.head, self.kind = head, head & 3
        self.known = head != REPLACED and self.kind in (FACING, STANDING)
        if not self.known:
            return
        if own:
            depth, = struct.unpack_from("<h", packet, 2)
            first = base(true_depth(depth)) + 2 * (head >> 4)
            away = [first] * 4
            at = 2
            if self.kind == STANDING:
                away = [first, *(first + v for v in struct.unpack_from("<3h", code, 2))]
                at = 8
            self.flat = np.array([struct.unpack_from("<2h", packet, 7 + 9 * k) for k in range(4)], float)
            wide = np.maximum(away, 150.0) / 300
            self.spots = np.column_stack([(self.flat - (160, 120)) * wide[:, None], away])
        else:
            self.spots = np.array([struct.unpack_from("<3h", code, 2 + 6 * k) for k in range(4)], float)
            at = 26
            self.flat = (160, 120) + self.spots[:, :2] * (300 / np.maximum(self.spots[:, 2:], 150))
        self.hub = None
        if head & AROUND:
            self.hub = np.array(struct.unpack_from("<2h", code, at), float)
            at += 4
        each = 1 if self.kind == FACING else 4
        self.pulls = [code[at + 2 * k:at + 2 * k + 2] for k in range(each)] * (4 // each) if head & PULLED else [bytes(2)] * 4
        self.shares = [shares[3 * k:3 * k + 3] for k in range(each)] * (4 // each) if shares else [bytes(3)] * 4

    def look(self):
        return self.packet[0], self.packet[1], *(self.packet[4 + 9 * k:7 + 9 * k] for k in range(4))

    def encode(self):
        """The changed place of a face that stands in the arena, and its shares."""
        pull = b"".join(self.pulls) if any(map(any, self.pulls)) else b""
        shares = b"".join(self.shares) if any(map(any, self.shares)) else b""
        if not self.own:
            return struct.pack("<h", STANDING | (PULLED if pull else 0)) + b"".join(struct.pack("<3h", *(round(float(v)) for v in p)) for p in self.spots) + pull, shares
        depth, = struct.unpack_from("<h", self.packet, 2)
        away = self.spots[:, 2] - base(true_depth(depth))
        half = max(-2040, min(2040, round(float(away[0])) >> 1))
        return struct.pack("<4h", half << 4 | (PULLED if pull else 0) | STANDING, *(round(float(z)) - 2 * half for z in away[1:])) + pull, shares


EDGES = (0, 1), (2, 3), (0, 2), (1, 3)
APART = 8


def edges_of(faces):
    """Pairs of edges of different faces that meet: (face, corners, face, corners, how far apart)."""
    flat, away = np.array([f.flat for f in faces]), np.array([np.maximum(f.spots[:, 2], 20) for f in faces])
    size = np.linalg.norm(flat[:, 3] - flat[:, 0], axis=1)
    found = []
    for i, a in enumerate(EDGES):
        for j, b in enumerate(EDGES):
            for turned in b, b[::-1]:
                gap = np.abs(flat[:, None, a] - flat[None][:, :, turned]).max((2, 3))
                deep = np.abs(np.log(away[:, None, a] / away[None][:, :, turned])).max(2)
                long = np.linalg.norm(flat[:, a[1]] - flat[:, a[0]], axis=1)
                near = np.minimum(APART, 0.25 * np.minimum(size[:, None], size[None]))
                near = np.minimum(near, 0.34 * np.minimum(long[:, None], long[None]))
                first, second = np.nonzero((gap <= near) & (deep < 0.2))
                found += [(float(gap[x, y]), int(x), a, int(y), turned) for x, y in zip(first, second) if x < y]
    found.sort()
    taken, result = set(), []
    for gap, x, a, y, b in found:
        # An edge has one neighbor on each side.
        if (x, frozenset(a), y) in taken or (y, frozenset(b), x) in taken:
            continue
        taken |= {(x, frozenset(a), y), (y, frozenset(b), x)}
        result.append((x, a, y, b, gap))
    return result


def join(faces, links):
    """Gives the corners at which faces meet one place and one pull."""
    parent = {}

    def root(c):
        while parent.setdefault(c, c) != c:
            c = parent[c]
        return c
    # Two corners of a face never become one, however thin it is.
    members = {}
    for x, a, y, b, _gap in links:
        for p, q in zip(a, b):
            one, other = root((x, p)), root((y, q))
            if one == other:
                continue
            first, second = members.pop(one, {x}), members.pop(other, {y})
            if first & second:
                members[one], members[other] = first, second
                continue
            parent[one] = other
            members[other] = first | second
    groups = collections.defaultdict(list)
    for c in sorted(parent):
        groups[root(c)].append(c)
    strips = {}

    def strip(i):
        while strips.setdefault(i, i) != i:
            i = strips[i]
        return i
    for x, _a, y, _b, _gap in links:
        strips[strip(x)] = strip(y)
    # Only a strip that has both is broken.
    stands = {strip(i) for i in list(strips) if faces[i].kind == STANDING} & {strip(i) for i in list(strips) if faces[i].kind == FACING}
    for group in groups.values():
        if len(group) < 2 or strip(group[0][0]) not in stands:
            continue
        firm = [c for c in group if faces[c[0]].kind == STANDING] or group
        recorded = [c for c in firm if faces[c[0]].own] or [c for c in group if faces[c[0]].own]
        spots = np.array([faces[i].spots[k] for i, k in recorded or firm])
        place = np.round(np.median(spots, 0)) if not recorded else spots[0]
        i, k = (recorded or firm)[0]
        pull, share = faces[i].pulls[k], faces[i].shares[k]
        for i, k in group:
            face = faces[i]
            spot = place.copy()
            if face.own:
                spot[:2] = (face.flat[k] - (160, 120)) * max(place[2], 150) / 300
            if face.kind == FACING or np.abs(face.spots[k] - spot).max() > 0.5 or face.pulls[k] != pull or face.shares[k] != share:
                face.changed = True
                face.spots[k], face.pulls[k], face.shares[k] = spot, pull, share


def strips(job):
    """Joins the faces of the beams of a track again."""
    kind, card, tracks = job
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    if not known:
        return card, {}, 0, 0, b""
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    track = Places(spots, ticks, packets)
    looks, tally = collections.defaultdict(list), collections.Counter()
    for tick in range(ticks):
        first = len(packets[tick])
        rows = collections.defaultdict(list)
        listed = [*zip(packets[tick], track.codes[tick], [True] * first), *zip(track.beside[tick], track.spots[tick], [False] * len(track.beside[tick]))]
        if first and not track.codes[tick]:
            listed = [(None, None, True)] * first + listed
        for number, (packet, code, own) in enumerate(listed):
            if packet is None or packet[0] & 128 or packet[0] in (LINE, PLAIN, DOT):
                continue
            face = Face(packet, code, own, track.shares[tick].get(number))
            face.number = number
            if face.known:
                rows[face.look()].append(face)
        for look, faces in rows.items():
            if 2 <= len(faces) <= 500:
                links = edges_of(faces)
                if links:
                    looks[look].append((tick, faces, links))
    for look, found in looks.items():
        pairs = [(faces[x].kind, faces[y].kind, gap) for _tick, faces, links in found for x, _a, y, _b, gap in links]
        stand = sum(a == b == STANDING for a, b, _gap in pairs)
        if 2 * stand < len(pairs) or 2 * sum(gap > 1.5 for _a, _b, gap in pairs) > len(pairs):
            continue
        for tick, faces, links in found:
            join(faces, links)
            for face in faces:
                if not face.changed:
                    continue
                tally["turned" if face.kind == FACING else "moved"] += 1
                code, shares = face.encode()
                first = len(packets[tick])
                if face.own:
                    track.codes[tick][face.number] = code
                else:
                    track.spots[tick][face.number - first] = code
                track.shares[tick].pop(face.number, None)
                if shares:
                    track.shares[tick][face.number] = shares
    spots = track.encode()
    return card, dict(tally), ticks, len(spots), zstd.compress(spots, 19)


def quarters(faces):
    """Sorts the quarters of glows that turn around one middle: [{side: face}].

    Those of one glow may come from different replays, and then their middles
    and sizes differ a little. The closest find each other first.
    """
    rows = []
    for face in faces:
        out = face.spots[:, :2] - face.hub
        inner = int(np.argmin(np.abs(out).sum(1)))
        size = np.abs(out).max(0)
        if size.max() < 1 or np.abs(out[inner]).max() > 0.04 * size.max() + 2 or size.min() < 0.3 * size.max():
            return []
        # The middle and the size on the screen, and how far away.
        away = max(face.spots[0, 2], 150) / 300
        rows.append((tuple(out[3 - inner] > 0), face.hub / away, size.max() / away, face.spots[0, 2]))
    pairs = []
    for x, (side, middle, size, away) in enumerate(rows):
        for y, (other, its, large, far) in enumerate(rows[:x]):
            gap = np.abs(middle - its).max() / size + abs(size / large - 1) + 0.5 * abs(away / far - 1)
            if side != other and gap < 0.2:
                pairs.append((gap, x, y))
    glows = [{row[0]: face} for row, face in zip(rows, faces)]
    where = list(range(len(faces)))
    for _gap, x, y in sorted(pairs):
        a, b = where[x], where[y]
        if a != b and not glows[a].keys() & glows[b].keys():
            glows[b].update(glows[a])
            where = [b if k == a else k for k in where]
            glows[a] = {}
    return [glow for glow in glows if glow]


def paths(found):
    """Follows the glows of a look from tick to tick: [[(tick, glow)]]."""
    done, open_ends = [], []
    for tick, row in found:
        here = []
        for glow in row:
            face = next(iter(glow.values()))
            away = max(face.spots[0, 2], 150)
            size = np.mean([np.abs(f.spots[:, :2] - f.hub).max() for f in glow.values()])
            here.append((face.hub * 300 / away, size * 300 / away, away, glow))
        done += [path for path in open_ends if path[-1][0] < tick - 4]
        open_ends = [path for path in open_ends if path[-1][0] >= tick - 4]
        pairs = []
        for x, (middle, size, away, _glow) in enumerate(here):
            for y, path in enumerate(open_ends):
                before, (its, large, far) = path[-1][0], path[-1][2]
                # Many flicker: every other tick they are an eighth smaller.
                gap = np.abs(middle - its).max() / size + 0.5 * abs(np.log(size / large)) + abs(np.log(away / far))
                if before < tick and gap < 0.35 + 0.05 * (tick - before):
                    pairs.append((gap + 0.1 * (tick - before), x, y))
        used, taken = set(), set()
        for _gap, x, y in sorted(pairs):
            if x not in used and y not in taken:
                used.add(x)
                taken.add(y)
                open_ends[y].append((tick, here[x][3], here[x][:3]))
        open_ends += [[(tick, row[3], row[:3])] for x, row in enumerate(here) if x not in used]
    return [[(tick, glow) for tick, glow, _look in path] for path in done + open_ends]


WINDOW = 12
LOST = 40


def plain(way):
    """Whether a pull is one that an effect has, not one that fits by chance.

    Where the opponent hardly moves, one and a quarter times its place of two
    seconds ago can fit as well as its place of now.
    """
    (share, ago), _sides = way[0][:2], way[1]
    return share == BY_PLACE or share & 31 <= 17 and ago <= 24


def steady_pulls(found):
    """Gives a glow the pull that it has most of the time around a tick.

    How much it goes along with the opponent changes on its way there, but does
    not jump to nothing and back. All quarters go along alike.
    """
    for path in paths(found):
        ways = []
        for _tick, glow in path:
            votes = collections.Counter((face.pulls[0], face.shares[0]) for face in glow.values())
            ways.append(max(votes, key=lambda way: (plain(way), votes[way], way[0][0] & 31)))
        sound = [plain(way) for way in ways]

        def nearest(tick, row):
            return ways[min(row, key=lambda k: abs(path[k][0] - tick))]

        # A pull that fits by chance gives way to a sound one close by.
        chosen = list(ways)
        for i, (tick, _glow) in enumerate(path):
            near = [k for k in range(len(path)) if sound[k] and abs(path[k][0] - tick) <= WINDOW]
            if not sound[i] and len(near) >= 3:
                chosen[i] = nearest(tick, near)
        ways = chosen
        sound = [plain(way) for way in ways]
        shares = [None if way[0][0] == BY_PLACE or not fine else way[0][0] & 31 for way, fine in zip(ways, sound)]
        # What goes along before and after goes along in between.
        chosen = list(ways)
        for i, (tick, _glow) in enumerate(path):
            sides = [[k for k in row if shares[k] is not None and abs(path[k][0] - tick) <= LOST] for row in (range(i), range(i + 1, len(path)))]
            if shares[i] is None or not all(sides):
                continue
            high = min(max(shares[k] for k in row) for row in sides)
            lasting = min(sum(shares[k] >= high - 2 for k in row) for row in sides)
            if shares[i] <= high - 4 and lasting >= 3:
                chosen[i] = nearest(tick, [k for row in sides for k in row if shares[k] >= high - 2])
        ways = chosen
        shares = [None if way[0][0] == BY_PLACE or not plain(way) else way[0][0] & 31 for way in ways]
        for i, (tick, glow) in enumerate(path):
            near = [k for k in range(len(path)) if abs(path[k][0] - tick) <= WINDOW and shares[k] is not None]
            way = ways[i]
            if len(near) >= 5 and shares[i] is not None:
                usual = float(np.median([shares[k] for k in near]))
                fits = [k for k in near if abs(shares[k] - usual) < 4]
                if abs(shares[i] - usual) >= 4 and fits:
                    way = nearest(tick, fits)
            for face in glow.values():
                if (face.pulls[0], face.shares[0]) != way:
                    face.pulls, face.shares, face.changed = [way[0]] * 4, [way[1]] * 4, True


def adopt(glow, others):
    """Quarters of a glow that nothing told to belong to it."""
    for side, face in list(glow.items()):
        over = not side[0], not side[1]
        if over in glow:
            continue
        packet, code, shares = mirrored(face)
        there = Face(packet, code, False, shares)
        room = 0.1 * np.ptp(there.flat, 0).max() + 2
        for k, (flat, number, own, packet) in enumerate(others):
            if np.abs(flat - there.flat).max() < room:
                there.packet, there.own, there.number, there.changed = packet, own, number, True
                glow[over] = there
                del others[k]
                break


def round_place(face):
    """Where a quarter of a glow is, with its middle and its pull."""
    pull = face.pulls[0] if any(face.pulls[0]) else b""
    flags = FACING | AROUND | (PULLED if pull else 0)
    middle = struct.pack("<2h", *(round(float(v)) for v in face.hub))
    if not face.own:
        return struct.pack("<h", flags) + b"".join(struct.pack("<3h", *(round(float(v)) for v in p)) for p in face.spots) + middle + pull
    depth, = struct.unpack_from("<h", face.packet, 2)
    half = max(-2040, min(2040, round(float(face.spots[0, 2]) - base(true_depth(depth))) >> 1))
    return struct.pack("<h", half << 4 | flags) + middle + pull


def mirrored(face):
    """The opposite quarter of a glow, as a packet beside the picture."""
    head, = struct.unpack_from("<h", face.packet, 2)
    packet = bytearray(face.packet)
    for k in range(4):
        struct.pack_into("<2h", packet, 7 + 9 * k, 0, 0)
    hub = np.round(face.hub)
    spots = face.spots.copy()
    spots[:, :2] = 2 * hub - spots[:, :2]
    pull = face.pulls[0] if any(face.pulls[0]) else b""
    code = struct.pack("<h", FACING | AROUND | (PULLED if pull else 0))
    code += b"".join(struct.pack("<3h", *(round(float(v)) for v in p)) for p in spots) + struct.pack("<2h", *map(int, hub)) + pull
    return bytes(packet), code, face.shares[0] if any(face.shares[0]) else b""


def glows(job):
    """Adds the quarters that a glow lacks because none of the replays had them."""
    kind, card, tracks = job
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    if not known:
        return card, {}, 0, 0, b""
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    track = Places(spots, ticks, packets)
    looks, strange = collections.defaultdict(list), collections.defaultdict(list)
    for tick in range(ticks):
        rows = collections.defaultdict(list)
        listed = [*zip(packets[tick], track.codes[tick] or [struct.pack("<h", 0)] * len(packets[tick]), [True] * len(packets[tick])),
                  *zip(track.beside[tick], track.spots[tick], [False] * len(track.beside[tick]))]
        for number, (packet, code, own) in enumerate(listed):
            head, = struct.unpack_from("<h", code)
            if packet[0] & 128 or packet[0] in (LINE, PLAIN, DOT) or head == REPLACED:
                continue
            look = packet[0], packet[1], packet[4:7], packet[31:34]
            if head & 3 != FACING or not head & AROUND:
                # A quarter whose middle is not known is no missing one.
                face = Face(packet, code, own, None) if head & 3 in (FACING, STANDING) else None
                if own or face:
                    strange[tick, look].append((face.flat if face else np.array([struct.unpack_from("<2h", packet, 7 + 9 * k) for k in range(4)], float), number, own, packet))
                continue
            face = Face(packet, code, own, track.shares[tick].get(number))
            face.number = number
            rows[look].append(face)
        for look, faces in rows.items():
            looks[look].append((tick, quarters(faces)))
    tally = collections.Counter()
    for look, found in looks.items():
        count = collections.Counter(len(glow) for _tick, row in found for glow in row)
        if not count[4] or count[4] < 2 * (count[1] + count[2] + count[3]):
            tally["others"] += count[1] + count[2] + count[3]
            continue
        for tick, row in found:
            for glow in row:
                if 1 < len(glow) < 4:
                    adopt(glow, strange[tick, look])
        steady_pulls(found)
        for tick, row in found:
            for face in (face for glow in row for face in glow.values() if face.changed):
                part, number = (track.codes, face.number) if face.own else (track.spots, face.number - len(packets[tick]))
                part[tick][number] = round_place(face)
                track.shares[tick].pop(face.number, None)
                if any(face.shares[0]):
                    track.shares[tick][face.number] = face.shares[0]
                tally["pulled"] += 1
        for tick, row in found:
            for glow in row:
                for side, face in list(glow.items()) if len(glow) < 4 else []:
                    if (not side[0], not side[1]) in glow:
                        continue
                    packet, code, shares = mirrored(face)
                    flat = Face(packet, code, False, None).flat
                    room = 0.1 * np.ptp(flat, 0).max() + 2
                    if any(np.abs(other - flat).max() < room for other, *_rest in strange[tick, look]):
                        tally["known"] += 1
                        continue
                    if shares:
                        track.shares[tick][len(packets[tick]) + len(track.beside[tick])] = shares
                    track.beside[tick].append(packet)
                    track.spots[tick].append(code)
                    tally["added"] += 1
        tally["whole"] += count[4]
        tally["broken"] += count[1] + count[2] + count[3]
    spots = track.encode()
    return card, dict(tally), ticks, len(spots), zstd.compress(spots, 19) if tally["added"] or tally["pulled"] else b""


def reaches(track, packets):
    """How far every light of a track is from the camera: bank, kind and shading -> distances."""
    found = collections.defaultdict(list)
    for own, codes, beside, spots in zip(packets, track.codes, track.beside, track.spots):
        for packet, code in [*zip(own, codes), *zip(beside, spots)]:
            head, = struct.unpack_from("<h", code)
            kind = head & 3
            if head == REPLACED or kind not in (FACING, STANDING) or packet[0] & 127 in (LINE, DOT):
                continue
            count = 3 if packet[0] & 128 or packet[0] == PLAIN else 4
            if len(code) >= 2 + 6 * count:
                away = [struct.unpack_from("<h", code, 6 + 6 * k)[0] for k in range(count)]
            else:
                depth, = struct.unpack_from("<h", packet, 2)
                first = base(true_depth(depth)) + 2 * (head >> 4)
                away = [first, *(first + v for v in struct.unpack_from("<%dh" % (count - 1), code, 2))] if kind == STANDING else [first]
            found[packet[0] & 127 | kind << 8 | (1024 if packet[4:7] == b"\x80\x80\x80" else 0)].append(min(away))
    return found


def verdict(away):
    """Whether lights end before the camera: True, False, or None if none came near.

    With it how many of them came near.
    """
    away = np.array(away)
    up_to, closer = int(((away >= 146) & (away < 200)).sum()), int((away < 146).sum())
    if closer <= up_to // 50:
        return (True if up_to >= 10 else None), closer, up_to
    return False, closer, up_to


def verdicts(job):
    """The verdicts on all lights of a track by themselves: {look: verdict}."""
    kind, card, tracks = job
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    if not known:
        return {}
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    return {look: verdict(away)[0] for look, away in reaches(Places(spots, ticks, packets), packets).items()}


def habits(rows):
    """Which kinds of light nearly always end before the camera, over all cards."""
    counts = collections.defaultdict(collections.Counter)
    for row in rows:
        for look, end in row.items():
            if end is not None:
                counts[look & 1023][end] += 1
    return {look for look, count in counts.items() if count[True] >= 4 and count[True] >= 3 * count[False]}


def nearest(job):
    """Notes which lights of a track the original leaves out close to the camera."""
    kind, card, tracks, usual = job
    keys, places, _tag = NAMES[kind]
    ticks, raw = read(tracks / keys, card, zlib.decompress)
    known, spots = read(tracks / places, card, zstd.decompress)
    if not known:
        return card, 0, 0, b"", b""
    table = struct.unpack_from("<%dI" % (ticks + 1), raw)
    start = 4 * (ticks + 1)
    packets = [split(raw, start + table[t], start + table[t + 1]) for t in range(ticks)]
    track = Places(spots, ticks, packets)
    cuts, on = [], 0
    for look, away in sorted(reaches(track, packets).items()):
        end, closer, up_to = verdict(away)
        # Where none came near, or only a stray one, a light does what its
        # kind does with the other cards. All bolts of lightning end.
        if end is None and look & 1024 and look & 127 in BOLTS or look & 1023 in usual and closer <= up_to // 20:
            end = True
        if end:
            cuts.append(look)
        on += end is False
    track.cuts = struct.pack("<%dH" % len(cuts), *cuts)
    spots = track.encode()
    return card, len(cuts), on, ticks, len(spots), zstd.compress(spots, 19)


def work(job):
    kind, path, tracks = job
    card = int(path.stem[1:])
    ticks, raw, spots, tally = add(kind, card, pickle.loads(zlib.decompress(path.read_bytes())), tracks)
    return card, tally, (ticks, (raw, zlib.compress(raw, 9)), (spots, zstd.compress(spots, 19)))


def store(source, target, news):
    """Writes a file of tracks again with some of them replaced."""
    source = source.read_bytes()
    head, blocks, at = bytearray(source[:4 + 16 * CARDS]), [], 4 + 16 * CARDS
    for card in range(CARDS):
        ticks, size, start, stored = struct.unpack_from("<4I", source, 4 + 16 * card)
        block = source[start:start + stored] if ticks else b""
        if card in news:
            ticks, size, block = news[card]
        if ticks:
            struct.pack_into("<4I", head, 4 + 16 * card, ticks, size, at, len(block))
            blocks.append(block)
            at += len(block)
    target.write_bytes(head + b"".join(blocks))


def hand_on(options, kind):
    """Copies the packets, which a step that only changes places leaves alone."""
    name = NAMES[kind][0]
    if options.output.resolve() != options.tracks.resolve():
        (options.output / name).write_bytes((options.tracks / name).read_bytes())


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("strikes", type=Path, nargs="?")
    parser.add_argument("replies", type=Path, nargs="?")
    parser.add_argument("--flashes", action="store_true")
    parser.add_argument("--unlit", action="store_true")
    parser.add_argument("--strips", action="store_true")
    parser.add_argument("--glows", action="store_true")
    parser.add_argument("--nearest", action="store_true")
    parser.add_argument("--tracks", type=Path, default=CONTROLS)
    parser.add_argument("-o", "--output", type=Path, required=True)
    options = parser.parse_args()
    if options.flashes:
        for kind in NAMES:
            with ProcessPoolExecutor(8) as pool:
                found = [row for row in pool.map(flashes, [(kind, card, options.tracks) for card in range(1, CARDS)], chunksize=8) if row[1]]
            print(kind, {card: count for card, count, _block, _size in found}, flush=True)
            name = NAMES[kind][1]
            ticks = {card: read(options.tracks / name, card, zstd.decompress)[0] for card, _count, _block, _size in found}
            store(options.tracks / name, options.output / name, {card: (ticks[card], size, block) for card, _count, block, size in found})
        return
    if options.strips or options.glows:
        for kind in NAMES:
            with ProcessPoolExecutor(8) as pool:
                found = [row for row in pool.map(strips if options.strips else glows, [(kind, card, options.tracks) for card in range(1, CARDS)], chunksize=4) if row[-1] and row[1]]
            print(kind, {row[0]: row[1] for row in found}, flush=True)
            name = NAMES[kind][1]
            store(options.tracks / name, options.output / name, {card: (ticks, size, block) for card, _tally, ticks, size, block in found})
            hand_on(options, kind)
        return
    if options.nearest:
        with ProcessPoolExecutor(8) as pool:
            usual = habits(pool.map(verdicts, [(kind, card, options.tracks) for kind in NAMES for card in range(1, CARDS)], chunksize=8))
        for kind in NAMES:
            with ProcessPoolExecutor(8) as pool:
                found = [row for row in pool.map(nearest, [(kind, card, options.tracks, usual) for card in range(1, CARDS)], chunksize=8) if row[-1]]
            print(kind, len(found), "tracks,", sum(row[1] for row in found), "lights that end before the camera,", sum(row[2] for row in found), "that go on", flush=True)
            name = NAMES[kind][1]
            store(options.tracks / name, options.output / name, {card: (ticks, size, block) for card, _cuts, _on, ticks, size, block in found})
            hand_on(options, kind)
        return
    if not options.strikes or not options.replies:
        parser.error("the measurements are missing")
    for kind, folder in ("strike", options.strikes), ("reply", options.replies):
        news = {}
        paths = sorted(folder.glob("[sr][0-9]*.pz"), key=lambda path: -path.stat().st_size)
        with ProcessPoolExecutor(8) as pool:
            for card, tally, new in pool.map(unlit if options.unlit else work, [(kind, path, options.tracks) for path in paths]):
                news[card] = new
                print(kind, card, tally, flush=True)
        for i, name in enumerate(NAMES[kind][:2]):
            store(options.tracks / name, options.output / name, {card: (new[0], len(new[1 + i][0]), new[1 + i][1]) for card, new in news.items()})


if __name__ == "__main__":
    main()
