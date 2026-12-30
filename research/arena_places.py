#!/usr/bin/env python3
"""Where the lights of the attacks stand in the arena.

`impact_keys.fmfx` and `counter_keys.fmfx` hold the packets of every attack
and counterattack as one recorded camera saw them, each with a single depth.
For a battle that looks at them through another camera this tool adds how far
away every corner was, what the recorded camera did not show, and how much of
it goes along with the opponent.

    arena_places.py strike|reply MEASURES... -o app/controls/impact_places.fmfx

MEASURES are folders of private measurements, the last one with a card counts.
Each is a compressed pickle that the private harness writes: it plays the recorded
battle again with the same random numbers under three cameras, which gives
every corner a place, and twice more with an opponent that the effect is told
to be somewhere else, which gives what follows it and since when.

    card, ticks   the recording
    fresh         ticks that no replay repeats, because other random numbers
                  were drawn; `extra` then holds all lights of the replay
    at            tick -> step of the battle, counted from the launch
    centers       step -> middles of the attacker and of the defender
    z             tick -> for each packet None or (kind, distance of each
                  corner less four times its depth, what it turns around)
    along         tick -> for each packet None or [(share, steps ago, share of
                  the height), ...]
    box           width, height, depth and largest side of the opponent if the
                  effect spreads over it, or None; then also
    rooms, roomx  tick -> for each packet, and each packet beside the picture,
                  None or how far a corner goes with each side of that box
    extra         tick -> packets beside the picture: (bank, mode, depth, kind,
                  corners, texture places, colors, along, turns around)

Where a replay with other random numbers replaces the lights, it is brought in
step with the pictures that the recording held while it drew much.

Kinds: 0 is not known, 1 turns to the camera, 2 stands in the arena, 3 lies on
the screen. The corners of 0 and 3 are given on the screen.
Nothing of the game is in this file, only numbers go through it.
"""
import argparse
import collections
import pickle
import struct
import zlib
from compression import zstd  # Python 3.14
from multiprocessing import Pool
from pathlib import Path

import numpy as np

CARDS = 723
UNKNOWN, FACING, STANDING, GLASS = 0, 1, 2, 3
WIDENED = 1 << 31  # some of the lights spread over the opponent's box
PULLED, AROUND = 4, 8
REPLACED = 4  # not shown; the lights beside it take its place
KEPT = 95, 96, 100, 117  # lights of the monsters, dots (see arena_shards.py) and a backdrop
BEHIND = 4000  # from this depth on a packet lies behind all else
BY_PLACE = 255  # goes along the more the closer it is to the opponent
KEYS = {"strike": "impact_keys.fmfx", "reply": "counter_keys.fmfx"}
CONTROLS = Path(__file__).resolve().parent.parent / "app" / "controls"


def corners(bank):
    return 2 if bank == 0 else 3 if bank & 128 or bank == 97 else 4


def true_depth(depth):
    """Tiles with a palette of their own keep one bit more in the depth."""
    if depth >= 0x4000:
        depth -= 0x4000
        if depth >= 0x2000:
            depth -= 0x4000
    return depth


def base(depth):
    """What the distances are listed from."""
    depth = true_depth(depth)
    return 0 if depth >= BEHIND else 4 * depth


class Track:
    """The packets of one card in a *_keys.fmfx file."""

    def __init__(self, path, card):
        with open(path, "rb") as file:
            file.seek(4 + 16 * card)
            self.ticks, size, start, length = struct.unpack("<4I", file.read(16))
            file.seek(start)
            self.data = zlib.decompress(file.read(length)) if self.ticks else b""
        self.base = 4 * (self.ticks + 1)

    def looks(self, tick):
        """The packets as they are."""
        first, last = struct.unpack_from("<2I", self.data, 4 * tick)
        at, result = self.base + first, []
        while at < self.base + last:
            result.append(self.data[at:at + (18 if self.data[at] == 0 else 40)])
            at += len(result[-1])
        return result

    def packets(self, tick):
        first, last = struct.unpack_from("<2I", self.data, 4 * tick)
        at, result = self.base + first, []
        while at < self.base + last:
            bank, _mode, depth = struct.unpack_from("<BBh", self.data, at)
            step = 7 if bank == 0 else 9
            result.append((bank, depth, [struct.unpack_from("<2h", self.data, at + 7 + step * i) for i in range(corners(bank))]))
            at += 18 if bank == 0 else 40
        return result


def project(spots):
    large = np.minimum(300 / np.maximum(spots[:, 2], 1), 2.0)
    return np.column_stack([160 + spots[:, 0] * large, 120 + spots[:, 1] * large])


def is_flat(spots):
    return np.ptp(spots[:, 2]) < 0.12 * max(np.ptp(spots[:, 0]), np.ptp(spots[:, 1]), 40)


