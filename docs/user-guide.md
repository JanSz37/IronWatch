# User guide

This guide quotes labels as they appear on screen. See also [short labels](#short-labels). Weights use a decimal point: `81.25`.

## Buttons

| Button | Training screen | Lists | Editing a set |
| --- | --- | --- | --- |
| START/STOP | Start, stop, save | Select | Next step, then save |
| BACK | Exercise list. After a set: save and go on | Go up one level | Previous step, or cancel |
| UP | Increase weight or reps | Move up | Increase |
| DOWN | Decrease weight or reps | Move down | Decrease |
| Hold UP | Open the exercise list | Close the lists | Cancel |
| Hold DOWN | Switch 1 kg / 0.25 kg (before a set) | - | Switch 1 kg / 0.25 kg (weight step) |

A hold is about 0.6 s. START and BACK are ignored for a short moment (0.4 s) after a set starts, ends or is saved, so a double press does no harm.

## Touch

- **Ring:** drag around the edge of the screen to change a value or move in a list.
- **Lists:** drag up or down to scroll. Tap a row to select it.
- **Pills and buttons:** tap them like the button they name.
- **Weight:** tap the number to switch between 1 kg and 0.25 kg steps.
- **Swipe right:** goes back in lists and editing. It does nothing on the training screen.
- **A swipe never saves a set.** A *tap* on a `START:` or `BACK:` pill after a set does save it.
- **During a set, taps are ignored.** You can stop only with the physical START/STOP button, so a sleeve or a bar cannot end your set.

The watch vibrates briefly when a value or selection changes, and more strongly when a set starts, ends or is saved.

## Start screen and sessions

The app opens on `SESSIONS`. It never starts a workout by itself.

| Row | Meaning |
| --- | --- |
| Plan name with `Now` | The open session. Select it to continue. Shown only if one is open. |
| `Finish workout` | Summary of the open session. Shown only if one is open. |
| `+ New session` | Start a session |
| `My exercises` | [Add your own exercises](#your-own-exercises) on the phone |
| `Diagnostics` | See [Diagnostics](#diagnostics) |
| `Exit` | Close the app. The open session stays open. |
| Plan name with `12 Mar · 14` | An older session: date and number of sets |

In every list, rows that do something are at the top, above a thin line. Sessions, exercises, sets and plans are below it.

BACK on this list returns to the open session. With no open session, BACK closes the app.

**New session.** Select `+ New session`. On `NEW SESSION` pick a plan, or `Back`. The app preselects the plan after your last one, so plans take turns. If another session is open, it is moved to history first.

**A session stays open until you finish it** or start a new one. Closing the app does not end it, not even overnight. The [Garmin activity](data.md#garmin-activity) is saved when you close the app.

**A session without sets is not kept.**

## A set, from start to correction

1. **Before the set.** You see `SET 1`, the exercise, the weight and `START`. Change the weight with UP/DOWN.
2. Press START.
3. **During the set.** You see the rep counter, the weight, the set clock and `STOP`. You cannot change anything.
4. Press the physical START/STOP button.
5. **Correction.** You see `REVIEW` and `reps`. Fix the number with UP/DOWN.
6. Then:
   - `START: next set`: saves and prepares another set of the same exercise.
   - `BACK: next exercise`: saves and opens the [what-next list](#what-next).

### `--` and `0` on the counter

- `--` during a set: the watch is **not counting**. This happens when the hand without the watch is working, or when the sensor could not start.
- `0`: the watch is listening but has found no repeated movement. A still wrist gives no reading.

After the set, both cases show `0`. Enter the number yourself.

### Interrupted sets

If the app closes during a set, the set is not lost. Open the app and select the `Now` row. The set waits in `REVIEW`. The watch did not see the movement while the app was closed, so check the number.

## Weight steps

UP/DOWN change the weight by **1 kg**. For **0.25 kg**, hold DOWN or tap the number. The screen shows `kg · step 0.25`. Repeat to go back. The step returns to 1 kg when you leave the weight screen, for example when you start a set.

A new session suggests the weight of the first set you did last time for each exercise. Without history it uses `startKg` from the plan.

## Earlier results

Before a set, up to two lines show the set with the same number from your last two sessions with that exercise: `5 Mar  60 × 8`. A `-` means you did fewer sets that day. During a set, the newest of these lines stays at the bottom.

One-handed and normal sets are kept apart. Only the last 30 sessions are searched.

## Rest timer

`Rest 01:30` counts from the end of your last set. It runs during correction too, and is hidden during a set.

## What next

`WHAT NEXT?` opens after `BACK: next exercise`.

- `+ Add on phone`: [your own exercises](#your-own-exercises).
- `Done`: the exercises you did, with set counts. Pick one to do more sets.
- `Finish workout`.
- Below the line, exercises you have not done. The next one in the plan is preselected, so START goes straight to it.
- Rows marked `+` are **extra** exercises, including replacements.

BACK returns to the current exercise.

**Replacements.** When a machine is busy, pick its replacement. After you save a set of it, the original and its other replacements leave the `WHAT NEXT?` list. They remain in the exercise list.

## Your own exercises

You can add exercises on your phone, without a computer. The phone must be connected to the watch and online.

1. Select `My exercises` on `SESSIONS`, or `+ Add on phone` on `WHAT NEXT?`. Open the Garmin Connect app on the phone.
2. Tap the notification on the phone. A page with your exercises opens.
3. Add, edit or delete exercises. Each one belongs to a plan. It can replace one of the usual exercises, like `insteadOf` in a [plan](plans.md#extra-and-insteadof). To delete one, tap **Delete** twice.
4. Tap **Send to watch**. The watch shows the number of your exercises.

If no notification comes, select the row again. If that does not help, restart the phone and the watch.

- New exercises join the open session at once. Edits and deletions apply from the next session.
- Saved sets stay when you delete an exercise.
- The limit is 40 exercises, with names up to 40 letters and no emoji.
- `Bad list` means the answer was damaged. Nothing was changed.
- Your plan and exercise names are part of the page address, so the server of the page, GitHub, can see them. Your sets are sent only when you open the [report](#report-on-the-phone).

## Exercise list

BACK on the training screen, or hold UP, opens `EXERCISES`: all exercises of the session, with set counts and a dot on the current one.

- Selecting another exercise with no sets takes you straight to it.
- Otherwise you see its sets, plus:
  - `Go here`, `Continue` or `Back to set`
  - `One-handed`: `YES` or `NO`

During a set you can browse, but you cannot switch exercise. The app says `Finish the set`. Switching exercise during correction saves the set first.

## One-handed sets

Turn `One-handed` on in the exercise's set list, between sets. A [plan](plans.md) can turn it on by default. The header shows `1 HAND`.

1. START the set. Work your **right** hand (`RIGHT`).
2. Stop, correct the reps, press `START: left hand`. The left set starts.
3. Work your left hand (`LEFT`), stop, correct.
4. Save with START or BACK as usual.

To skip the left hand, press `BACK: skip left` in the right-hand correction. The left side is saved as 0.

The counter sees only the hand with the watch. That is the left hand unless the plan says `"watchHand": "right"`. For the other hand you see `--`.

Results read `R8 L7`: R is right, L is left.

## Editing a set

1. Open the session, then the exercise, then the set.
2. `EDIT · S1`: set the reps. Press `START: next`. A one-handed set asks for the right hand, then the left.
3. Set the weight. Press `START: save`.

`BACK: go back` goes a step back. `BACK: cancel` cancels. The set keeps its place and times.

## Finishing and the summary

Select `Finish workout`. A set under correction is saved first. With no sets, you see `No sets`.

Page 1 shows:

- plan and date
- total volume in kg (weight × reps, both hands)
- `Sets 12 · Reps 96`
- `Time 55 min` (from first start to last stop), or `Time unknown`
- the change in volume since your last session with this plan, such as `+120 kg since 5 Mar`

The next pages show each exercise: up to the last ten sets, and `Last time` with your best set from then. Best means more weight, then more reps. A green triangle means you beat it today.

Press **`START: finish`** on page 1 to close the session. `Workout saved` appears. If the workout took under 2 minutes, the app first asks if you want the [Garmin activity](data.md#garmin-activity). START on another page only returns to page 1. BACK before that leaves the session open.

### Report on the phone

After `Workout saved`, or on the `Summary` of an older session, press **`START: phone report`** on page 1. Tap the notification from Garmin Connect on the phone. The report opens in your browser and shows every set next to the last time you did the exercise, and the change of the best set.

To keep it:

- **Save image** makes one picture of the whole workout. In the menu of the phone choose to save the image, and it goes to your photos.
- **Save PDF** opens the print window. The document is black on white and can have several pages.

The report is not part of Garmin Connect and the page does not store it: open it from the watch whenever you need it. The address, with the workout in it, stays in your browser history. Plan and exercise names, sets, and times are part of the page address, so the server of the page, GitHub, can see them. Heart rate and calories are not sent.

## Leaving a session out of comparisons

Did you train on other machines, so the weights do not compare? Select the session on `SESSIONS`, then `Compare`, so that it shows `NO`. The app then ignores it:

- when it suggests weights, also for exercises you have not started in the open session
- in the earlier results on the training screen
- in `Last time`, in the change in volume, and in the [report](#report-on-the-phone)

The session keeps its sets and stays on the list, with its date in brackets: `(26 Dec · 18)`. Its own summary says `Not compared`. Select `Compare` again to take it back. You can do this only after you finish the workout.

## Deleting a session

1. On `SESSIONS`, select an older session.
2. In the exercise list, select `Delete session`.
3. The app asks, for example, `DELETE 5 MAR?`. Select `Delete`. `Back` is preselected.

You cannot delete the open session. Finish it first. Deleting is permanent. Single sets cannot be deleted.

An older session opens with `Summary` selected.

## Diagnostics

`SESSIONS` → `Diagnostics` opens `READING / RESULT`.

- `Motion log`: `ON` or `OFF`. When on, the next activity also stores [raw wrist movement](data.md#movement-data), and the bottom of the screen can show movement strength in mG during a set.
- `Exact`: `8 of 10` means the counter matched your result in 8 of 10 sets.
- One row per set of the open session, newest first: the watch's reading and your result. `--` means no reading.

## Short labels

| Label | Meaning |
| --- | --- |
| `--` | No reading, or the watch is not counting. See [`--` and `0`](#---and-0-on-the-counter). |
| `R5 L6` | Reps with the right and left hand |
| `S1` | Set 1 |
| `No space` | Storage is full. The last change may exist only in memory. |
| `Read error` | A stored session could not be read |

If the app shows `plan.json` and a message instead of the sessions list, the plan is invalid. See [plan errors](plans.md#error-messages).
