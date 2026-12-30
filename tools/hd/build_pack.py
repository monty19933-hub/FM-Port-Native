#!/usr/bin/env python3
"""Builds the private remastered texture pack from the player's own disc.

Reads the texture list written by app/tests/hd_survey.gd and the local import
cache, enlarges every picture on this computer with Real-ESRGAN, and writes
WebP files plus index.json for app/controls/hd_pack.gd. The output contains
artwork from the disc: keep it in the user data folder, never in the source
or in a package. Needs numpy, scipy, Pillow, torch and spandrel.
"""
import argparse
import collections
import glob
import hashlib
import json
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import torch
import torch.nn.functional as F
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

SCHEMA = "fm.hd-pack.v1"
FONT = 0xB48000
# Small letters end on this row of the font page and 16x16 ones begin.
TALL = 72
NAME_CLUT = 0xB841C0
ART = 0x169000
ART_STEP = 0x3800
MODEL_STRIDE = 0x8A000
# Where the places of the battles in 3D begin, and their length. They are the
# sources 1000 and up; the first is a part of source 1.
ARENAS = [0x7E000, 0x1A0000, 0xF2000, 0x166000, 0x44000, 0x12C000, 0xB8000]
ARENA_SIZE = 0x29200
PAD = 12
# Portraits: 8-bit pages with loose eyes and mouths.
FACES = 0x1D80000
# The large card back is drawn as a mesh, which does not tell how its pieces
# lie. They are one picture: page, texel, size and place on the card.
BACK = [
    ("1,11939840,12075008,128", 128, 128, 128, 128, 0, 0), ("1,11939840,12075008,128", 144, 0, 16, 128, 128, 0),
    ("1,11939840,12075008,128", 176, 0, 16, 72, 128, 128), ("1,12005376,12075008,128", 0, 0, 128, 64, 0, 128),
    ("1,11939840,12075008,128", 192, 0, 64, 8, 0, 192), ("1,11939840,12075008,128", 192, 8, 64, 8, 64, 192)]
# Packs of an earlier revision have these pictures with seams: an update
# makes them again.
REVISION = 1
REDONE = {1: {p[0] for p in BACK}}


def usable(data):
    """The textures of a pack that this builder would make the same way."""
    old = set().union(*(keys for number, keys in REDONE.items() if number > data.get("revision", 0)))
    return {key: entry for key, entry in data["textures"].items() if key not in old}


class Sources:
    def __init__(self, cache, survey):
        data = os.path.join(cache, "files", "DATA")
        self.wa = np.fromfile(os.path.join(data, "WA_MRG.MRG"), np.uint8)
        self.su = np.fromfile(os.path.join(data, "SU.MRG"), np.uint8)
        self.models = np.memmap(os.path.join(data, "MODEL.MRG"), np.uint8, "r")
        with open(os.path.join(cache, "catalog", "cards.json")) as handle:
            self.cards = json.load(handle)["cards"]
        self.order = {}
        for card in self.cards:
            if int(card["type"]["id"]) < 20:
                self.order[int(card["retail_id"])] = len(self.order)
        self.maps = {}
        for path in glob.glob(os.path.join(survey, "source-*.bin")):
            number = int(os.path.basename(path)[7:-4])
            self.maps[number] = np.fromfile(path, np.uint8)

    def get(self, number):
        if number == 0:
            return self.wa
        if number == 1:
            return self.su
        if number >= 1000:
            at = ARENAS[number - 1000]
            return self.su[at:at + ARENA_SIZE]
        if number >= 10:
            at = self.order[number - 10] * MODEL_STRIDE
            return np.asarray(self.models[at:at + MODEL_STRIDE])
        return self.maps.get(number)


def parse(key):
    x, base, clut, w = (int(n) for n in key.split(","))
    return x >> 1, bool(x & 1), base, clut, w & 4095, w >> 12


def decode(data, eight, base, clut, stride, box):
    """RGB, opacity and the blend flag of a texel rectangle."""
    x0, y0, x1, y1 = box
    u = np.arange(x0, x1)
    rows = base + np.arange(y0, y1)[:, None] * stride
    if eight:
        at = rows + (u if stride == 2048 else (u & 127) + (u >> 7) * 32768)[None, :]
        if stride not in (128, 2048):
            at = rows + u[None, :]
    else:
        at = rows + (u >> 1)[None, :]
    inside = (at >= 0) & (at < data.size)
    value = np.where(inside, data[np.clip(at, 0, data.size - 1)], 0).astype(np.int32)
    if not eight:
        value = (value >> ((u & 1) * 4)[None, :]) & 15
    count = 256 if eight else 16
    raw = data[clut:clut + count * 2]
    colors = np.zeros(count, np.int32)
    n = raw.size // 2
    colors[:n] = raw[:n * 2:2].astype(np.int32) | (raw[1:n * 2:2].astype(np.int32) << 8)
    if stride == 2048:
        colors[1:] |= 32768
    ink = colors[value]
    channel = [(ink >> s) & 31 for s in (0, 5, 10)]
    rgb = np.stack([(c << 3) | (c >> 2) for c in channel], -1).astype(np.uint8)
    return rgb, ink != 0, (ink & 32768) != 0, value


def spread(rgb, mask):
    """Continue the colors past the outline, so it doesn't darken."""
    if mask.all() or not mask.any():
        return rgb
    _, (iy, ix) = ndimage.distance_transform_edt(~mask, return_indices=True)
    return rgb[iy, ix]