def surfaces(items):
    """Pieces that seem to turn to the camera but are part of a larger shape.

    A shock wave is a dome of up to 128 faces. One of them alone looks much like
    a glow, so it can be taken for one. Faces share their edges, though, and
    many that do so at different distances are no glow. Nor are the two halves
    of a ray, side by side. items as in whole_glows.
    """
    where, met = collections.defaultdict(list), collections.defaultdict(set)
    cells = {}
    for i, (bank, flat, spots, _faces, hub) in enumerate(items):
        if spots is None or hub is not None or bank in (0, 97, 98, 99) or len(flat) < 3 or np.abs(flat).max() > 1015:
            continue
        cells[i] = {(int(round(x)), int(round(y))) for x, y in flat}
        shared = collections.defaultdict(lambda: (set(), set()))
        for x, y in cells[i]:
            for near in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                for j in where.get((bank,) + near, ()):
                    shared[j][0].add((x, y))
                    shared[j][1].add(near)
        for j, ends in shared.items():
            # Two corners each, and not two that are nearly the same.
            if all(np.ptp(np.array(list(end)), 0).max() > 2 for end in ends):
                met[i].add(j)
                met[j].add(i)
        for x, y in cells[i]:
            where[bank, x, y].append(i)
    seen, result = set(), set()
    for i in list(met):
        if i in seen:
            continue
        parts = [i]
        seen.add(i)
        for j in parts:
            for k in met[j] - seen:
                seen.add(k)
                parts.append(k)
        facing = [j for j in parts if items[j][3]]
        for j in facing:
            width, height = np.ptp(items[j][1], 0)
            if max(width, height) > 2.6 * min(width, height) or _slanted(items[j][1]):
                result.add(j)
        if len(parts) < 10 or not facing or len(set().union(*(cells[j] for j in parts))) < 12:
            continue
        away = [float(items[j][2][:, 2].mean()) for j in parts]
        if len(parts) - len(facing) > 0.3 * len(parts) or np.std(away) > 0.01 * abs(np.median(away)):
            result.update(facing)
    return result


def _slanted(flat):
    """Whether a piece is much longer than wide, whichever way it lies."""
    if len(flat) != 4:
        return False
    one = np.linalg.norm(flat[0] - flat[1]) + np.linalg.norm(flat[2] - flat[3])
    other = np.linalg.norm(flat[0] - flat[2]) + np.linalg.norm(flat[1] - flat[3])
    return max(one, other) > 2.6 * min(one, other)


def whole_glows(items):
    """A glow of two or four parts that meet turns as one.

    items: (bank, corners on the screen, corners before the camera or None,
    whether it may face the camera, what it was found to turn around).
    Returns {item: (x, y, distance)}.
    """
    where = collections.defaultdict(list)
    link, size = collections.defaultdict(set), {}
    for i, (bank, flat, spots, faces, _hub) in enumerate(items):
        if spots is not None and not faces:
            continue  # a ray that ends in the glow
        if bank in (0, 97, 98, 99) or len(flat) != 4 or np.abs(flat).max() > 1015 or np.ptp(flat, 0).max() < 6:
            continue
        size[i] = np.ptp(flat, 0)
        if size[i].max() > 2.6 * size[i].min() or _slanted(flat):
            continue  # a thin ray; a quarter is square, a half twice as long
        points = [(int(round(x)), int(round(y))) for x, y in flat]
        for x, y in points:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    for j in where.get((bank, x + dx, y + dy), ()):
                        if np.abs(size[i] - size[j]).max() <= 3 + 0.15 * size[i].max():
                            link[i].add(j)
                            link[j].add(i)
        for x, y in points:
            where[bank, x, y].append(i)
    seen, result = set(), {}
    for i in size:
        # Most come as four in a row that meet in the middle.
        parts = range(i, i + 4)
        if any(j not in size or j in seen or items[j][0] != items[i][0] or np.abs(size[j] - size[i]).max() > 3 for j in parts):
            continue
        flat = np.concatenate([items[j][1] for j in parts])
        middle = (flat.min(0) + flat.max(0)) / 2
        if np.abs(np.ptp(flat, 0) - 2 * size[i]).max() > 4 or any(np.abs(items[j][1] - middle).max(1).min() > 2.5 for j in parts):
            continue
        glow = _whole(items, list(parts))
        if glow is not None:
            result.update(dict.fromkeys(parts, glow))
            seen.update(parts)
    for i in list(link):
        if i in seen:
            continue
        parts = [i]
        seen.add(i)
        for j in parts:
            for k in link[j] - seen:
                seen.add(k)
                parts.append(k)
        # Glows over each other come one after the other.
        parts.sort()
        layers = [parts[k:k + 4] for k in range(0, len(parts), 4)] if len(parts) % 4 == 0 else [parts]
        for layer in layers:
            glow = _whole(items, layer)
            if glow is not None:
                result.update(dict.fromkeys(layer, glow))
    return result


def _whole(items, parts):
    """The middle of a glow that has these parts, or None if they are none."""
    good = [j for j in parts if items[j][2] is not None and items[j][3]]
    if len(parts) not in (2, 4) or len(good) * 2 < len(parts):
        return None
    flat = np.concatenate([items[j][1] for j in parts])
    extent = np.ptp(flat, 0)
    if max(extent) > 2.2 * min(extent):
        return None
    if len(parts) == 4 and max(np.ptp(items[j][1], 0).max() for j in parts) > 0.7 * max(extent):
        return None  # four that lie on each other
    middle = (flat.min(0) + flat.max(0)) / 2
    near = [float(items[j][4][2]) for j in parts if items[j][4] is not None
            and np.abs(project(np.array([items[j][4]]))[0] - middle).max() < 4 + 0.04 * max(extent)]
    away = near or [float(items[j][2][:, 2].mean()) for j in good]
    z = float(np.median(away))
    if max(away) - min(away) > max(24, 0.3 * z):
        return None
    scale = max(z, 150) / 300
    return (middle[0] - 160) * scale, (middle[1] - 120) * scale, z


