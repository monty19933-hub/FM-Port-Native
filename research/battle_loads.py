#!/usr/bin/env python3
"""How long the original takes over each step of an attack.

    battle_loads.py jobs MEASURES... -o JOBS
    battle_loads.py pack MEASURES... --drawn DRAWN... -o app/controls/battle_loads.fmfx

MEASURES are private logs of the disc in the harness, one battle a line:

    [attacker, defender, [[phase, fields, processor, chip, number], ...]]

with one entry for each pass from the launch (phase 12) on: how many fields it
stayed, and when the processor and the graphics chip were done, in lines from
its start. The chip can only be timed when it is the later one.

`jobs` writes what battle_loads.gd has to look at, a line for each battle, and
that writes DRAWN: what the rule of `app/controls/battle_loads.gd` gives for the
same pictures in the port. `pack` puts both together. For each card, as the
attacker and as the one that strikes back, and each step it keeps three bytes
in units of five lines: the processor against a usual opponent, the chip, and
what the rule gives for the picture that the chip was timed with. What another
opponent costs the processor hardly changes from step to step and is one number.

Nothing of the game is in this file, and only times go into the table.
"""
import argparse
import collections
import json
import struct
import zlib
from pathlib import Path

import numpy as np

CARDS = 723
UNIT = 6
DRAWN = 2  # steps that the chip is behind
# Their attack takes one of several ways through the arena.
ASTRAY = {5, 51, 80, 92, 102, 123, 134, 151, 201, 269, 295, 357, 384, 397, 398, 404, 415, 439, 462, 514,
          517, 522, 528, 537, 547, 561, 570, 579, 584}
CROWDED = 300  # below this the chip is never what the original waits for
AROUND = 6
USUAL = {False: 187, True: 428}  # the opponents that the costs are counted from


def battles(paths):
    """(attacker, defender, reply) -> an array of processor and chip for each step"""
    result = {}
    for path in paths:
        for line in path.read_text().splitlines():
            a, d, rows = json.loads(line)
            for reply in (False, True):
                part = [r[2:4] for r in rows[:-1] if (r[0] >= 16 if reply else r[0] <= 13)]
                if len(part) > 5 and len(part) > len(result.get((a, d, reply), ())):
                    result[a, d, reply] = np.array(part, float)
    return result


def chip_of(times):
    return np.where(times[:, 1] > times[:, 0] + 4, times[:, 1], np.nan)


def crowded(times):
    """The steps whose picture has to be looked at."""
    hot = np.flatnonzero(np.nan_to_num(chip_of(times)) > CROWDED)
    near = {int(i) + k for i in hot for k in range(-AROUND, AROUND + 1)}
    return sorted(i for i in near if DRAWN <= i < len(times))


def jobs(measured):
    rows = collections.defaultdict(lambda: ["", ""])
    for (a, d, reply), times in measured.items():
        rows[a, d][reply] = ".".join(str(i - DRAWN) for i in crowded(times) if i % 2 == 0)
    return ["%d,%d,1,%s,%s" % (a, d, *part) for (a, d), part in sorted(rows.items()) if any(part)]


def costs(measured, reply, rounds=4):
    """What each opponent costs the processor, less the usual one."""
    by_card = collections.defaultdict(list)
    for (a, d, back), times in measured.items():
        if back == reply:
            by_card[d if reply else a].append((a if reply else d, times[:, 0]))
    cost = collections.defaultdict(float)
    for _ in range(rounds):
        found = collections.defaultdict(list)
        for row in by_card.values():
            size = max(len(t) for _o, t in row)
            table = np.full((len(row), size), np.nan)
            for i, (other, times) in enumerate(row):
                table[i, :len(times)] = times - cost[other]
            for i, (other, times) in enumerate(row):
                rest = np.delete(table, i, 0)[:, :len(times)]
                known = np.isfinite(rest).any(0) if len(rest) else np.zeros(len(times), bool)
                if known.sum() > 5:
                    found[other].append((float(np.median(times[known] - np.nanmean(rest[:, known], 0))), min(int(known.sum()), 60)))
        cost.update({o: sum(v * n for v, n in f) / sum(n for _v, n in f) for o, f in found.items()})
        usual = cost[USUAL[reply]]
        cost = collections.defaultdict(float, {o: v - usual for o, v in cost.items()})
    return cost


