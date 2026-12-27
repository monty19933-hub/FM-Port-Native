#!/usr/bin/env python3
"""Rebuild USA arena light columns from private 136-byte field logs.

Usage: python3 research/arena_light.py TRACE_DIR [--apply]
Requires NumPy. Run without --apply first. Updates the lighting
columns of existing tracks and builds the defender return camera table. See VERIFY_V01238.
"""

import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import zlib

import numpy as np

CONTROLS = Path(__file__).resolve().parents[1] / "app" / "controls"
ROW = re.compile(r"\s*(\d+)\s*:\s*(\[.*\]),?\s*$")


def samples(directory, key, prefix="endcam"):
    return np.fromfile(directory / f"{prefix}{key}.raw", dtype="u1").reshape(-1, 136)


def phase(trace, number):
    return int(np.flatnonzero(trace[:, 98] == number)[0])


def columns(trace):
    xyz = trace[:, 20:32].copy().view("<i4")
    if not np.array_equal(xyz, xyz.astype("<i2")):
        raise ValueError("camera outside signed word range")
    return np.column_stack((trace[:, :18], xyz.astype("<i2").view("u1"),
                            trace[:, 128:135], np.minimum(168, trace[:, 135])))


def unpack(encoded):
    raw = zlib.decompress(base64.b64decode(encoded, validate=True))
    count = len(raw) // 32
    deltas = np.frombuffer(raw, dtype="<i2", count=12 * count).reshape(12, count)
    camera = deltas.cumsum(axis=1).T.astype("<i2").copy().view("u1")
    lighting = np.frombuffer(raw, dtype="u1", offset=24 * count).reshape(8, count)
    return raw, np.column_stack((camera, lighting.T))


def calibrate(trace, origin, previous):
    # Sample every second field. A few legacy contact spans start a field
    # or two later. Only accept a match for the *whole* camera segment.
    base = origin + 2 + 2 * np.arange(len(previous))
    raw = columns(trace)
    index = np.arange(len(raw))
    # RAM 0x9afa2 toggles on changing ordering table. Never borrow from
    # either side of that boundary, even if the viewpoint stays fixed.
    switches = np.r_[trace[1:, 106] != trace[:-1, 106], True]
    last = np.minimum.accumulate(np.where(switches, index, len(raw))[::-1])[::-1]
    for shift in (0, 1, 2):
        start = base + shift
        if start[-1] >= len(raw):
            break
        stop = last[start]
        before = raw[start]
        after = raw[stop]
        if not np.array_equal(previous[:, :24], before[:, :24]):
            continue
        if not np.array_equal(previous[:, :24], after[:, :24]):
            raise ValueError("camera changed inside ordering table")
        # A short packet chain can end before the background is emitted.
        # In that case preserve the original, including its dimmer.
        updated = np.where((after[:, 30] == 3)[:, None], after, before)
        if np.array_equal(previous, before) or np.array_equal(previous, updated):
            return updated
    raise ValueError("camera or lights do not match the reference recording")


def spans(directory, name, key, entry):
    if name in ("matchup_keys", "guard_keys"):
        prefix = "pair27_" if name == "matchup_keys" else "shield27_"
        trace = samples(directory, key, prefix)
        yield entry[0][-1], [(trace, phase(trace, 12), entry[0][0])]
        yield entry[3], [(trace, phase(trace, 6) - 96, 48 + sum(entry[2][:3]))]
    else:
        lead = samples(directory, key)
        if name == "arena_motion":
            back = samples(directory, 1000 + key)
            yield entry[-1], [(lead, phase(lead, 6) - 96, entry[0]),
                              (back, phase(back, 7), entry[1]),
                              (lead, phase(lead, 12), entry[2])]
        else:
            yield entry[-1], [(lead, phase(lead, 12), entry[0])]


