# Your data

Your sets stay on the watch and move only when you copy them over USB. The app goes online only when you [add exercises on the phone](user-guide.md#your-own-exercises). The [strength activity](#garmin-activity) is different: the watch syncs it to Garmin Connect like any other activity.

In this page, `<name>` is the app's file name on the watch: `IronWatch`, or your `WATCH_NAME` from [`local.env`](building.md#your-files).

## The log

The log is the readable copy of your training. The app prints a line for every saved set and change to `GARMIN/APPS/LOGS/<name>.TXT`.

**The watch writes it only if the file already exists.** `./run.sh install` creates it. After a manual install, create it yourself. Sets done without the file are not logged later.

Copy it to your computer:

```sh
./run.sh logs      # saves into ./logs/<date_time>/
```

Or copy the file over USB by hand. The log is small: 5 KB on watches below API level 6.0, 64 KB on newer ones, according to the SDK release notes. That is about two workouts. Copy it after every workout.

### Line types

Fields are separated by `;`. Times are Unix time in seconds. A session id is a number that is usually its creation time.

| Line | When |
| --- | --- |
| `OPEN;session;sets;sessions` | The app starts |
| `NEW;session;plan;sessions` | A session is created |
| `SET;session;order;exercise;kg;detected;reps;start;end` | A set is saved |
| `EDIT;session;order;kg;reps` | A saved set is edited |
| `DELETE;session` | A session is deleted |
| `SKIP;session;value` | `Compare` changed for a session: `1` is `NO`, `0` is `YES` |
| `ACTIVITY;session;start;seconds;kcal;result` | A Garmin activity ends. `result` is `saved`, `discarded` or `error`. |
| `PHONE;page;result` | The phone was asked to open `exercises.html` or `report.html`. `result` is `sent` or `no phone`. |
| `PHONE;code;result` | An answer from a phone page. `code` is a Garmin or HTTP code, `result` is `list` or `nothing`. The report gives no answer. |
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

With `Motion log` on ([diagnostics](user-guide.md#diagnostics)), the app adds raw wrist movement to the activity file, 25 samples per second. The setting applies to the next activity that starts. The file gets larger, and it syncs to Garmin Connect like the rest of the activity.

```sh
./run.sh motion    # copies the activity files into ./motion/<date_time>/ and checks the rep counter
```

Only activities listed in the log are copied. See [rep counter](rep-counter.md#on-your-own-sets).

### Reading the log

Use the last `EDIT` line for a set to get its final values. Remove sessions that have a `DELETE` line.

## Garmin activity

The app records the workout as a strength training activity named after the plan.

- It starts with your first set and ends when you finish the workout. Rest and browsing are included.
- The watch measures heart rate and calories itself, from your user profile. The app does not calculate them.
- Garmin Connect shows time, heart rate and calories, but not your sets. An app cannot write Garmin's own sets. It hides them as numbers in the activity file. See below for a way around it.
- There are no laps, because the phone would read each one aloud.
- A set corrected after you leave its `REVIEW` screen keeps the old values in the activity file.
- After a recording under 2 minutes the app asks `SHORT ACTIVITY`: `Save to Garmin` or `Do not save`. Your sets stay in IronWatch either way. If the app is closed in another way than `Exit`, the recording is saved.
- If you leave the app during a workout, the activity so far is saved. When you come back and start another set, a second activity begins. Your IronWatch session stays in one piece.
- Do not run Garmin's own strength activity for the same workout, or you will have it twice.

### Sets in Garmin Connect

This makes a copy of the activity with real sets, so that Garmin Connect lists exercises, weights and reps:

1. After the workout, connect the watch and run `./run.sh garmin`. The files go to `Downloads\IronWatch-garmin` in Windows, each activity once.
2. Import them on [connect.garmin.com](https://connect.garmin.com).
3. Check the copy, then delete the original activity there. Otherwise the workout counts twice. The copy starts 32 seconds earlier, so that it is not refused as a duplicate.

One-handed sets become two sets, right and left. Sets with 0 reps are left out. Exercise names come from `garmin` in your [plan](plans.md#garmin-exercise-names).

## App data files

The app keeps its sessions in files under `GARMIN/APPS/DATA`. They are encrypted, so you cannot read them.

```sh
./run.sh backup    # saves into ./backup/<date_time>/
```

`./run.sh install` takes a log copy and a backup before it replaces the app. **Restoring these files has not been tested.** Copy the log after every workout if you want a readable record.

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
- Set times are unknown, so the summary shows `Time unknown`.
- `remove` works for recorded and imported sessions. It cannot remove the open session.
