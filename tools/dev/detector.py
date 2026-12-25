#!/usr/bin/env python3
"""Tunes and checks the rep detector on the public MM-Fit smartwatch recordings.

  detector.py fetch   download only watch acceleration and labels (184 MB) and cut out the sets
  detector.py check   score the current settings; odd workouts were never used for tuning

The settings below must match source/RepDetector.mc. Data stays in ~/.cache/ironwatch-mmfit.
"""
import array, ast, bisect, csv, glob, io, json, os, struct, sys, urllib.request, zipfile
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor

URL = 'https://s3.eu-west-2.amazonaws.com/vradu.uk/mm-fit.zip'
CACHE = os.path.expanduser('~/.cache/ironwatch-mmfit')
SMOOTHING, BASELINE, THRESHOLD, PEAK_DECAY = 0.25, 0.04, 0.25, 0.995
MIN_PEAK, MIN_MOVEMENT, MIN_HALF, WEAK_END, WEAK_INNER = 40, 40, 6, 0.6, 0.35
D = 0.7071
DIRECTIONS = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (D, D, 0), (D, -D, 0), (D, 0, D), (D, 0, -D), (0, D, D), (0, D, -D)]
UPPER = ('pushups', 'dumbbell_shoulder_press', 'dumbbell_rows', 'tricep_extensions', 'bicep_curls', 'lateral_shoulder_raises')


