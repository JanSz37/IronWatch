#!/usr/bin/env python3
"""Checks the rep detector on your own sets.

  motion.py [folder]   folder with activity files and logs copied by "run.sh motion" (default: newest in motion/)

Every SET line of the log is matched by time with the raw wrist movement in the activity file.
"""
import glob, os, struct, sys
from datetime import datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from detector import count

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
FIT_EPOCH = 631065600
BASE = {0: 'B', 1: 'b', 2: 'B', 3: 'h', 4: 'H', 5: 'i', 6: 'I', 7: 's', 8: 'f', 9: 'd', 10: 'B', 11: 'H', 12: 'I', 13: 'B', 14: 'q', 15: 'Q', 16: 'Q'}
ACCELEROMETER_DATA, SENSOR_CALIBRATION = 165, 167


def messages(path):
    """Yields (global message number, {field number: tuple of values}) from a FIT file."""
    data = open(path, 'rb').read()
    at, end, kinds = data[0], data[0] + struct.unpack('<I', data[4:8])[0], {}
    while at < end:
        head = data[at]
        at += 1
        if head & 0x80:  # compressed timestamp
            local = head >> 5 & 3
        else:
            local = head & 15
        if not head & 0x80 and head & 0x40:
            order = '>' if data[at + 1] else '<'
            number, fields = struct.unpack(order + 'H', data[at + 2:at + 4])[0], data[at + 4]
            at += 5
            layout = [tuple(data[at + 3 * i:at + 3 * i + 3]) for i in range(fields)]
            at += 3 * fields
            extra = 0
            if head & 0x20:  # developer fields are skipped
                extra = sum(data[at + 1 + 3 * i + 1] for i in range(data[at]))
                at += 1 + 3 * data[at]
            kinds[local] = (order, number, layout, extra)
            continue
        order, number, layout, extra = kinds[local]
        values = {}
        for field, size, base in layout:
            code = BASE[base & 31]
            if code != 's' and size % struct.calcsize(code) == 0:
                values[field] = struct.unpack(order + str(size // struct.calcsize(code)) + code, data[at:at + size])
            at += size
        at += extra
        yield number, values


def movement(path):
    """All samples as (epoch seconds, [x, y, z] in mG), sorted by time."""
    samples, scale = [], None
    for number, v in messages(path):
        if number == SENSOR_CALIBRATION and v.get(0, (0,))[0] == 0:
            factor, divisor, shift = v[1][0], v[2][0], v[3][0]
            offset = v.get(4, (0, 0, 0))
            matrix = [m / 65535 for m in v.get(5, (65535, 0, 0, 0, 65535, 0, 0, 0, 65535))]
            scale = factor, divisor, shift, offset, matrix
        if number != ACCELEROMETER_DATA:
            continue
        start = v[253][0] + FIT_EPOCH + v.get(0, (0,))[0] / 1000
        if 5 in v:
            axes = [[1000 * a for a in v[f]] for f in (5, 6, 7)]
        elif 8 in v:
            axes = [v[f] for f in (8, 9, 10)]
        elif scale:
            factor, divisor, shift, offset, m = scale
            raw = [[a - shift - offset[k] for a in v[f]] for k, f in enumerate((2, 3, 4))]
            axes = [[1000 * factor / divisor * sum(m[3 * r + k] * raw[k][i] for k in range(3)) for i in range(len(raw[0]))] for r in range(3)]
        else:
            raise SystemExit(f'{path}: raw samples without calibration')
        n = len(axes[0])
        offsets = v.get(1) or [i * 1000 / n for i in range(n)]  # the watch writes one second per message
        samples += [(start + o / 1000, [a[i] for a in axes]) for i, o in enumerate(offsets) if o != 0xFFFF and i < n]
    return sorted(samples)


def at_25_hz(samples, start, end):
    """Newest sample for every 40 ms, like the live data on the watch."""
    result, i, t = [], 0, start
    while t <= end and i < len(samples):
        while i + 1 < len(samples) and samples[i + 1][0] <= t:
            i += 1
        if samples[i][0] <= t:
            result.append(samples[i][1])
        t += 0.04
    return result


def recorded_sets(folder):
    """SET lines with later EDIT corrections: [session, exercise, detected, reps, start, end]."""
    lines = []
    for path in sorted(glob.glob(folder + '/*.TXT')):
        for line in open(path, encoding='utf-8', errors='replace'):
            if line.strip() not in lines:
                lines.append(line.strip())
    sets = {}
    for line in lines:
        f = line.split(';')
        if f[0] == 'SET' and len(f) >= 9:
            sets[f[1], f[2]] = [f[3], f[5], f[6], int(f[7]), int(f[8])]
        elif f[0] == 'EDIT' and (f[1], f[2]) in sets:
            sets[f[1], f[2]][2] = f[4]
    return sets


def main():
    folders = sys.argv[1:] or sorted(glob.glob(os.path.join(ROOT, 'motion', '*')))[-1:]
    if not folders:
        raise SystemExit(__doc__)
    errors = []
    for folder in folders:
        sets = recorded_sets(folder)
        for path in sorted(glob.glob(folder + '/*.[fF][iI][tT]')):
            samples = movement(path)
            if not samples:
                print(os.path.basename(path), 'has no movement data. Was "Motion log" on?')
                continue
            for exercise, detected, reps, start, end in sets.values():
                if start < samples[0][0] - 5 or end > samples[-1][0] + 5:
                    continue
                if '/' in reps:
                    print(f'{datetime.fromtimestamp(start):%d %b %H:%M}  {exercise:24} one-handed, skipped')
                    continue
                now = count(at_25_hz(samples, start, end))
                errors.append(now - int(reps))
                print(f'{datetime.fromtimestamp(start):%d %b %H:%M}  {exercise:24} real {reps:>3}  watch {detected:>4}  detector {now:>3}')
    if not errors:
        print('No sets to check yet. Turn on "Motion log", train, then run this again.')
    if errors:
        print(f'{len(errors)} sets: exact {sum(e == 0 for e in errors)}, within 1 {sum(abs(e) <= 1 for e in errors)}, bias {sum(errors) / len(errors):+.1f}')


if __name__ == '__main__':
    main()
