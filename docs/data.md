# Your data

Everything stays on the watch. The app has no network access. Data moves only when you copy it over USB.

In this page, `<name>` is the app's file name on the watch: `IronWatch`, or your `WATCH_NAME` from [`local.env`](building.md#your-files).

## The log

The log is the readable copy of your training. The app prints a line for every saved set and change to `GARMIN/APPS/LOGS/<name>.TXT`.

**The watch writes it only if the file already exists.** `./run.sh install` creates it. After a manual install, create it yourself. Sets done without the file are not logged later.

Copy it to your computer:

```sh
./run.sh logs      # saves into ./logs/<date_time>/
```

Or copy the file over USB by hand. The maximum log size on the watch is unknown, so copy it regularly.

### Line types

Fields are separated by `;`. Times are Unix time in seconds. A session id is a number that is usually its creation time.

| Line | When |
| --- | --- |
| `OPEN;session;sets;sessions` | The app starts |
| `NEW;session;plan;sessions` | A session is created |
| `SET;session;order;exercise;kg;detected;reps;start;end` | A set is saved |
| `EDIT;session;order;kg;reps` | A saved set is edited |
| `DELETE;session` | A session is deleted |
| `IMPORT;session;plan;sets` | A session is imported from `history.json` |

| Field | Meaning |
| --- | --- |
| `session` | Session id. In `OPEN`, the current one. |
| `sets` | Number of sets in that session |
| `sessions` | Number of sessions stored, including the current one |
| `plan` | Plan name |
| `order` | Position of the set in the whole session, from 1 |
| `exercise` | Exercise `id` from the plan |
| `kg` | Weight, two decimals |
| `detected` | Reps the watch counted, or `null` if it had no reading |
| `reps` | Reps after your correction |
| `start`, `end` | When the set started and ended |

A `NEW` line also appears when you finish a workout: the app prepares the next session. It stays empty until you choose to train, and an empty session is replaced or dropped.

### One-handed sets

`detected` and `reps` are written as `right/left`:

```
SET;1800000000;3;one-arm-pushdown;10.00;null/9;8/10;1800000600;1800000680
```

Here the right hand had no reading and you entered 8. The watch counted 9 for the left hand and you corrected it to 10. A skipped left hand gives a left value of 0 reps.

The times cover the whole set, both hands.

### Movement data

With `Zapis ruchu` on ([diagnostics](user-guide.md#diagnostics)), each `SET` line gets one more field:

```
...;start;end;12:180,31:210,49:195
```

Each `a:b` pair is one counted half swing: `a` is its starting sample (25 samples per second from the start of the recording), `b` its peak strength in mG. A rep is about two pairs. For a one-handed set, it describes only the hand with the watch.

Use the last `EDIT` line for a set to get its final values. Remove sessions that have a `DELETE` line.

## App data files

The app keeps its sessions in files under `GARMIN/APPS/DATA`. They are encrypted, so you cannot read them.

```sh
./run.sh backup    # saves into ./backup/<date_time>/
```

`./run.sh install` takes a log copy and a backup before it replaces the app. **Restoring these files has not been tested.** Treat the log as your real record.

## history.json: putting data in

Use `history.json` to load past workouts onto the watch, or to remove sessions. It is built into the app, so rebuild and install after a change. Your copy is ignored by git.

```json
{
  "remove": [1700000000],
  "sessions": [
    {
      "startedAt": 1800000000,
      "date": "2027-01-15",
      "note": "typed from a notebook",
      "plan": "Upper",
      "exercises": [
        { "id": "bench-press", "sets": [[40, 8], [37.5, 9]] },
        { "id": "one-arm-pushdown", "sets": [[10, 9, 8]] }
      ]
    }
  ]
}
```

| Field | Meaning |
| --- | --- |
| `startedAt` | Unix time in seconds. Also the session id, so it must be unique. |
| `plan` | A plan name from `plan.json` |
| `exercises[].id` | An exercise id from that plan |
| `sets` | `[kg, reps]`, or `[kg, right, left]` for a one-handed set |
| `date`, `note` | For you only. The app ignores them. |
| `remove` | Optional list of session ids to delete |

Get the Unix time of a date with `date -d "2027-01-15 18:00" +%s`.

Rules:

- The import runs after the app starts, one session per second. Wait on the sessions list until all of them appear.
- **Each item is imported once.** Editing an imported session in the file does nothing. A session you delete on the watch does not come back.
- A session is skipped, without a message, if its plan or an exercise is unknown, a weight is invalid, or it has no sets. It is tried again at the next start.
- Weights follow the same rule as `startKg`: 0 to 998.75 in steps of 0.25.
- Set times are unknown, so the summary shows `Czas nieznany`.
- `remove` works for recorded and imported sessions. It cannot remove the open session.