def card_rows(card, reply, measured, drawn, cost):
    """The three bytes of each step, and in how many battles it was measured."""
    mine = [((a, d, back), a if reply else d, times) for (a, d, back), times in measured.items() if back == reply and (d if reply else a) == card]
    if not mine:
        return b"", 0
    size = max(len(times) for _k, _o, times in mine)
    work, extra, rule = (np.full((len(mine), size), np.nan) for _ in range(3))
    for i, (key, other, times) in enumerate(mine):
        work[i, :len(times)] = times[:, 0] - cost[other]
        seen = drawn.get(key)
        if seen:
            steps = np.array(sorted(seen))
            rows = np.arange(len(times))
            near = np.abs(rows[:, None] - DRAWN - steps[None]).min(1) <= 2
            rule[i, :len(times)] = np.where(near, np.interp(rows - DRAWN, steps, [seen[s] for s in steps]), np.nan)
            extra[i, :len(times)] = chip_of(times) - rule[i, :len(times)]
    known = [i for i in range(len(mine)) if np.isfinite(rule[i]).any()]
    processor = np.nanmean(work, 0)
    chip, same = np.zeros(size), np.zeros(size)
    if known:
        if card in ASTRAY:
            # The pictures of another way tell nothing here, only their usual times.
            usual = [float(np.nanmedian(extra[i])) for i in known if np.isfinite(extra[i]).any()]
            more = np.full(size, np.median(usual) if usual else np.nan)
        else:
            count = np.isfinite(extra).sum(0)
            more = np.where(count > 0, np.nansum(np.where(np.isfinite(extra), extra, 0), 0) / np.maximum(count, 1), np.nan)
        sure = np.flatnonzero(np.isfinite(more))
        first = max(known, key=lambda i: np.isfinite(rule[i]).sum())
        if len(sure):
            guess = np.interp(np.arange(size), sure, more[sure])
            for step in range(size):
                have = [i for i in ([first] + known) if np.isfinite(rule[i, step])]
                if not have:
                    continue
                i = have[0]
                time = rule[i, step] + guess[step]
                if not np.isfinite(more[step]):
                    # The chip was the earlier one here.
                    time = min(time, work[i, step] + cost[mine[i][1]])
                chip[step], same[step] = max(time, 0), rule[i, step]
    table = np.stack([processor, chip, same], 1)
    return np.clip(np.round(np.nan_to_num(table) / UNIT), 0, 255).astype(np.uint8).tobytes(), len(mine)


def pack(measured, drawn):
    cost = {reply: costs(measured, reply) for reply in (False, True)}
    head, body, tally = bytearray(8 * 2 * CARDS), bytearray(), collections.Counter()
    for card in range(1, CARDS):
        for reply in (False, True):
            rows, count = card_rows(card, reply, measured, drawn, cost[reply])
            struct.pack_into("<IHh", head, 8 * (2 * card + reply), len(head) + len(body),
                             len(rows) // 3 | (0x8000 if card in ASTRAY else 0), round(cost[reply][card]))
            body += rows
            tally["tracks"] += count > 0
            tally["measured %d times" % count] += 1
    return bytes(head + body), dict(tally)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("action", choices=("jobs", "pack"))
    parser.add_argument("measures", nargs="+", type=Path)
    parser.add_argument("--drawn", nargs="+", type=Path, default=[])
    parser.add_argument("-o", "--output", type=Path, required=True)
    options = parser.parse_args()
    measured = battles(options.measures)
    if options.action == "jobs":
        lines = jobs(measured)
        options.output.write_text("".join(line + "\n" for line in lines))
        print(len(measured), "measured attacks,", len(lines), "battles to look at")
        return
    drawn = {}
    for path in options.drawn:
        for line in path.read_text().splitlines():
            row = json.loads(line)
            drawn[row["a"], row["d"], row["reply"]] = {int(k): v for k, v in row["drawn"].items()}
    raw, tally = pack(measured, drawn)
    packed = zlib.compress(raw, 9)
    options.output.write_bytes(b"FML1" + struct.pack("<I", len(raw)) + packed)
    print(tally, "with pictures", len(drawn), "bytes", len(raw), len(packed) + 8)


if __name__ == "__main__":
    main()
