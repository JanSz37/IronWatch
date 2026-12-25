#!/usr/bin/env python3
"""Makes two variants of a recorded activity, to learn what Garmin Connect shows after an import.

  garmin_test_files.py activity.fit out_folder

  native-sets.fit   strength training with Garmin's own set messages added
  cardio-laps.fit   the same laps and fields, but as a cardio activity
Both are moved in time, so that Garmin Connect does not reject them as duplicates.
"""
import os, re, struct, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
LAP, SESSION, SPORT, SET, DEVELOPER_ID = 19, 18, 12, 225, 207
# Fields that hold a time, besides 253 in every message.
TIMES = {0: [4], SESSION: [2], LAP: [2], 34: [5]}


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


def variant(source, shift, sub_sport=None, native=None):
    data = bytearray(source)
    app_id = bytes.fromhex(re.search(r'application id="(\w+)"', open(os.path.join(ROOT, 'manifest.xml')).read())[1])
    sets = []
    for start, local, number, order, places, custom in records(bytes(data)):
        for field in [253] + TIMES.get(number, []):
            if field in places and places[field][1] == 4:
                at = places[field][0]
                value = struct.unpack(order + 'I', data[at:at + 4])[0]
                if value != 0xFFFFFFFF:
                    data[at:at + 4] = struct.pack(order + 'I', value - shift)
        if number == DEVELOPER_ID:
            data[places[1][0]:places[1][0] + 16] = app_id
        if sub_sport is not None:
            field = {SESSION: 6, LAP: 39, SPORT: 1}.get(number)
            if field in places:
                data[places[field][0]] = sub_sport
        if number == LAP and custom:
            read = lambda f: bytes(data[custom[f][0]:sum(custom[f])]).split(b'\0')[0].decode()
            begin = struct.unpack(order + 'I', data[places[2][0]:places[2][0] + 4])[0]
            sets.append((begin, read(0), read(1)))
    if native:
        rows = [(begin, begin + 25, float(result.split(' ')[0]), int(result.split(' ')[-1]), *native[name]) for begin, name, result in sets]
        data[-2:-2] = set_messages(15, rows)  # at the end, where a message type can be reused safely
    size = data[0]
    body = len(data) - size - 2
    data[4:8] = struct.pack('<I', body)
    if size == 14:
        data[12:14] = struct.pack('<H', crc(data[:12]))
    data[-2:] = struct.pack('<H', crc(data[:-2]))
    return bytes(data)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    original = open(sys.argv[1], 'rb').read()
    # Shifts are multiples of 32 s, because short timestamps keep only the last five bits.
    exercises = {'Incline smith': (0, 10)}  # bench press, incline Smith machine bench press
    files = {'native-sets.fit': variant(original, 10816, native=exercises), 'cardio-laps.fit': variant(original, 14400, sub_sport=26)}
    for name, content in files.items():
        open(os.path.join(sys.argv[2], name), 'wb').write(content)
        print(name, len(content), 'bytes')
