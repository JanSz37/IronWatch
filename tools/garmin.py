#!/usr/bin/env python3
"""Adds real sets to recorded activities, so that Garmin Connect lists exercises, weights and reps.

  garmin.py convert activity.fit ... out_folder   write activity-sets.fit files for import on connect.garmin.com
  garmin.py search word ...                       find Garmin's name for an exercise, for "garmin" in plan.json

An app on the watch cannot write Garmin's sets, so it stores them in its own fields and this script
translates them. Garmin's exercise list comes from its public FIT SDK and is kept in ~/.cache/ironwatch-fit.
"""
import hashlib, io, json, os, re, struct, sys, urllib.request, zipfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
PROFILE = os.path.expanduser('~/.cache/ironwatch-fit/sdk.whl')
PROFILE_URL = 'https://files.pythonhosted.org/packages/46/32/e2efd62fe29df476c69116f567cf4dba76f94348d3c09e7af5fd0ac5accc/garmin_fit_sdk-21.223.0-py3-none-any.whl'
PROFILE_SHA256 = 'b954fe9fd535aeed13097e0a6e1a719caadd8d897fd4b175e4f84b45869f9c71'
SESSION, LAP, RECORD, SET = 18, 19, 20, 225
FIT_EPOCH = 631065600  # seconds from 1970 to the start of FIT time
UNKNOWN = 0xFFFF
SHIFT = 32  # seconds earlier than the original, which is then not taken for a duplicate; short timestamps need a multiple of 32
# Fields that hold a time, besides 253 in every message.
TIMES = {0: [4], SESSION: [2], LAP: [2], 34: [5]}


def garmin_exercises():
    """{category: (number, {exercise: number})}"""
    if not os.path.exists(PROFILE):
        os.makedirs(os.path.dirname(PROFILE), exist_ok=True)
        data = urllib.request.urlopen(PROFILE_URL, timeout=60).read()
        open(PROFILE, 'wb').write(data)
    data = open(PROFILE, 'rb').read()
    if hashlib.sha256(data).hexdigest() != PROFILE_SHA256:
        raise SystemExit(f'{PROFILE} is damaged. Delete it and try again.')
    text = zipfile.ZipFile(io.BytesIO(data)).read('garmin_fit_sdk/profile.py').decode()
    table = lambda name: {n: int(i) for i, n in re.findall(r"(\d+): '(\w+)'", (re.search(r"'%s': \{(.*?)\n\s*\}" % name, text, re.S) or ['', ''])[1])}
    return {category: (number, table(category + '_exercise_name')) for category, number in table('exercise_category').items()}


def code(exercise):
    """The number that stands for an exercise id in the activity file. The same as in source/Recording.mc."""
    result = 7
    for byte in exercise.encode():
        result = (result * 31 + byte) % 16777213
    return result


def plan_exercises():
    """{name or code on the watch: (category number, exercise number)} for exercises with "garmin" in plan.json."""
    known, result = garmin_exercises(), {}
    plan = json.load(open(os.path.join(ROOT, 'plan.json'), encoding='utf-8'))
    for part in plan.get('plans', [plan]):
        for e in part['exercises'] + part.get('extra', []):
            category, _, exercise = e.get('garmin', '').partition('/')
            if not category:
                continue
            if category not in known or (exercise and exercise not in known[category][1]):
                raise SystemExit(f'{e["name"]}: Garmin has no "{e["garmin"]}". Try: tools/garmin.py search {(exercise or category).replace("_", " ")}')
            result[e['name']] = result[code(e['id'])] = known[category][0], known[category][1][exercise] if exercise else UNKNOWN
    return result


def crc(data):
    table = [0, 0xCC01, 0xD801, 0x1400, 0xF001, 0x3C00, 0x2800, 0xE401, 0xA001, 0x6C00, 0x7800, 0xB401, 0x5000, 0x9C01, 0x8801, 0x4400]
    c = 0
    for byte in data:
        for nibble in (byte & 15, byte >> 4):
            c = (c >> 4) & 0xFFF ^ table[c & 15] ^ table[nibble]
    return c


def records(data):
    """Yields (start of record, local type, message number, byte order, {field: (position, size)}, {developer field: ...})."""
    at, end, kinds = data[0], data[0] + struct.unpack('<I', data[4:8])[0], {}
    while at < end:
        start, head = at, data[at]
        at += 1
        if not head & 0x80 and head & 0x40:
            order = '>' if data[at + 1] else '<'
            number, count = struct.unpack(order + 'H', data[at + 2:at + 4])[0], data[at + 4]
            at += 5
            fields = [(data[at + 3 * i], data[at + 3 * i + 1]) for i in range(count)]
            at += 3 * count
            extra = []
            if head & 0x20:
                extra = [(data[at + 1 + 3 * i], data[at + 2 + 3 * i]) for i in range(data[at])]
                at += 1 + 3 * data[at]
            kinds[head & 15] = (number, order, fields, extra)
            continue
        local = head >> 5 & 3 if head & 0x80 else head & 15
        number, order, fields, extra = kinds[local]
        places, custom = {}, {}
        for group, target in ((fields, places), (extra, custom)):
            for field, size in group:
                target[field] = (at, size)
                at += size
        yield start, local, number, order, places, custom