def chained(open_ends, standing):
    """Distances for pieces that no second camera showed, mostly close to it.

    A ray that comes towards the camera is drawn in parts. What meets a part
    that is known in two corners goes on from there, up to the distance that
    its depth tells. open_ends: {item: (bank, corners, 4 x depth)}.
    standing: [(bank, corners, distances)]. Returns {item: distances}.
    """
    ends, result = {}, {}

    def add(bank, flat, away):
        for (x, y), z in zip(flat, away):
            ends[bank, int(round(x)), int(round(y))] = float(z)

    for piece in standing:
        add(*piece)
    for i, (bank, flat, near) in sorted(open_ends.items(), key=lambda e: -e[1][2]):
        if bank in (0, 97) or np.abs(flat).max() > 1015 or np.ptp(flat, 0).max() < 2:
            continue
        away = [next((ends[k] for dx in (0, -1, 1) for dy in (0, -1, 1) if (k := (bank, int(round(x)) + dx, int(round(y)) + dy)) in ends), None) for x, y in flat]
        met = [z for z in away if z is not None]
        if len(met) < 2 or len(met) < len(away) and np.mean(met) < near + 30:
            continue
        result[i] = np.array([near if z is None else z for z in away], float)
        add(bank, flat, result[i])
    return result


class Mesh:
    """The standing pieces of a tick. Corners in which they meet are one.

    items: (bank, corners on the screen, distances, pulls or None, shares of
    the opponent's box or None) or None.
    spots: what the corners are, by number; member[item]: the numbers of its
    corners; wide: how far each goes with the width, height and depth of the
    opponent; pulls: (share, steps ago, share of the height) by number, where
    the share is None if it depends on how close the corner is to the opponent.
    """

    def __init__(self, items, usually):
        self.spots, self.pulls, self.member, self.pieces = [], [], {}, []
        self.alone, self.banks, self.wide = [], [], []
        where, tugs = collections.defaultdict(list), []
        for i, item in enumerate(items):
            if item is None:
                continue
            bank, flat, away, along, room = item
            single = bank in (0, 97) or np.abs(flat).max() > 1015
            numbers = []
            for k, (x, y) in enumerate(flat):
                z, found = float(away[k]), None
                cell = (int(round(x)), int(round(y)))
                for near in ((bank, cell[0] + dx, cell[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)) if not single else ():
                    for g in where.get(near, ()):
                        if found is None and g not in numbers and abs(self.alone[g][0] - z) < 0.2 * abs(z) + 10:
                            found = g
                if found is None:
                    found = len(self.spots)
                    self.spots.append((float(x), float(y)))
                    self.alone.append([])
                    self.banks.append(bank)
                    self.wide.append([])
                    tugs.append([])
                    if not single:
                        where[(bank,) + cell].append(found)
                self.alone[found].append(z)
                if along and len(along) == len(flat) and along[k][0] <= 1.05:
                    tugs[found].append(along[k])
                if room:
                    self.wide[found].append(room[k if len(room) == len(flat) else 0])
                numbers.append(found)
            self.member[i] = numbers
            self.pieces.append(numbers)
        away = [4.0 * round(np.median(z) / 4) for z in self.alone]
        self.spots = [np.array([(x - 160) * max(z, 150) / 300, (y - 120) * max(z, 150) / 300, z]) for (x, y), z in zip(self.spots, away)]
        self.pulls = [sorted(t)[len(t) // 2] if t else None for t in tugs]
        self.wide = [np.median(w, 0) if w else None for w in self.wide]
        self._settle(usually)

    def gap(self, a, b):
        return float(np.linalg.norm(self.spots[a] - self.spots[b]))

    def ends(self, numbers):
        """The two short sides of a long piece, or None."""
        if len(numbers) != 4:
            return None
        a, b, c, d = numbers
        one, other = self.gap(a, b) + self.gap(c, d), self.gap(a, c) + self.gap(b, d)
        if one > 1.5 * other:
            return (a, c), (b, d)
        if other > 1.5 * one:
            return (a, b), (c, d)
        return None

    def _shapes(self, least=10):
        """The corners of all pieces that hang together, for each such group."""
        meets = collections.defaultdict(list)
        for i, numbers in enumerate(self.pieces):
            for g in set(numbers):
                meets[g].append(i)
        seen = set()
        for i in range(len(self.pieces)):
            if i in seen:
                continue
            group = [i]
            seen.add(i)
            for j in group:
                for g in self.pieces[j]:
                    for k in meets[g]:
                        if k not in seen:
                            seen.add(k)
                            group.append(k)
            if len(group) >= least:
                yield {g for j in group for g in self.pieces[j]}

    def _settle(self, usually):
        """A beam is as wide as a stroke: both sides of it go the same way."""
        sides = [side for numbers in self.pieces for side in self.ends(numbers) or ()]
        for _ in range(3):
            for a, b in sides:
                p, q = self.pulls[a], self.pulls[b]
                if p is None or q is None:
                    self.pulls[a] = self.pulls[b] = p or q
                elif abs(p[1] - q[1]) > 5 or abs(p[2] - q[2]) > 0.3:
                    self.pulls[a] = self.pulls[b] = p if p[1] < q[1] else q
        self._straighten()
        for corners in self._shapes():
            # A shape that moves as a whole keeps its form.
            known = [self.pulls[g] for g in corners if self.pulls[g] is not None]
            if known:
                low, high = np.percentile([p[0] for p in known], (10, 90))
                if high - low < 0.3:
                    whole = middle_of([(min(p[0], 1.0),) + p[1:] for p in known])
                    for g in corners:
                        self.pulls[g] = whole
        # What nothing tells goes on from the piece before.
        for _ in range(8):
            changed = False
            for numbers in self.pieces:
                known = [g for g in numbers if self.pulls[g] is not None]
                for g in numbers:
                    if self.pulls[g] is None and known:
                        share, ago, height = self.pulls[min(known, key=lambda k: self.gap(g, k))]
                        self.pulls[g] = (share if share is not None and (share > 0.95 or share == 0) else None, ago, height)
                        changed = True
            if not changed:
                break
        self.pulls = [usually(bank) if pull is None else pull for bank, pull in zip(self.banks, self.pulls)]

    def _straighten(self):
        """Rays that go straight in the recording do so with any opponent.

        How far a joint goes along then grows evenly from the start of the ray.
        Small errors of the measurement would bend it.
        """
        across = {}

        def same(g):
            while across.get(g, g) != g:
                g = across[g]
            return g

        parts = []
        for numbers in self.pieces:
            pair = self.ends(numbers)
            if pair:
                for a, b in pair:
                    across[same(a)] = same(b)
                parts.append((pair[0][0], pair[1][0]))
        joints, corners = collections.defaultdict(set), collections.defaultdict(list)
        for g in {g for numbers in self.pieces for g in numbers}:
            corners[same(g)].append(g)
        for a, b in parts:
            a, b = same(a), same(b)
            if a != b:
                joints[a].add(b)
                joints[b].add(a)
        middle = {a: np.mean([self.spots[g] for g in corners[a]], 0) for a in joints}
        share = {}
        for a in joints:
            known = [self.pulls[g] for g in corners[a] if self.pulls[g] is not None]
            if any(p[0] is None for p in known):
                return
            if known:
                share[a] = float(np.mean([min(p[0], 1.0) for p in known]))
        seen = set()
        for a in sorted(joints):
            if a in seen:
                continue
            group = [a]
            seen.add(a)
            for b in group:
                for c in joints[b] - seen:
                    seen.add(c)
                    group.append(c)
            if len(group) < 3:
                continue
            hub = max(group, key=lambda b: len(joints[b]))
            if len(joints[hub]) < 3:
                tips = [b for b in group if len(joints[b]) == 1 and b in share]
                if not tips:
                    continue
                hub = min(tips, key=share.get)
            if hub not in share:
                continue
            for first in joints[hub]:
                ray, long, before, at = [], 0.0, hub, first
                straight = middle[first] - middle[hub]
                straight = straight / max(1e-6, np.linalg.norm(straight))
                while at is not None:
                    step = middle[at] - middle[before]
                    if np.dot(step, straight) < 0.97 * np.linalg.norm(step):
                        ray = []  # it bends
                        break
                    long += float(np.linalg.norm(step))
                    ray.append((at, long))
                    on = joints[at] - {before, hub}
                    if len(on) > 1:
                        ray = []
                        break
                    before, at = at, next(iter(on), None)
                known = [(b, d) for b, d in ray if b in share]
                if len(ray) < 2 or not known:
                    continue
                slope = sum(d * (share[b] - share[hub]) for b, d in known) / sum(d * d for _b, d in known)
                off = np.sqrt(np.mean([(share[hub] + slope * d - share[b]) ** 2 for b, d in known]))
                if off > 0.2:
                    continue
                told = [self.pulls[g] for b, _d in known for g in corners[b] if self.pulls[g] is not None and self.pulls[g][0] > 0.1]
                _share, ago, height = middle_of([(p[1], p[1], p[2]) for p in told]) if told else (0, 0, 1)
                for b, d in ray:
                    for g in corners[b]:
                        self.pulls[g] = min(1.0, max(0.0, share[hub] + slope * d)), ago, height
                for g in corners[hub]:
                    if self.pulls[g] is None or self.pulls[g][0] < 0.2:
                        self.pulls[g] = share[hub], self.pulls[g][1] if self.pulls[g] else 0, 1

    def beyond(self, i, most=6):
        """How a beam that ends close to the camera goes on behind it.

        Yields the corners of the parts that the recorded camera cut off, in
        the order of the piece, whose looks each corner has and how far it goes
        with the size of the opponent. The share of the pull falls evenly along a
        beam and is nothing where the beam begins.
        """
        numbers = self.member[i]
        ends = self.ends(numbers)
        if ends is None:
            return
        near, far = sorted(ends, key=lambda side: self.spots[side[0]][2] + self.spots[side[1]][2])
        close = (self.spots[near[0]][2] + self.spots[near[1]][2]) / 2
        step = (self.spots[far[0]][2] + self.spots[far[1]][2]) / 2 - close
        if step < 60 or close > step + 20:
            return
        bank = self.banks[numbers[0]]
        for other in self.pieces:
            if other is not numbers and near[0] in other and near[1] in other:
                return
        known = [(self.spots[g][2], p[0]) for g, p in enumerate(self.pulls) if self.banks[g] == bank and p[0] is not None and 0.15 < p[0] < 0.97 and p[1] < 8]
        if len(known) < 6 or np.ptp([k[0] for k in known]) < 100:
            return
        slope, start = np.polyfit(*zip(*known), 1)
        if slope <= 0:
            return
        spots = {g: self.spots[g] for g in numbers}
        for _ in range(min(most, int(np.ceil((close + start / slope) / step)))):
            ahead = {n: 2 * spots[n] - spots[f] for n, f in zip(near, far)}
            spots = ahead | {f: spots[n] for n, f in zip(near, far)}
            yield [spots[g] for g in numbers], [numbers.index(g if g in near else near[far.index(g)]) for g in numbers], [self.wide[g if g in near else near[far.index(g)]] for g in numbers]


def calm(own, along, beside):
    """What a measurement tells a little differently for lights of a kind.

    Lights of one texture that were launched within a few steps go together:
    they take the middle of their steps, and the usual share of the height.
    Returns the pulls of the recorded packets and the packets beside them.
    """
    kinds = collections.defaultdict(list)
    for bank, pull in [(p[0] & 127, a) for p, a in zip(own, along)] + [(b[0], b[7]) for b in beside]:
        kinds[bank].extend(p for p in pull or () if p[0] > 0)
    steps, heights = {}, {}
    for bank, pulls in kinds.items():
        if not pulls:
            continue
        group = []
        for ago in sorted(int(p[1]) for p in pulls) + [1 << 20]:
            if group and ago - group[-1] > 3:
                if group[-1] - group[0] <= 8:
                    steps.update({(bank, a): group[len(group) // 2] for a in group})
                group = []
            group.append(ago)
        height, times = collections.Counter(p[2] for p in pulls).most_common(1)[0]
        if times > 0.7 * len(pulls):
            heights[bank] = height

    def even(bank, pull):
        return pull and [(p[0], steps.get((bank, int(p[1])), int(p[1])), heights.get(bank, p[2])) if p[0] > 0 else (0, 0, 1) for p in pull]

    return [even(p[0] & 127, a) for p, a in zip(own, along)], [b[:7] + (even(b[0], b[7]),) + b[8:] for b in beside]


def pull_bytes(along, count):
    """(share, steps ago) once or for each corner, or nothing.

    The share is in sixteenths. Some effects take only the place on the floor
    from the opponent: the upper three bits tell how much of its height, in
    quarters.
    """
    pairs = [(BY_PLACE if share is None else max(0, min(20, round(share * 16))), max(0, min(255, int(ago))), max(0, min(4, round(height * 4)))) for share, ago, height in along]
    pairs = (pairs + [pairs[-1]] * count)[:count]
    if not any(share for share, _ago, _height in pairs):
        return b""
    return b"".join(bytes((share | height << 5 if share != BY_PLACE else share, ago) if share else (0, 0)) for share, ago, height in pairs)


def share_bytes(shares):
    """How far a corner goes with each side of the opponent's box, in hundredths."""
    return struct.pack("<3b", *(max(-127, min(127, round(float(v) * 100))) for v in shares)) if shares is not None else bytes(3)


def mean_pull(along):
    return tuple(float(np.mean([a[k] for a in along])) if k != 1 else int(np.median([a[1] for a in along])) for k in range(3))


def middle_of(pairs):
    pairs = sorted(pairs)
    return pairs[len(pairs) // 2] if pairs else (0, 0, 1)


def fresh_tick(measure, tick):
    return tick in measure.get("fresh", ())


def visible(lights):
    """How many lights of each texture can be seen on the screen."""
    count = collections.Counter()
    for bank, _mode, _depth, piece, points, *_rest in lights:
        flat = np.array(points, float)
        flat = project(flat) if piece in (FACING, STANDING) else flat[:, :2]
        if bank not in KEPT and (flat.max(0) >= 0).all() and (flat.min(0) < (320, 240)).all():
            count[bank] += 1
    return count


def realign(measure, track):
    """Lets replaced lights run as fast as the recorded ones.

    A console that has much to draw shows a picture longer, and the effect waits
    with it. Which step of the replay a tick shows cannot be told from equal
    lights once the random numbers differ, but from how many of each kind there
    are: the path through the steps that fits best and never goes back.
    """
    fresh = sorted(t for t in measure.get("fresh", ()) if t in measure["at"])
    source = {measure["at"][t]: t for t in reversed(fresh)}
    if len(source) < 4:
        return 0
    steps = np.arange(min(source), max(source) + 1)
    source = {int(n): source[min(source, key=lambda k: abs(k - n))] for n in steps}
    pictures = [[(p[0], p[1], np.asarray(p[2]).tolist()) for p in track.packets(t)] for t in range(track.ticks)]
    seen = [collections.Counter(p[0] & 127 for p in picture if p[0] & 127 not in KEPT) for picture in pictures]
    counted = {t: visible(measure["extra"][t]) for t in set(source.values())}
    banks = sorted(set().union(*seen, *counted.values()))
    theirs = np.array([[counted[source[int(n)]][b] for b in banks] for n in steps], float).reshape(len(steps), -1)
    changed, before, start, news = 0, dict(measure["at"]), 0, {}
    while start < len(fresh):
        end = start
        # A tick without any light belongs to what is around it.
        while end + 1 < len(fresh) and not any(seen[t] for t in range(fresh[end] + 1, fresh[end + 1])):
            end += 1
        run = [t for t in range(fresh[start], fresh[end] + 1) if t in before]
        start = end + 1
        if len(run) < 2:
            continue
        after = before.get(run[-1] + 1, 1 << 20)
        cost, back = np.abs(steps - before[run[0]]) * 0.03 + np.where(steps <= after, 0.0, 1e6), []
        for t in run:
            mine = np.array([seen[t][b] for b in banks], float)
            fit = np.abs(theirs - mine).sum(1) / (5 + theirs.sum(1) + mine.sum())
            if t != run[0]:
                held = mine.sum() > 0 and pictures[t] == pictures[t - 1]
                ways = [cost + (0 if held else 0.4)]
                for d, price in (1, 0.05 if held else 0), (2, 0.7):
                    ways.append(np.concatenate([np.full(d, 1e9), cost[:-d]])[:len(cost)] + price)
                ways = np.array(ways)
                back.append(ways.argmin(0))
                cost = ways.min(0)
            cost = cost + fit
        k = int(cost.argmin())
        path = [k]
        for way in reversed(back):
            k -= int(way[k])
            path.append(k)
        for t, k in zip(run, reversed(path)):
            n = int(steps[k])
            changed += n != before[t]
            news[t] = n, measure["extra"][source[n]], measure["roomx"][source[n]] if measure.get("box") else None
    for t, (n, lights, shares) in news.items():
        measure["at"][t], measure["extra"][t] = n, lights
        if shares is not None:
            measure["roomx"][t] = shares
    measure["fresh"] = sorted(set(fresh) | news.keys())
    return changed


def encode(job):
    card, path, kind, last = job
    measure = pickle.loads(zlib.decompress(path.read_bytes()))
    track = Track(CONTROLS / KEYS[kind], card)
    ticks = track.ticks
    middles = [m[1 if kind == "strike" else 0] for m in measure["centers"]]
    moved = realign(measure, track)
    codes, spots, packets = [], [], []
    code_at, spot_at, packet_at = [0], [0], [0]
    steps, tally = [], collections.Counter(realigned=moved)
    wide, wide_at = [], [0]
    for tick in range(ticks):
        step = measure["at"].get(tick, -1)
        steps.append(step if 0 <= step < len(middles) else (steps[-1] if steps else 0))
        if tick > last:
            for offsets in code_at, spot_at, packet_at, wide_at:
                offsets.append(offsets[-1])
            continue
        own, found = track.packets(tick), measure["z"][tick]
        along, beside = calm(own, measure["along"][tick], measure["extra"][tick])
        room = list(measure["rooms"][tick]) if measure.get("box") else [None] * len(own)
        room_beside = measure["roomx"][tick] if measure.get("box") else [None] * len(beside)
        known = collections.defaultdict(list)
        for packet, pull in zip(own, along):
            if pull:
                known[packet[0] & 127].append(mean_pull(pull))

        def usually(bank):
            """The usual pull there, or by place if it differs along the way."""
            pulls = known.get(bank) or [p for v in known.values() for p in v]
            share, ago, height = middle_of([(min(p[0], 1.0),) + p[1:] for p in pulls])
            low, high = np.percentile([min(p[0], 1.0) for p in pulls], (20, 80)) if pulls else (0, 0)
            return (None if high - low > 0.15 else share), ago, height

        def guess(bank, piece, count):
            usual = usually(bank)
            tally["guessed"] += 1
            if piece != STANDING and usual[0] is None:
                usual = (middle_of(known.get(bank) or [p for v in known.values() for p in v])[0],) + usual[1:]
            return pull_bytes([usual], count)

        # Lights that others take the place of have no say in where those are.
        fresh = fresh_tick(measure, tick) and bool(beside or not own)
        # What stands there gives a hold to what no second camera showed.
        first = [(p[0] & 127, np.array(p[2], float), np.asarray(z[1]) + 4 * p[1]) for p, z in zip(own, found) if z is not None and z[0] == STANDING]
        first += [(b[0], project(np.array(b[4], float)), np.array(b[4], float)[:, 2]) for b in beside if b[3] == STANDING]
        unseen = {i: (p[0] & 127, np.array(p[2], float), base(p[1])) for i, (p, z) in enumerate(zip(own, found)) if z is None and first and not fresh and p[0] & 127 not in KEPT and not 91 <= p[0] & 127 <= 94}
        unseen.update({len(own) + j: (b[0], np.array(b[4], float)[:, :2], 4 * b[2]) for j, b in enumerate(beside) if b[3] == UNKNOWN})
        guesses = chained(unseen, first)
        found = [(STANDING, guesses[i] - 4 * p[1], None) if z is None and i in guesses else z for i, (p, z) in enumerate(zip(own, found))]
        next_to = []
        for j, b in enumerate(beside):
            if b[3] == UNKNOWN:
                if len(own) + j not in guesses:
                    continue
                away = guesses[len(own) + j]
                scale = np.maximum(away, 150) / 300
                b = b[:3] + (STANDING, [(round((x - 160) * k), round((y - 120) * k), round(z)) for (x, y, _), k, z in zip(b[4], scale, away)]) + b[5:]
            next_to.append(b)
            room.append(room_beside[j])
        beside = next_to
        tally["chained"] += len(guesses)

        items = []
        for (bank, depth, flat), place in zip(own, found):
            flat, before = np.array(flat, float), None
            if place is not None and place[0] != GLASS:
                z = np.asarray(place[1]) + 4 * depth
                scale = np.maximum(z, 150) / 300
                before = np.column_stack([(flat[:, 0] - 160) * scale, (flat[:, 1] - 120) * scale, z])
            items.append((bank & 127, flat, before, before is not None and (place[0] == FACING or is_flat(before)), place[2] if place is not None else None))
        for bank, _mode, _depth, piece, points, _uv, _colors, _pull, hub in beside:
            before = np.array(points, float)
            if piece == GLASS:
                items.append((bank, before[:, :2], None, False, None))
                continue
            items.append((bank, project(before), before, piece == FACING or is_flat(before), hub))
        for i in surfaces(items):
            tally["surface"] += 1
            bank, flat, before, _faces, _hub = items[i]
            items[i] = bank, flat, before, False, None
            if i < len(own):
                found[i] = STANDING, before[:, 2] - 4 * own[i][1], None
                along[i] = along[i] and along[i] * (len(flat) if len(along[i]) == 1 else 1)
            else:
                b = beside[i - len(own)]
                beside[i - len(own)] = b[:3] + (STANDING, b[4], b[5], b[6], b[7] and b[7] * (len(flat) if len(b[7]) == 1 else 1), None)
        fresh = fresh and bool(beside or not own)
        placed = not fresh and any(place is not None for place in found)
        glows = whole_glows(items) if placed or fresh or not own else {}
        glow_pulls = collections.defaultdict(list)
        for i, glow in glows.items():
            pull = along[i] if i < len(own) else beside[i - len(own)][7]
            if pull:
                glow_pulls[glow].append(mean_pull(pull))
        tally["glow parts"] += len(glows)

        standing = []
        for i, (_bank, flat, before, _faces, _hub) in enumerate(items):
            piece = (found[i][0] if found[i] is not None else 0) if i < len(own) else beside[i - len(own)][3]
            pull = along[i] if i < len(own) else beside[i - len(own)][7]
            if piece != STANDING or i in glows or before is None:
                standing.append(None)
            else:
                standing.append((items[i][0], flat, before[:, 2], pull, room[i]))
        mesh = Mesh(standing, usually)
        glow_room = collections.defaultdict(list)
        for i, glow in glows.items():
            if room[i]:
                glow_room[glow].append(np.mean(room[i], 0))
        spread = {i: [np.median(glow_room[glow], 0)] for i, glow in glows.items() if glow in glow_room}
        spread.update({i: [np.mean(r, 0)] for i, r in enumerate(room) if r and i not in glows and i not in mesh.member})
        spread.update({i: [mesh.wide[g] for g in numbers] for i, numbers in mesh.member.items() if any(mesh.wide[g] is not None for g in numbers)})
        row, asked = [], {}  # how many shares the game reads for a packet
        if fresh:
            row = [struct.pack("<h", 0 if bank & 127 in KEPT else REPLACED) for bank, _depth, _flat in own]
            tally["replaced"] += len(own)
        for i, ((bank, depth, _flat), place, pull) in enumerate(zip(own, found, along) if placed else ()):
            tally["packets"] += 1
            if i in glows:
                x, y, z = glows[i]
                tug = pull_bytes([middle_of(glow_pulls[glows[i]])], 1)
                row.append(struct.pack("<3h", (round(z - base(depth)) >> 1) << 4 | AROUND | (PULLED if tug else 0) | FACING, round(x), round(y)) + tug)
                tally["placed"] += 1
                asked[i] = 1
                continue
            if place is None:
                row.append(struct.pack("<h", 0))
                continue
            piece, away, hub = place
            tally["placed"] += 1
            if piece == GLASS:
                row.append(struct.pack("<h", GLASS))
                continue
            away = np.asarray(away, float) + 4 * depth
            if piece == STANDING:
                away = np.array([mesh.spots[g][2] for g in mesh.member[i]])
                pull = [mesh.pulls[g] for g in mesh.member[i]]
            away = away - base(depth)
            half = round(float(away.mean() if piece == FACING else away[0])) >> 1
            if abs(half) > 2040:
                row.append(struct.pack("<h", 0))
                continue
            count = asked[i] = 1 if piece == FACING else len(away)
            tug = guess(bank & 127, piece, count) if pull is None else pull_bytes(pull, count)
            row.append(struct.pack("<h", half << 4 | (AROUND if hub is not None else 0) | (PULLED if tug else 0) | piece))
            if hub is not None:
                row.append(struct.pack("<2h", round(float(hub[0])), round(float(hub[1]))))
            if piece == STANDING:
                row.append(struct.pack("<%dh" % (len(away) - 1), *[max(-32000, min(32000, round(float(z) - 2 * half))) for z in away[1:]]))
            row.append(tug)
        codes.append(b"".join(row))
        code_at.append(code_at[-1] + len(codes[-1]))

        size, meeting = [0, 0], collections.defaultdict(list)
        before_packets = len(packets)
        looks = dict(enumerate(track.looks(tick))) if placed and not fresh else {}
        for j, (bank, mode, depth, piece, points, uv, colors, pull, hub) in enumerate(beside if codes[-1] or not own else ()):
            count = len(points)
            colors = [struct.pack("<I", colors[k if len(colors) > 1 else 0])[:3] for k in range(count)]
            if bank == 0:
                packet = struct.pack("<BBh", 0, 1, depth) + b"".join(c + bytes(4) for c in colors)
            else:
                if mode >= 256:
                    mode -= 256
                    depth = (depth & 0x3FFF) | 0x4000
                body = b"".join(c + bytes(4) + struct.pack("<H", uv[k] if uv else 0) for k, c in enumerate(colors))
                packet = struct.pack("<BBh", bank | (128 if count == 3 and bank != 97 else 0), mode, depth) + body.ljust(36, b"\0")
            looks[len(own) + j] = packet
            if piece == GLASS:
                spot = struct.pack("<h", GLASS) + b"".join(struct.pack("<3h", *p) for p in points)
                packets.append(packet)
                spots.append(spot)
                size[0] += len(packet)
                size[1] += len(spot)
                continue
            one = 1 if piece == FACING else count
            i = len(own) + j
            if piece == STANDING and i in mesh.member:
                points = [mesh.spots[g].round().astype(int).tolist() for g in mesh.member[i]]
                pull = [mesh.pulls[g] for g in mesh.member[i]]
            tug = guess(bank, piece, one) if pull is None else pull_bytes(pull, one)
            glow = None if hub is None else tuple(map(float, hub))
            if len(own) + j in glows:
                glow, piece = glows[len(own) + j], FACING
                tug = pull_bytes([middle_of(glow_pulls[glow])], 1)
            if glow:
                points = [(round(x * k), round(y * k), round(glow[2])) for x, y, k in ((x, y, max(glow[2], 150) / max(z, 150)) for x, y, z in points)]
                # Parts that meet share the edge, so that no line is left between them.
                for k, point in enumerate(points):
                    for axis in 0, 1:
                        near = [v for v in meeting[glow, axis] if abs(v - point[axis]) <= 1.1 * max(point[2], 150) / 300]
                        if not near:
                            meeting[glow, axis].append(point[axis])
                        point = point[:axis] + ((near or [point[axis]])[0],) + point[axis + 1:]
                    points[k] = point
            asked[i] = 1 if piece == FACING else count
            spot = struct.pack("<h", piece | (AROUND if glow else 0) | (PULLED if tug else 0))
            spot += b"".join(struct.pack("<3h", *p) for p in points)
            spot += (struct.pack("<2h", round(glow[0]), round(glow[1])) if glow else b"") + tug
            packets.append(packet)
            spots.append(spot)
            size[0] += len(packet)
            size[1] += len(spot)
            tally["beside"] += 1
        for i, look in looks.items():
            if i not in mesh.member or not 0 < look[0] < 67 or len(mesh.member[i]) != 4:
                continue
            for points, like, room_ahead in mesh.beyond(i):
                if any(r is not None for r in room_ahead):
                    spread[len(own) + len(packets) - before_packets] = room_ahead
                    asked[len(own) + len(packets) - before_packets] = len(points)
                depth = round(min(p[2] for p in points) / 4)
                parts = [look[4 + 9 * k:13 + 9 * k] for k in like]
                packets.append(look[:2] + struct.pack("<h", depth) + b"".join(parts))
                ago = max(mesh.pulls[g][1] for g in mesh.member[i])
                spots.append(struct.pack("<h", STANDING | PULLED) + b"".join(struct.pack("<3h", *map(round, map(float, p))) for p in points) + bytes((BY_PLACE, ago)) * 4)
                size[0] += len(packets[-1])
                size[1] += len(spots[-1])
                tally["beyond"] += 1
        rows = []
        for i in sorted(spread.keys() & asked.keys()):
            shares = spread[i] if len(spread[i]) == asked[i] else [np.mean([r for r in spread[i] if r is not None], 0)] * asked[i]
            rows.append(struct.pack("<H", i) + b"".join(share_bytes(r) for r in shares))
        tally["wide"] += len(rows)
        wide.append(b"".join(rows))
        wide_at.append(wide_at[-1] + len(wide[-1]))
        packet_at.append(packet_at[-1] + size[0])
        spot_at.append(spot_at[-1] + size[1])
    head = 8 + 12 * (ticks + 1) + 2 * ticks + 6 * len(middles)
    spot_base = head + code_at[-1]
    packet_base = spot_base + spot_at[-1]
    listed = "<%dI" % (ticks + 1)
    raw = b"".join([
        struct.pack("<2I", len(middles) | (WIDENED if wide_at[-1] else 0), packet_base),
        struct.pack(listed, *[head + v for v in code_at]),
        struct.pack(listed, *packet_at),
        struct.pack(listed, *[spot_base + v for v in spot_at]),
        struct.pack("<%dh" % ticks, *steps),
        b"".join(struct.pack("<3h", *m) for m in middles),
        *codes, *spots, *packets])
    if wide_at[-1]:
        raw += struct.pack("<4h", *measure["box"]) + struct.pack(listed, *wide_at) + b"".join(wide)
    return card, ticks, len(raw), zstd.compress(raw, 19), dict(tally)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("kind", choices=KEYS)
    parser.add_argument("measures", nargs="+", type=Path)
    parser.add_argument("-o", "--output", required=True, type=Path)
    parser.add_argument("-j", "--jobs", type=int, default=4)
    parser.add_argument("--until", type=Path, help="lines of a card and the last tick of its recording that a battle can show")
    options = parser.parse_args()
    last = dict(map(int, line.split()) for line in options.until.read_text().splitlines()) if options.until else {}
    cards = {}
    for folder in options.measures:
        for path in sorted(folder.glob("[sr][0-9]*.pz")):
            cards[int(path.stem[1:])] = path
    header, blocks, tally = bytearray(b"FMP5" + bytes(16 * CARDS)), bytearray(), collections.Counter()
    with Pool(options.jobs) as pool:
        for card, ticks, size, packed, seen in pool.imap(encode, [(c, p, options.kind, last.get(c, 1 << 20)) for c, p in sorted(cards.items())]):
            struct.pack_into("<4I", header, 4 + 16 * card, ticks, size, len(header) + len(blocks), len(packed))
            blocks += packed
            tally.update(seen)
    options.output.write_bytes(header + blocks)
    print(options.kind, len(cards), "cards,", len(header) + len(blocks), "bytes,", dict(tally))


if __name__ == "__main__":
    main()