def settle(rgb):
    """Undo color banding in a layer of light, a fade that 16 colors turned
    into rings. No texel moves further than halfway to the next color."""
    colors, inverse = np.unique(rgb.reshape(-1, 3), axis=0, return_inverse=True)
    if not 4 <= len(colors) <= 16:
        return rgb
    colors = colors.astype(np.float32)
    gaps = np.abs(colors[:, None] - colors[None])
    near = gaps.sum(-1) + np.eye(len(colors)) * 1e6
    room = np.clip(gaps[np.arange(len(colors)), near.argmin(1)] / 2, 4, 12)
    room = room[inverse.reshape(-1)].reshape(rgb.shape)
    source = rgb.astype(np.float32)
    out = source
    for _ in range(40):
        out = np.clip(ndimage.gaussian_filter(out, (1.5, 1.5, 0), mode="nearest"), source - room, source + room)
    return np.clip(out, 0, 255)


def step(a, b):
    """Difference of two lines of texels; a slanted stroke moves by one."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    wide = np.pad(b, ((1, 1), (0, 0)), mode="edge")
    return np.min([np.abs(a - wide[i:i + len(a)]).mean(-1) for i in range(3)], 0)


def adjoining(a, b, across):
    """Whether two pieces that touch on screen continue one picture."""
    rgb_a, mask_a = a
    rgb_b, mask_b = b
    if across:
        rgb_a, rgb_b = rgb_a.swapaxes(0, 1), rgb_b.swapaxes(0, 1)
        mask_a, mask_b = mask_a.T, mask_b.T
    if min(rgb_a.shape[1], rgb_b.shape[1]) < 2 or rgb_a.shape[0] < 4:
        return False
    left, right = rgb_a[:, -1], rgb_b[:, 0]
    seen = mask_a[:, -1] | mask_b[:, 0]
    if seen.mean() < 0.3 or (mask_a[:, -1] != mask_b[:, 0]).mean() > 0.35:
        return False
    jump = step(left, right)[seen].mean()
    inner = (step(left, rgb_a[:, -2])[seen].mean() + step(right, rgb_b[:, 1])[seen].mean()) / 2
    return jump < 1.8 * inner + 9


def within(out, source, scale, margin=24):
    """Keep colors close to the texels they came from. The networks turn a
    dim line two texels wide into a bright one that was never drawn."""
    x = torch.from_numpy(np.ascontiguousarray(source, np.float32)).permute(2, 0, 1)[None]
    high = F.max_pool2d(x, 3, 1, 1) + margin
    low = -F.max_pool2d(-x, 3, 1, 1) - margin
    # Between two texels both limits still include both of them.
    high, low = (F.interpolate(v, scale_factor=scale, mode="bilinear", align_corners=False)[0].permute(1, 2, 0).numpy() for v in (high, low))
    return np.clip(out, np.maximum(low, 0), np.minimum(high, 255)).astype(np.uint8)


class Upscaler:
    def __init__(self, folder, device):
        from spandrel import ModelLoader
        self.device = device
        self.half = device != "cpu"
        self.nets = []
        for name in ("RealESRGAN_x4plus_anime_6B.pth", "RealESRGAN_x4plus.pth"):
            net = ModelLoader(device=device).load_from_file(os.path.join(folder, name))
            net.eval()
            if self.half:
                net.half()
            self.nets.append(net)

    def tensor(self, picture):
        out = torch.from_numpy(np.ascontiguousarray(picture)).to(self.device)
        out = out.half() if self.half else out.float()
        return out.permute(2, 0, 1)[None] / 255

    def net(self, index, x, tile=512, edge=16):
        """Large inputs go through in overlapping tiles."""
        h, w = x.shape[-2:]
        if h <= tile + edge * 2 and w <= tile + edge * 2:
            return self.nets[index](x).clamp(0, 1)
        out = torch.empty(1, 3, h * 4, w * 4, dtype=x.dtype, device="cpu")
        for y in range(0, h, tile):
            for c in range(0, w, tile):
                y0, x0 = max(0, y - edge), max(0, c - edge)
                y1, x1 = min(h, y + tile + edge), min(w, c + tile + edge)
                part = self.nets[index](x[..., y0:y1, x0:x1]).clamp(0, 1)
                hh, ww = min(tile, h - y), min(tile, w - c)
                part = part[..., (y - y0) * 4:(y - y0 + hh) * 4, (c - x0) * 4:(c - x0 + ww) * 4]
                out[..., y * 4:(y + hh) * 4, c * 4:(c + ww) * 4] = part.cpu()
        return out.to(self.device)

    @torch.no_grad()
    def small(self, rgb):
        """Eight times larger, for icons and digits a few texels wide. The
        networks redraw those as other shapes unless they are smoothed first."""
        wide = Image.fromarray(np.asarray(rgb, np.uint8)).resize((rgb.shape[1] * 2, rgb.shape[0] * 2), Image.BICUBIC)
        return self.color(np.asarray(wide), 4, 1.0)

    @torch.no_grad()
    def color(self, rgb, scale, blend=0.5):
        x = self.tensor(rgb)
        y = self.net(0, x) * blend
        if blend < 1:
            y = y + self.net(1, x) * (1 - blend)
        # Keep the original's broad colors: the networks drift slightly.
        small = F.avg_pool2d(y, 4)
        drift = (x - small).float()
        k = torch.tensor([1., 4., 7., 4., 1.], device=drift.device)
        k = (k[:, None] * k[None, :]) / 289
        drift = F.conv2d(F.pad(drift, (2, 2, 2, 2), mode="replicate").transpose(0, 1), k[None, None]).transpose(0, 1)
        y = (y.float() + F.interpolate(drift, scale_factor=4, mode="bicubic", align_corners=False)).clamp(0, 1)
        if scale == 8:
            y = y.half() if self.half else y
            y = F.avg_pool2d(self.net(0, y).float(), 2)
        return (y[0].clamp(0, 1) * 255 + 0.5).byte().permute(1, 2, 0).cpu().numpy()

    @torch.no_grad()
    def outline(self, mask, scale):
        """A smooth, sharp edge from a one-bit mask."""
        if mask.all() or not mask.any():
            return np.full((mask.shape[0] * scale, mask.shape[1] * scale), 255 if mask.all() else 0, np.uint8)
        x = self.tensor(np.repeat((mask * 255).astype(np.uint8)[..., None], 3, 2))
        y = self.net(0, x).float().mean(1, keepdim=True)
        # Single texels and thin lines survive: mix in the plain shape.
        plain = F.interpolate(x.float().mean(1, keepdim=True), scale_factor=4, mode="bicubic", align_corners=False)
        y = y * 0.6 + plain * 0.4
        if scale == 8:
            y = F.interpolate(y, scale_factor=2, mode="bicubic", align_corners=False)
        y = ((y - 0.5) * (2.2 if scale == 8 else 1.6) + 0.5).clamp(0, 1)
        return (y[0, 0] * 255 + 0.5).byte().cpu().numpy()


class Builder:
    def __init__(self, args):
        self.args = args
        self.sources = Sources(args.cache, args.survey)
        self.textures = {}
        self.layouts = []
        for path in sorted(glob.glob(os.path.join(args.survey, "*.json"))):
            with open(path) as handle:
                part = json.load(handle)
            for key, info in part["textures"].items():
                have = self.textures.get(key)
                if have is None:
                    self.textures[key] = info
                    continue
                have["blend"] |= info["blend"]
                if info.get("around"):
                    have["around"] = info["around"]
                if info["mesh"]:
                    m, n = have["mesh"] or [256, 256, 0, 0], info["mesh"]
                    have["mesh"] = [min(m[0], n[0]), min(m[1], n[1]), max(m[2], n[2]), max(m[3], n[3])]
            self.layouts += part["layouts"]
        self.layouts.append({"pieces": [p for p in BACK if p[0] in self.textures], "under": [], "whole": True})
        self.up = Upscaler(args.models, args.device)
        self.cache = {}
        self.components = []
        self.under = []
        self.over = collections.defaultdict(set)
        self.home = {}
        self.cells = collections.defaultdict(set)
        self._compose()

    def pixels(self, key, box):
        number, eight, base, clut, stride, _ = parse(key)
        return decode(self.sources.get(number), eight, base, clut, stride, box)

    def _compose(self):
        """Group pieces into the pictures they form on screen."""
        rank = {}
        for layout in self.layouts:
            pieces = [(p[0], *map(int, p[1:])) for p in layout["pieces"]]
            pieces = list(dict.fromkeys(pieces))
            # Moving eyes and mouths come from the page of their portrait.
            below = [(p[0], *map(int, p[1:])) for p in layout["under"]]
            below = [p for p in dict.fromkeys(below) if self.is_face(p[0]) and any(p[0] == q[0] for q in pieces)]
            for p in below:
                for q in pieces:
                    if p[0] == q[0] and p[5] < q[5] + q[3] and q[5] < p[5] + p[3] and p[6] < q[6] + q[4] and q[6] < p[6] + p[4]:
                        self.over[p[:5]].add((q[:5], q[5] - p[5], q[6] - p[6]))
            art = [self.pixels(p[0], (p[1], p[2], p[1] + p[3], p[2] + p[4]))[:2] for p in pieces]
            parent = list(range(len(pieces)))

            member = [[i] for i in range(len(pieces))]

            def join(i, j):
                """Pieces that lie over each other belong to different pictures."""
                i, j = find(i), find(j)
                for p in (pieces[k] for k in member[i]):
                    for q in (pieces[k] for k in member[j]):
                        if p[5] < q[5] + q[3] and q[5] < p[5] + p[3] and p[6] < q[6] + q[4] and q[6] < p[6] + p[4]:
                            return
                parent[i] = j
                member[j] += member[i]

            def find(i):
                while parent[i] != i:
                    parent[i] = parent[parent[i]]
                    i = parent[i]
                return i

            for i, a in enumerate(pieces):
                for j, b in enumerate(pieces):
                    if layout.get("whole"):
                        if i < j and find(i) != find(j):
                            join(i, j)
                        continue
                    if i == j or parse(a[0])[4] != 128 or parse(b[0])[4] != 128 or find(i) == find(j):
                        continue
                    if a[5] + a[3] == b[5]:
                        lo, hi = max(a[6], b[6]), min(a[6] + a[4], b[6] + b[4])
                        if hi - lo >= 4:
                            cut = lambda q, p: (q[0][lo - p[6]:hi - p[6]], q[1][lo - p[6]:hi - p[6]])
                            if adjoining(cut(art[i], a), cut(art[j], b), False):
                                join(i, j)
                    elif a[6] + a[4] == b[6]:
                        lo, hi = max(a[5], b[5]), min(a[5] + a[3], b[5] + b[3])
                        if hi - lo >= 4:
                            cut = lambda q, p: (q[0][:, lo - p[5]:hi - p[5]], q[1][:, lo - p[5]:hi - p[5]])
                            if adjoining(cut(art[i], a), cut(art[j], b), True):
                                join(i, j)
            groups = collections.defaultdict(list)
            for i, p in enumerate(pieces):
                groups[find(i)].append(p)
            for group in groups.values():
                score = sum(p[3] * p[4] for p in group)
                number = len(self.components)
                self.components.append(group)
                x0, y0 = min(p[5] for p in group) - PAD, min(p[6] for p in group) - PAD
                x1, y1 = max(p[5] + p[3] for p in group) + PAD, max(p[6] + p[4] for p in group) + PAD
                self.under.append([p for p in below if parse(p[0])[4] == 128
                                   and p[5] < x1 and p[5] + p[3] > x0 and p[6] < y1 and p[6] + p[4] > y0])
                for p in group:
                    cell = p[:5]
                    self.cells[p[0]].add(cell[1:])
                    if rank.get(cell, 0) < score:
                        rank[cell] = score
                        self.home[cell] = number
        self.waiting = collections.Counter(self.home.values())

    @staticmethod
    def is_face(key):
        number, eight, base, _, _, _ = parse(key)
        return number == 0 and eight and base >= FACES

    @staticmethod
    def is_name(base):
        return ART <= base < ART + 722 * ART_STEP and (base - ART) % ART_STEP == 0x2840

    def style(self, key, info):
        """Scale and network mix for one texture."""
        number, _, base, _, stride, _ = parse(key)
        # Pieces of a picture are always enlarged 8 times.
        return 8 if self.cells.get(key) else 4, 0.35 if number >= 1 else 0.5

    def is_light(self, key):
        """Drawn by adding to the picture behind, from a 16-color palette."""
        return not parse(key)[1] and bool(self.textures[key]["blend"] & 4)

    def enlarge(self, rgb, mask, flag, scale, blend, split, light=False, edge="edge", small=False):
        wrap = ((PAD, PAD), (PAD, PAD)) if edge else ((0, 0), (0, 0))
        edge = edge or "edge"
        full = np.pad(mask, wrap, mode=edge)
        ink = np.pad(rgb, wrap + ((0, 0),), mode=edge)
        ink = spread(ink, full)
        ink = settle(ink) if light else ink
        ink = within(self.up.small(ink) if small else self.up.color(ink, scale, blend), ink, scale)
        alpha = self.up.outline(full, scale)
        cut = slice(PAD * scale, -PAD * scale)
        out = np.dstack([ink, alpha])[cut, cut]
        glass = None
        if split:
            glass = self.up.outline(np.pad(flag | ~mask, wrap, mode=edge), scale)[cut, cut]
        return out, glass

    def surround(self, number, rgb, mask, flag, near, x0, y0):
        """A patch over a portrait, such as a moving mouth: enlarge it with
        the face around it, so that no outline of the patch shows."""
        h, w = mask.shape
        size = h + PAD * 2, w + PAD * 2
        around = np.zeros(size + (3,), np.uint8), np.zeros(size, bool), np.zeros(size, bool)
        for p in self.under[number]:
            left, top = p[5] - x0 + PAD, p[6] - y0 + PAD
            a, b = max(0, left), max(0, top)
            c, d = min(size[1], left + p[3]), min(size[0], top + p[4])
            if c <= a or d <= b:
                continue
            art = self.pixels(p[0], (p[1] + a - left, p[2] + b - top, p[1] + c - left, p[2] + d - top))
            seen = art[1]
            for into, part in zip(around, art):
                into[b:d, a:c][seen] = part[seen]
        # Where the patch is clear, the face below continues.
        own = near & mask
        for into, part in zip(around, (rgb, mask, flag)):
            into[PAD:-PAD, PAD:-PAD][own] = part[own]
        return around

    @staticmethod
    def is_small(group):
        w = max(p[5] + p[3] for p in group) - min(p[5] for p in group)
        h = max(p[6] + p[4] for p in group) - min(p[6] for p in group)
        return min(w, h) <= 32 and max(w, h) <= 64

    def piece(self, cell, split):
        number = self.home[cell]
        if number not in self.cache:
            group = self.components[number]
            x0, y0 = min(p[5] for p in group), min(p[6] for p in group)
            x1, y1 = max(p[5] + p[3] for p in group), max(p[6] + p[4] for p in group)
            rgb = np.zeros((y1 - y0, x1 - x0, 3), np.uint8)
            mask = np.zeros((y1 - y0, x1 - x0), bool)
            flag = mask.copy()
            # Repeat the outer rows of each piece beyond the group.
            near = np.full(mask.shape, False)
            for p in group:
                c, m, f, _ = self.pixels(p[0], (p[1], p[2], p[1] + p[3], p[2] + p[4]))
                at = np.s_[p[6] - y0:p[6] - y0 + p[4], p[5] - x0:p[5] - x0 + p[3]]
                # A portrait has a hole behind its moving eyes. Fill it, or
                # the soft rim of the hole shows around them.
                for q, dx, dy in sorted(self.over.get(p[:5], ())):
                    a, b = max(0, dx), max(0, dy)
                    e, d = min(p[3], dx + q[3]), min(p[4], dy + q[4])
                    art = self.pixels(q[0], (q[1] + a - dx, q[2] + b - dy, q[1] + e - dx, q[2] + d - dy))
                    hole = art[1] & ~m[b:d, a:e]
                    for into, part in zip((c, m, f), art):
                        into[b:d, a:e][hole] = part[hole]
                rgb[at], mask[at], flag[at], near[at] = c, m, f, True
            small, edge = self.is_small(group), "edge"
            light = any(self.is_light(p[0]) for p in group)
            if self.under[number]:
                (rgb, mask, flag), small, edge = self.surround(number, rgb, mask, flag, near, x0, y0), False, None
            elif not near.all():
                _, (iy, ix) = ndimage.distance_transform_edt(~near, return_indices=True)
                rgb, mask, flag = rgb[iy, ix], mask[iy, ix], flag[iy, ix]
            self.cache[number] = (self.enlarge(rgb, mask, flag, 8, 0.5, True, light, edge, small), x0, y0)
        (out, glass), x0, y0 = self.cache[number]
        # Of a repeated piece, take one with neighbours on every side, so
        # that its edges continue into the next copy.
        group = self.components[number]
        corners = {(p[5], p[6], p[5] + p[3], p[6] + p[4]) for p in group}
        def sides(p):
            a, b, c, d = p[5], p[6], p[5] + p[3], p[6] + p[4]
            return sum(q[0] == c and q[1] == b or q[2] == a and q[1] == b or q[1] == d and q[0] == a or q[3] == b and q[0] == a for q in corners)
        place = max((p for p in group if p[:5] == cell), key=sides)
        y, x = (place[6] - y0) * 8, (place[5] - x0) * 8
        at = np.s_[y:y + cell[4] * 8, x:x + cell[3] * 8]
        result = out[at], glass[at]
        self.waiting[number] -= 1
        if self.waiting[number] <= 0:
            del self.cache[number]
        return result

    # Lettering is redrawn from its coverage, with the palette applied after.
    def lettering(self, key, box):
        _, eight, base, clut, stride, _ = parse(key)
        _, _, _, index = self.pixels(key, box)
        level = (index * 17).astype(np.uint8)
        ink = np.zeros((level.shape[0] * 8, level.shape[1] * 8), np.uint8)
        data = self.sources.get(0)
        colors = np.frombuffer(data[clut:clut + 32].tobytes(), "<u2")
        ramp = np.stack([((colors >> s) & 31) * 255 / 31 for s in (0, 5, 10)], -1)
        ramp[0] = ramp[1]
        # A palette that changes hue draws a colored rim around each letter.
        rim = np.abs(ramp[4] / max(1, ramp[4].max()) - ramp[15] / max(1, ramp[15].max())).max() > 0.3
        # One glyph at a time, so that neighbours never touch.
        y = 0
        while y < level.shape[0]:
            h, w = (12, 8) if box[1] + y < TALL else (16, 16)
            for x in range(0, level.shape[1], w):
                glyph = np.pad(level[y:y + h, x:x + w], 6)
                if glyph.max() < 40:
                    continue
                plain = np.asarray(Image.fromarray(glyph).resize((glyph.shape[1] * 8, glyph.shape[0] * 8), Image.BICUBIC))
                soft = self.up.small(np.repeat(glyph[..., None], 3, 2)).mean(-1) * 0.6 + plain * 0.4
                if rim:
                    big = soft
                else:
                    sharp = lambda v, k=1.5: np.clip((v - 128) * k + 128, 0, 255)
                    big = self.up.color(np.repeat(glyph[..., None], 3, 2), 8, 1.0).mean(-1)
                    # Keep whichever drawing is truer to the original letter.
                    small = lambda v: v.reshape(glyph.shape[0], 8, -1, 8).mean((1, 3))
                    tries = [sharp(big), sharp(soft, 2.5)]
                    fit = [np.corrcoef(small(v).ravel(), glyph.ravel())[0, 1] for v in tries]
                    big = tries[int(fit[1] > fit[0] + 0.02)]
                    # The networks close the faint gap in the small "!".
                    if (box[0] + x, box[1] + y) == (0, 0):
                        big[(6 + 7) * 8:(6 + 8) * 8 + 2] = 0
                big = np.clip(big, 0, 255)[48:-48, 48:-48]
                ink[y * 8:(y + h) * 8, x * 8:(x + w) * 8] = big.astype(np.uint8)
            y += h
        steps = np.arange(16) * 17
        rgb = np.stack([np.interp(ink, steps, ramp[:, c]) for c in range(3)], -1)
        halo = self.up.outline(np.pad(index > 0, 6), 8)[48:-48, 48:-48]
        flat = np.abs(ramp[15] - ramp[1]).max() < 8
        return np.dstack([rgb, ink if flat else halo]).astype(np.uint8)

    def name(self, key, box):
        """Card names were set in Times New Roman; set them again."""
        _, _, base, clut, _, _ = parse(key)
        number = (base - ART) // ART_STEP
        _, _, _, index = self.pixels(key, box)
        data = self.sources.get(0)
        colors = np.frombuffer(data[clut:clut + 32].tobytes(), "<u2").astype(int)
        strength = np.where(np.arange(16) < 8, colors & 31, 0).astype(float)
        peak = strength.max()
        ink = strength[np.clip(index, 0, 15)] / max(peak, 1)
        ys, xs = np.nonzero(ink > 0.12)
        text = self.sources.cards[number]["name"]
        best = (-1, None)
        if self.args.serif and xs.size:
            font = ImageFont.truetype(self.args.serif, 160)
            left, top, right, bottom = font.getbbox(text)
            sheet = Image.new("L", (right - left + 8, bottom - top + 8))
            ImageDraw.Draw(sheet).text((4 - left, 4 - top), text, font=font, fill=255)
            sheet = sheet.crop((4, 4, sheet.width - 4, sheet.height - 4))
            h, w = ink.shape
            for a in (0, 0.5, 1):
                for b in (0, 0.5, 1):
                    for c in (0, 0.5):
                        x0, x1 = xs.min() + a * 0.6, xs.max() + 1 - b * 0.6
                        y0, y1 = ys.min() + c, ys.max() + 1 - c * 0.5
                        size = max(1, round((x1 - x0) * 8)), max(1, round((y1 - y0) * 8))
                        big = Image.new("L", (w * 8, h * 8))
                        big.paste(sheet.resize(size, Image.LANCZOS), (round(x0 * 8), round(y0 * 8)))
                        low = np.asarray(big.resize((w, h), Image.BOX), float) / 255
                        p, q = ndimage.gaussian_filter(low, 0.7), ndimage.gaussian_filter(ink, 0.7)
                        p, q = p - p.mean(), q - q.mean()
                        score = (p * q).sum() / (np.sqrt((p * p).sum() * (q * q).sum()) + 1e-9)
                        if score > best[0]:
                            best = (score, np.asarray(big))
        self.names.append((round(float(best[0]), 3), number + 1, text))
        if best[0] < 0.45:
            level = (ink * 255).astype(np.uint8)
            big = self.up.color(np.repeat(np.pad(level, PAD)[..., None], 3, 2), 8, 0.0).mean(-1)
            alpha = big[PAD * 8:-PAD * 8, PAD * 8:-PAD * 8]
        else:
            alpha = best[1]
        tone = np.full(alpha.shape + (3,), peak * 255 / 31)
        return np.dstack([tone, alpha]).astype(np.uint8)

    def thumbnail(self, key, box):
        """Take the small picture from the detailed one where they match."""
        _, _, base, _, _, _ = parse(key)
        number = base // 0x800
        small, mask, _, _ = self.pixels(key, box)
        page = ART + number * ART_STEP
        large = decode(self.sources.wa, True, page, page + 0x2640, 102, (0, 0, 102, 96))[0]
        picture = Image.fromarray(large)
        w0, h0 = small.shape[1], small.shape[0]

        def score(x, y, w, h):
            if x < 0 or y < 0 or x + w > 102 or y + h > 96:
                return -1
            a = np.asarray(picture.resize((w0, h0), Image.BILINEAR, box=(x, y, x + w, y + h)), np.float32)
            a = a - a.mean((0, 1))
            return float((a * target).sum() / (np.sqrt((a * a).sum() * (target * target).sum()) + 1e-6))

        target = small.astype(np.float32)
        target = target - target.mean((0, 1))
        best = (-1, 0, 0, 102, 80)
        for w in range(58, 103, 4):
            for h in range(44, 97, 4):
                for x in range(0, 103 - w, 4):
                    for y in range(0, 97 - h, 4):
                        s = score(x, y, w, h)
                        if s > best[0]:
                            best = (s, x, y, w, h)
        step = 2.0
        while step >= 0.25:
            better = True
            while better:
                better = False
                _, x, y, w, h = best
                for d in ((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1), (1, 0, -1, 0), (0, 1, 0, -1)):
                    for sign in (1, -1):
                        trial = [v + sign * step * k for v, k in zip((x, y, w, h), d)]
                        s = score(*trial)
                        if s > best[0] + 1e-5:
                            best = (s, *trial)
                            better = True
            step /= 2
        return best

    def tile(self, key, info):
        """A texture window: one period of a pattern that repeats without a seam."""
        window = parse(key)[5]
        width, height = 256 - (window & 31) * 8, 256 - (window >> 5 & 31) * 8
        x, y = (window >> 10 & 31) * 8, (window >> 15 & 31) * 8
        rgb, mask, flag, _ = self.pixels(key, (x, y, x + width, y + height))
        marked = 2 if (mask & flag).any() and (mask & ~flag).any() else int((mask & flag).any())
        split = marked == 2 and bool(info["blend"] & ~33)
        scale, blend = self.style(key, info)
        out, glass = self.enlarge(rgb, mask, flag, scale, blend, split, self.is_light(key), "wrap")
        return (0, 0, width, height), out, glass, marked

    def panorama(self, key, info):
        """A picture around an arena, of which the right end meets the left.
        Walls can share its page: they are enlarged on their own."""
        x0, y0, x1, y1 = (int(n) for n in info["around"])
        rgb, mask, flag, _ = self.pixels(key, (x0, y0, x1, y1))
        scale, blend = self.style(key, info)
        turn = lambda a: np.concatenate([a[:, -PAD:], a, a[:, :PAD]], 1)
        out = self.enlarge(turn(rgb), turn(mask), turn(flag), scale, blend, False)[0][:, PAD * scale:-PAD * scale]
        marked = int((mask & flag).any())
        if not info["mesh"]:
            return (x0, y0, x1, y1), out, None, marked
        m = info["mesh"]
        box = (min(x0, int(m[0])), min(y0, int(m[1])), max(x1, int(m[2])), max(y1, int(m[3])))
        rgb, mask, flag, _ = self.pixels(key, box)
        page = self.enlarge(rgb, mask, flag, scale, blend, False)[0]
        page[(y0 - box[1]) * scale:(y1 - box[1]) * scale, (x0 - box[0]) * scale:(x1 - box[0]) * scale] = out
        return box, page, None, max(marked, int((mask & flag).any()))

    def build(self, key, info):
        number, eight, base, clut, stride, window = parse(key)
        if self.sources.get(number) is None:
            return None
        if window:
            return self.tile(key, info)
        if info.get("around"):
            return self.panorama(key, info)
        cells = sorted(self.cells.get(key, ()))
        boxes = [(c[0], c[1], c[0] + c[2], c[1] + c[3]) for c in cells]
        if info["mesh"]:
            m = info["mesh"]
            # Other camera angles show more of a map page than the survey saw.
            more = 32 if stride == 2048 else 1
            boxes.append((int(np.floor(m[0])) - more, int(np.floor(m[1])) - more, int(np.ceil(m[2])) + more, int(np.ceil(m[3])) + more))
        if not boxes:
            return None
        limit = 256 if stride in (128, 2048) else (stride if eight else stride * 2)
        box = (max(0, min(b[0] for b in boxes)), max(0, min(b[1] for b in boxes)),
               min(limit, max(b[2] for b in boxes)), min(256, max(b[3] for b in boxes)))
        if box[2] <= box[0] or box[3] <= box[1]:
            return None
        if number == 0 and base == FONT and not eight:
            wide = box[3] > TALL
            top = box[1] // 12 * 12 if box[1] < TALL else TALL + (box[1] - TALL) // 16 * 16
            bottom = TALL - (TALL - box[3]) // 12 * 12 if not wide else min(248, TALL - (TALL - box[3]) // 16 * 16)
            box = (box[0] & (~15 if wide else ~7), top, -(-box[2] // 16) * 16 if wide else -(-box[2] // 8) * 8, bottom)
            return box, self.lettering(key, box), None, 1
        if number == 0 and stride == 48 and self.is_name(base):
            return box, self.name(key, box), None, 1
        scale, blend = self.style(key, info)
        rgb, mask, flag, _ = self.pixels(key, box)
        marked = 2 if (mask & flag).any() and (mask & ~flag).any() else int((mask & flag).any())
        split = marked == 2 and bool(info["blend"] & ~33)
        if number == 0 and stride == 40 and base < 722 * 0x800 and self.args.thumbnails:
            found = self.thumbnail(key, box)
            self.thumbs.append((round(found[0], 3), base // 0x800 + 1))
            if found[0] >= 0.9:
                page = ART + base // 0x800 * ART_STEP
                large = decode(self.sources.wa, True, page, page + 0x2640, 102, (0, 0, 102, 96))[0]
                big = self.up.color(np.pad(large, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge"), 8, 0.5)
                big = Image.fromarray(big[PAD * 8:-PAD * 8, PAD * 8:-PAD * 8])
                _, x, y, w, h = found
                view = big.resize((rgb.shape[1] * 8, rgb.shape[0] * 8), Image.LANCZOS, box=(x * 8, y * 8, (x + w) * 8, (y + h) * 8))
                view = np.asarray(view, np.float32)
                # Match the small picture's own brightness and tint.
                low = view.reshape(rgb.shape[0], 8, rgb.shape[1], 8, 3).mean((1, 3))
                drift = ndimage.gaussian_filter(rgb.astype(np.float32) - low, (3, 3, 0))
                drift = np.stack([np.asarray(Image.fromarray(drift[..., c]).resize(view.shape[1::-1], Image.BICUBIC)) for c in range(3)], -1)
                view = np.clip(view + drift, 0, 255).astype(np.uint8)
                return box, np.dstack([view, np.full(view.shape[:2], 255, np.uint8)]), None, marked
        whole = len(cells) == 1 and not info["mesh"]
        if whole:
            out, glass = self.piece((key, *cells[0]), split)
            return box, out, glass if split else None, marked
        out, glass = self.enlarge(rgb, mask, flag, scale, blend, split, self.is_light(key))
        inside = lambda c, d: c != d and d[0] <= c[0] and d[1] <= c[1] and c[0] + c[2] <= d[0] + d[2] and c[1] + c[3] <= d[1] + d[3]
        for cell in sorted(cells, key=lambda c: c[2] * c[3], reverse=True):
            # Part of a larger piece: a second version would leave a seam.
            if any(inside(cell, other) for other in cells) and not self.is_small(self.components[self.home[(key, *cell)]]):
                continue
            part, clear = self.piece((key, *cell), split)
            # A piece may run past the end of its page.
            x0, y0 = max(cell[0], box[0]), max(cell[1], box[1])
            x1, y1 = min(cell[0] + cell[2], box[2]), min(cell[1] + cell[3], box[3])
            if x1 <= x0 or y1 <= y0:
                continue
            at = np.s_[(y0 - box[1]) * 8:(y1 - box[1]) * 8, (x0 - box[0]) * 8:(x1 - box[0]) * 8]
            of = np.s_[(y0 - cell[1]) * 8:(y1 - cell[1]) * 8, (x0 - cell[0]) * 8:(x1 - cell[0]) * 8]
            out[at] = part[of]
            if split:
                glass[at] = clear[of]
        return box, out, glass if split else None, marked

    def save(self, key, result):
        box, picture, glass, marked = result
        name = hashlib.sha1(key.encode()).hexdigest()[:16]
        folder = os.path.join(self.args.out, name[:2])
        os.makedirs(folder, exist_ok=True)

        def write(suffix, alpha):
            image = np.dstack([picture[..., :3], alpha])
            path = f"{name[:2]}/{name}{suffix}.webp"
            if (alpha == 255).all():
                image = image[..., :3]
            Image.fromarray(image).save(os.path.join(self.args.out, path), quality=self.args.quality, method=4, alpha_quality=95, exact=False)
            return path

        alpha = picture[..., 3]
        entry = [write("", alpha), box[0], box[1], box[2] - box[0], box[3] - box[1], marked]
        if glass is not None:
            share = glass.astype(np.uint16)
            clear = (alpha * share // 255).astype(np.uint8)
            entry += [write("s", alpha - clear), write("g", clear)]
        return key, entry

    def run(self):
        os.makedirs(self.args.out, exist_ok=True)
        index_path = os.path.join(self.args.out, "index.json")
        parts = self.args.part.split("/")
        target = index_path if parts[1] == "1" else os.path.join(self.args.out, f"part-{parts[0]}.json")
        index = {}
        for known in {index_path, target} if self.args.resume else ():
            if os.path.exists(known):
                with open(known) as handle:
                    index.update(usable(json.load(handle)))
        self.names, self.thumbs = [], []
        keys = [k for k in self.textures if self.args.only is None or self.args.only in k or k in self.args.only.split(";")]
        keys = sorted(k for k in keys if k not in index)
        # Textures that share a picture stay in one process.
        keys = [k for k in keys if int(hashlib.sha1(str(self.family(k)).encode()).hexdigest(), 16) % int(parts[1]) == int(parts[0])]
        if self.args.limit:
            keys = keys[::max(1, len(keys) // self.args.limit)]
        started = time.time()
        pending = []
        # Whatever is finished stays usable by --resume after an interruption.
        try:
            with ThreadPoolExecutor(self.args.workers) as pool:
                for n, key in enumerate(keys):
                    result = self.build(key, self.textures[key])
                    if result is not None:
                        pending.append(pool.submit(self.save, key, result))
                    while len(pending) > self.args.workers * 3:
                        name, entry = pending.pop(0).result()
                        index[name] = entry
                    if n % 100 == 99:
                        print(f"{n + 1}/{len(keys)} textures, {time.time() - started:.0f} s", flush=True)
                for job in pending:
                    name, entry = job.result()
                    index[name] = entry
        finally:
            with open(target + ".new", "w") as handle:
                json.dump({"schema": SCHEMA, "revision": REVISION, "textures": index}, handle, separators=(",", ":"))
            os.replace(target + ".new", target)
        report = {"names": sorted(self.names)[:40], "thumbnails": sorted(self.thumbs)}
        with open(os.path.join(self.args.out, f"report-{parts[0]}.json"), "w") as handle:
            json.dump(report, handle)
        print(f"FM_HD_PACK_OK · {len(index)} textures in {time.time() - started:.0f} s")

    def family(self, key):
        number, _, base, _, stride, _ = parse(key)
        if number >= 10 or stride in (40, 48, 102):
            return number, base
        return number


def merge(out):
    index = {}
    # A single job has already written the whole index itself.
    whole = [os.path.join(out, "index.json")]
    for path in sorted(glob.glob(os.path.join(out, "part-*.json"))) or whole:
        with open(path) as handle:
            index.update(json.load(handle)["textures"])
    with open(os.path.join(out, "index.json.new"), "w") as handle:
        json.dump({"schema": SCHEMA, "revision": REVISION, "textures": index}, handle, separators=(",", ":"))
    os.replace(os.path.join(out, "index.json.new"), os.path.join(out, "index.json"))
    print(f"FM_HD_PACK_MERGED · {len(index)} textures")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cache", default=os.environ.get("FM_IMPORT_CACHE"))
    parser.add_argument("--survey")
    parser.add_argument("--out", required=True)
    parser.add_argument("--models")
    parser.add_argument("--serif", default="/System/Library/Fonts/Supplemental/Times New Roman.ttf")
    parser.add_argument("--device", default="mps" if torch.backends.mps.is_available() else "cuda" if torch.cuda.is_available() else "cpu")
    parser.add_argument("--quality", type=int, default=90)
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--part", default="0/1")
    parser.add_argument("--only")
    parser.add_argument("--limit", type=int, default=0)
    parser.add_argument("--resume", action="store_true")
    parser.add_argument("--merge", action="store_true")
    parser.add_argument("--thumbnails", type=int, default=1)
    args = parser.parse_args()
    if args.merge:
        merge(args.out)
        return
    if args.serif and not os.path.exists(args.serif):
        args.serif = None
    if not args.cache or not args.survey or not args.models:
        parser.error("--cache, --survey and --models are required")
    Builder(args).run()


if __name__ == "__main__":
    main()