def median(values):
    return sorted(values)[len(values) // 2]


def half_cycles(samples):
    """Same steps as RepDetector.addSample and halfCycles. Samples are [x, y, z] in mG at 25 Hz."""
    first, second, base = [0] * 3, [0] * 3, [0] * 3
    n = len(DIRECTIONS)
    side, peak, energy, events = [0] * n, [MIN_PEAK] * n, [0.0] * n, [[] for _ in range(n)]
    for t, s in enumerate(samples):
        for k in range(3):
            if t == 0:
                first[k] = second[k] = base[k] = s[k]
            first[k] += SMOOTHING * (s[k] - first[k])
            second[k] += SMOOTHING * (first[k] - second[k])
            base[k] += BASELINE * (second[k] - base[k])
        v = [second[k] - base[k] for k in range(3)]
        for c, d in enumerate(DIRECTIONS):
            u = v[0] * d[0] + v[1] * d[1] + v[2] * d[2]
            size = abs(u)
            energy[c] += u * u
            peak[c] = max(peak[c] * PEAK_DECAY, size, MIN_PEAK)
            if size <= THRESHOLD * peak[c]:
                continue
            now = 1 if u > 0 else -1
            if now != side[c]:
                side[c] = now
                events[c].append([t, size])
            elif size > events[c][-1][1]:
                events[c][-1][1] = size
    e = events[max(range(n), key=lambda c: energy[c])]
    if len(e) < 3:
        return []
    weak = WEAK_END * median([a for _, a in e])
    while e and e[0][1] < weak:
        e.pop(0)
    while e and e[-1][1] < weak:
        e.pop()
    i = 0
    while i + 1 < len(e):
        if e[i + 1][0] - e[i][0] < MIN_HALF:
            del e[i:i + 2]
        else:
            i += 1
    if not e or median([a for _, a in e]) < MIN_MOVEMENT:
        return []
    if len(e) < 5:
        return e
    weak, i = WEAK_INNER * median([a for _, a in e]), 1
    while i + 1 < len(e):
        if e[i][1] < weak:
            e[i - 1:i + 2] = [[e[i - 1][0], max(e[i - 1][1], e[i + 1][1])]]
        else:
            i += 1
    return e


def count(samples):
    return (len(half_cycles(samples)) + 1) // 2


class HttpFile(io.RawIOBase):
    """Reads parts of the archive, so the 1.7 GB file is never downloaded whole."""

    def __init__(self):
        self.size = int(urllib.request.urlopen(urllib.request.Request(URL, method='HEAD')).headers['Content-Length'])
        self.at = 0

    def seekable(self): return True

    def readable(self): return True

    def tell(self): return self.at

    def seek(self, offset, whence=0):
        self.at = offset + (0, self.at, self.size)[whence]
        return self.at

    def readinto(self, buffer):
        if self.at >= self.size or not len(buffer):
            return 0
        end = min(self.at + len(buffer), self.size) - 1
        data = urllib.request.urlopen(urllib.request.Request(URL, headers={'Range': f'bytes={self.at}-{end}'}), timeout=60).read()
        buffer[:len(data)] = data
        self.at += len(data)
        return len(data)


def archive():
    return zipfile.ZipFile(io.BufferedReader(HttpFile(), 1 << 20))


def download(info):
    path = os.path.join(CACHE, os.path.basename(info.filename))
    if not os.path.exists(path):
        data = archive().read(info)
        open(path, 'wb').write(data)


def load(path):
    """Columns of a float64 .npy file, without needing numpy."""
    with open(path, 'rb') as f:
        assert f.read(6) == b'\x93NUMPY'
        size = struct.unpack('<H', f.read(2))[0] if f.read(2)[0] == 1 else struct.unpack('<I', f.read(4))[0]
        head = ast.literal_eval(f.read(size).decode())
        assert head['descr'] == '<f8'
        a = array.array('d')
        a.frombytes(f.read())
    rows, cols = head['shape']
    return [a[i * rows:(i + 1) * rows] if head['fortran_order'] else a[i::cols] for i in range(cols)]


def cut(labels):
    """Every labelled set from both wrists at 25 Hz, with 3 s before and 2 s after."""
    name, out = os.path.basename(labels)[:3], []
    for wrist in 'lr':
        path = f'{CACHE}/{name}_sw_{wrist}_acc.npy'
        if not os.path.exists(path):
            continue
        frame, time, *axes = load(path)
        for start, end, reps, exercise in csv.reader(open(labels)):
            start, end = int(start), int(end)
            i, j = bisect.bisect_left(frame, start - 90), bisect.bisect_right(frame, end + 60)
            if j - i < 200:
                continue
            samples, k, t = [], i, time[i]
            while t <= time[j - 1]:
                while k + 1 < j and time[k + 1] <= t:
                    k += 1
                samples.append([round(axis[k] / 9.80665 * 1000) for axis in axes[:3]])
                t += 40
            at = lambda f: int((time[min(f, len(time) - 1)] - time[i]) / 40)
            out.append(dict(workout=name, exercise=exercise.strip(), reps=int(reps), samples=samples,
                            start=at(bisect.bisect_left(frame, start)), end=at(bisect.bisect_right(frame, end))))
    return out


def fetch():
    os.makedirs(CACHE, exist_ok=True)
    wanted = [i for i in archive().infolist() if i.filename.endswith(('sw_l_acc.npy', 'sw_r_acc.npy', 'labels.csv'))]
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(download, wanted))
    with ProcessPoolExecutor() as pool:
        sets = [s for part in pool.map(cut, sorted(glob.glob(CACHE + '/*_labels.csv'))) for s in part]
    json.dump(sets, open(CACHE + '/sets.json', 'w'))
    print(len(sets), 'sets')


def error(s):
    # Curls were done with alternating arms and counted together, so one wrist sees half of them.
    reps = s['reps'] / 2 if s['exercise'] == 'bicep_curls' else s['reps']
    errors = [count(x) - reps for x in (s['samples'][s['start']:s['end']], s['samples'])]
    return s, [0 if abs(e) == 0.5 else e for e in errors]


def check():
    sets = [s for s in json.load(open(CACHE + '/sets.json')) if s['exercise'] in UPPER and s['reps'] >= 4 and s['end'] - s['start'] >= 75]
    result = defaultdict(list)
    with ProcessPoolExecutor() as pool:
        for s, (clean, padded) in pool.map(error, sets, chunksize=16):
            half = 'held out' if int(s['workout'][1:]) % 2 else 'tuning'
            result[half, 'set only'].append(clean)
            result[half, 'with setup'].append(padded)
    for (half, kind), e in sorted(result.items()):
        print(f'{half:9} {kind:11} {len(e)} sets  exact {sum(x == 0 for x in e) / len(e):.0%}  '
              f'within 1 {sum(abs(x) <= 1 for x in e) / len(e):.0%}  bias {sum(e) / len(e):+.1f}')


if __name__ == '__main__':
    {'fetch': fetch, 'check': check}.get(sys.argv[1] if len(sys.argv) > 1 else '', lambda: print(__doc__))()