def set_messages(local, sets):
    """Garmin's own sets: an active one, then the rest until the next one."""
    layout = [(254, 4, 0x86), (6, 4, 0x86), (0, 4, 0x86), (3, 2, 0x84), (4, 2, 0x84), (7, 2, 0x84), (8, 2, 0x84), (9, 2, 0x84), (10, 2, 0x84), (5, 1, 0x02)]
    out = bytes([0x40 | local, 0, 0]) + struct.pack('<H', SET) + bytes([len(layout)]) + b''.join(bytes(f) for f in layout)
    index = 0
    for i, (start, end, kg, reps, category, exercise) in enumerate(sets):
        out += bytes([local]) + struct.pack('<IIIHHHHHHB', end, start, (end - start) * 1000, reps, round(kg * 16), category, exercise, 1, index, 1)
        index += 1
        if i + 1 < len(sets):
            following = sets[i + 1][0]
            out += bytes([local]) + struct.pack('<IIIHHHHHHB', following, end, (following - end) * 1000, 0xFFFF, 0xFFFF, 0xFFFF, 0xFFFF, 1, index, 0)
            index += 1
    return out


def recorded_sets(data):
    """Sets written by the app: (start, end, kg, reps, exercise name or code). One-handed sets give two."""
    found = {}  # by start, because the last saved set is repeated every second
    for _, _, number, order, places, custom in records(data):
        def field(f, target=custom):
            at, size = target[f]
            return struct.unpack(order + {2: 'H', 4: 'I'}[size], data[at:at + size])[0]
        if number == LAP and 0 in custom and 1 in custom:  # written by older versions of the app
            text = lambda f: data[custom[f][0]:sum(custom[f])].split(b'\0')[0].decode()
            match = re.fullmatch(r'([\d.]+) kg x (?:(\d+)|R(\d+) L(\d+))', text(1))
            if match:
                work = min(field(5) if 5 in custom else 30, field(7, places) // 1000)
                found[field(2, places)] = max(1, work), float(match[1]), [int(r) for r in match.groups()[1:] if r is not None], text(0)
        first = {RECORD: 10, SESSION: 20}.get(number)
        if first in custom and first + 5 in custom:
            exercise, quarters, right, left, work, start = (field(first + i) for i in range(6))
            if start not in (0, 0xFFFFFFFF):  # no set was saved before this record
                # The start is not among the times moved by convert().
                found[start - FIT_EPOCH - SHIFT] = max(1, work), quarters / 4, [right] if left == 0xFFFF else [right, left], exercise
    for begin, (work, kg, reps, name) in sorted(found.items()):
        for i, r in enumerate(reps):
            if r > 0:
                yield begin + work * i // len(reps), begin + work * (i + 1) // len(reps), kg, r, name


def convert(source, exercises):
    data = bytearray(source)
    for _, _, number, order, places, _ in records(source):
        for field in [253] + TIMES.get(number, []):
            if field in places and places[field][1] == 4:
                at = places[field][0]
                value = struct.unpack(order + 'I', data[at:at + 4])[0]
                if value != 0xFFFFFFFF:
                    data[at:at + 4] = struct.pack(order + 'I', value - SHIFT)
    sets = list(recorded_sets(bytes(data)))
    rows = [(*s[:4], *exercises.get(s[4], (65534, UNKNOWN))) for s in sets]
    data[-2:-2] = set_messages(15, rows)  # at the end, where a message type can be reused safely
    data[4:8] = struct.pack('<I', len(data) - data[0] - 2)
    if data[0] == 14:
        data[12:14] = struct.pack('<H', crc(data[:12]))
    data[-2:] = struct.pack('<H', crc(data[:-2]))
    return bytes(data), sets


def main(arguments):
    if arguments[:1] == ['search'] and len(arguments) > 1:
        for category, (_, names) in garmin_exercises().items():
            for name in [''] + list(names):
                if all(word.lower() in f'{category} {name}' for word in arguments[1:]):
                    print(category + ('/' + name if name else ''))
        return
    if arguments[:1] != ['convert'] or len(arguments) < 3:
        raise SystemExit(__doc__)
    exercises = plan_exercises()
    for path in arguments[1:-1]:
        content, sets = convert(open(path, 'rb').read(), exercises)
        name = os.path.splitext(os.path.basename(path))[0]
        if not sets:
            print(f'{name}: no sets from IronWatch, skipped')
            continue
        open(os.path.join(arguments[-1], name + '-sets.fit'), 'wb').write(content)
        print(f'{name}-sets.fit: {len(sets)} sets')
        for missing in {s[4] for s in sets} - set(exercises):
            first = next(s for s in sets if s[4] == missing)
            print(f'  {missing if isinstance(missing, str) else f"The exercise with {first[2]:g} kg x {first[3]}"} has no "garmin" in plan.json, so Garmin Connect will ask for it')


if __name__ == '__main__':
    main(sys.argv[1:])