def rebuild(directory, pattern):
    results = {}
    old_hash = hashlib.sha256()
    new_hash = hashlib.sha256()
    geometry = hashlib.sha256()
    total = changes = missing = 0
    for file in sorted(CONTROLS.glob(pattern + ".gd")):
        lines = file.read_text(encoding="utf8").splitlines(keepends=True)
        for line, row in enumerate(lines):
            match = ROW.fullmatch(row)
            if not match:
                continue
            key, value = int(match[1]), json.loads(match[2])
            for encoded, parts in spans(directory, file.stem, key, value):
                raw, previous = unpack(encoded)
                offset = 0
                windows = []
                for trace, origin, count in parts:
                    windows.append(calibrate(trace, origin, previous[offset:offset+count]))
                    offset += count
                current = np.concatenate(windows)
                if not np.array_equal(previous[:, :24], current[:, :24]):
                    raise ValueError(f"camera mismatch: {file.stem} / {key}")
                total += len(previous)
                changes += np.count_nonzero((current != previous).any(axis=1))
                missing += np.count_nonzero(current[:, 30] != 3)
                geometry.update(current[:, :24].tobytes())
                old_hash.update(previous.tobytes())
                new_hash.update(current.tobytes())
                if np.array_equal(previous, current):
                    continue
                data = raw[:24 * len(current)] + current[:, 24:].T.tobytes()
                new = base64.b64encode(zlib.compress(data, 9)).decode("ascii")
                if not np.array_equal(unpack(new)[1], current) or lines[line].count(encoded) != 1:
                    raise ValueError("non-roundtripping camera data")
                lines[line] = lines[line].replace(encoded, new)
        results[file] = "".join(lines)
    print(pattern, total, "changed", changes, "no complete set", missing)
    print("positions", geometry.hexdigest())
    print("before", old_hash.hexdigest(), "after", new_hash.hexdigest())
    return results


def return_paths(directory, motion):
    # Phases 10 and 11 vary with the defender even after the pan.
    # Verify the concatenated opening against phase 6..12 for every card.
    table = {}
    for line in motion.splitlines():
        match = ROW.fullmatch(line)
        if match:
            table[int(match[1])] = json.loads(match[2])
    if len(table) != 621:
        raise ValueError("incomplete motion survey")
    header = unpack(table[558][-1])[1][:138]
    result = ["extends RefCounted", "", "# Phase 10 through 11, attacker 558. Generated by research/arena_light.py.",
              "# Defender ID: [tick count, delta-coded camera and lighting].",
              "const TABLE := {"]
    digest = hashlib.sha256()
    total = tail = missing = 0
    for key, info in sorted(table.items()):
        trace = samples(directory, key + 1000)
        start = phase(trace, 6) - 96
        stop = phase(trace, 12)
        if (stop-start) % 2 or phase(trace, 10) != start+2*(138+info[1]):
            raise ValueError(f"unexpected phase lengths for {key}")
        opening = calibrate(trace, start, columns(trace)[start+2:stop+2:2])
        lead = unpack(table[558][-1])[1] if key == 9 else None
        reverse = unpack(info[-1])[1][info[0]:info[0]+info[1]]
        if not np.array_equal(opening[:138], header) or not np.array_equal(opening[138:138+info[1]], reverse):
            raise ValueError(f"unmatched lead or defender close-up for {key}")
        if lead is not None and not np.array_equal(opening, lead[:len(opening)]):
            raise ValueError("558 vs 009 shared path mismatch")
        digest.update(opening.tobytes())
        total += len(opening)
        if key == 9:
            continue
        end = opening[138+info[1]:]
        missing += np.count_nonzero(end[:, 30] != 3)
        tail += len(end)
        positions = end[:, :24].copy().view("<i2")
        positions[1:] = np.diff(positions, axis=0)
        raw = positions.T.tobytes() + end[:, 24:].T.tobytes()
        encoded = base64.b64encode(zlib.compress(raw, 9)).decode("ascii")
        if not np.array_equal(unpack(encoded)[1], end):
            raise ValueError(f"cannot serialize return {key}")
        result.append(f'\t{key}:[{len(end)},"{encoded}"],')
    result.append("}")
    print("openings", total, "returns", tail, "no complete set", missing, digest.hexdigest())
    return {CONTROLS / "arena_return.gd": "\n".join(result) + "\n"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace_dir", type=Path)
    parser.add_argument("--apply", action="store_true")
    options = parser.parse_args()
    outputs = {}
    for table in ("finish_bank*", "arena_motion", "matchup_keys", "guard_keys"):
        outputs.update(rebuild(options.trace_dir, table))
    outputs.update(return_paths(options.trace_dir, outputs[CONTROLS / "arena_motion.gd"]))
    if options.apply:
        for path, data in outputs.items():
            if not path.exists() or path.read_text(encoding="utf8") != data:
                path.write_text(data, encoding="utf8")
