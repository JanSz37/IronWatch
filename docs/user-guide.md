# User guide

The app's interface is in Polish. This guide quotes each label as it appears on screen and gives its meaning. See also the [label glossary](#label-glossary). Weights use a decimal comma: `81,25`.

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

The app opens on `SESJE` (sessions). It never starts a workout by itself.

| Row | Meaning |
| --- | --- |
| Plan name with `Teraz` (now) | The open session. Select it to continue. Shown only if one is open. |
| `Zakończ trening` (finish workout) | Summary of the open session. Shown only if one is open. |
| `+ Nowa sesja` (new session) | Start a session |
| Plan name with `12.03 · 14` | An older session: day.month and number of sets |
| `Diagnostyka` (diagnostics) | See [Diagnostics](#diagnostics) |
| `Wyjdź` (exit) | Close the app. The open session stays open. |

BACK on this list returns to the open session. With no open session, BACK closes the app.

**New session.** Select `+ Nowa sesja`. On `NOWA SESJA` pick a plan, or `Wróć` (back). The app preselects the plan after your last one, so plans take turns. If another session is open, it is moved to history first.

**A session stays open until you finish it** or start a new one. Closing the app does not end it, not even overnight.

**A session without sets is not kept.**

## A set, from start to correction

1. **Before the set.** You see `SERIA 1` (set 1), the exercise, the weight and `START`. Change the weight with UP/DOWN.
2. Press START.
3. **During the set.** You see the rep counter, the weight, the set clock and `STOP`. You cannot change anything.
4. Press the physical START/STOP button.
5. **Correction.** You see `KOREKTA` (correction) and `powtórzeń` (reps). Fix the number with UP/DOWN.
6. Then:
   - `START: kolejna seria` (next set): saves and prepares another set of the same exercise.
   - `BACK: następne ćw.` (next exercise): saves and opens the [what-next list](#what-next).

### `--` and `0` on the counter

- `--` during a set: the watch is **not counting**. This happens when the hand without the watch is working, or when the sensor could not start.
- `0`: the watch is listening but has found no repeated movement. A still wrist gives no reading.

After the set, both cases show `0`. Enter the number yourself.

### Interrupted sets

If the app closes during a set, the set is not lost. Open the app and select the `Teraz` row. The set waits in `KOREKTA`. The watch did not see the movement while the app was closed, so check the number.

## Weight steps

UP/DOWN change the weight by **1 kg**. For **0.25 kg**, hold DOWN or tap the number. The screen shows `kg · krok 0,25` (step 0.25). Repeat to go back. The step returns to 1 kg when you leave the weight screen, for example when you start a set.

A new session suggests the weight of the first set you did last time for each exercise. Without history it uses `startKg` from the plan.

## Earlier results

Before a set, up to two lines show the set with the same number from your last two sessions with that exercise: `05.03  60 × 8`. A `-` means you did fewer sets that day. During a set, the newest of these lines stays at the bottom.

One-handed and normal sets are kept apart. Only the last 30 sessions are searched.

## Rest timer

`Przerwa 01:30` (rest) counts from the end of your last set. It runs during correction too, and is hidden during a set.

## What next

`CO DALEJ?` (what next?) opens after `BACK: następne ćw.`.

- Exercises you have not done. The next one in the plan is preselected.
- Rows marked `+` are **extra** exercises, including replacements.
- `Zrobione` (done): the exercises you did, with set counts. Pick one to do more sets.
- `Zakończ trening` (finish workout).

BACK returns to the current exercise.

**Replacements.** When a machine is busy, pick its replacement. After you save a set of it, the original and its other replacements leave the `CO DALEJ?` list. They remain in the exercise list.

## Exercise list

BACK on the training screen, or hold UP, opens `ĆWICZENIA` (exercises): all exercises of the session, with set counts and a dot on the current one.

- Selecting another exercise with no sets takes you straight to it.
- Otherwise you see its sets, plus:
  - `Przejdź tutaj` (go here), `Kontynuuj` (continue) or `Wróć do serii` (back to the set)
  - `Jednorącz` (one-handed): `TAK` (yes) or `NIE` (no)

During a set you can browse, but you cannot switch exercise. The app says `Zakończ serię` (finish the set). Switching exercise during correction saves the set first.

## One-handed sets

Turn `Jednorącz` on in the exercise's set list, between sets. A [plan](plans.md) can turn it on by default. The header shows `1 RĘKA` (one hand).

1. START the set. Work your **right** hand (`PRAWA`).
2. Stop, correct the reps, press `START: lewa ręka` (left hand). The left set starts.
3. Work your left hand (`LEWA`), stop, correct.
4. Save with START or BACK as usual.

To skip the left hand, press `BACK: pomiń lewą` in the right-hand correction. The left side is saved as 0.

The counter sees only the hand with the watch. That is the left hand unless the plan says `"watchHand": "right"`. For the other hand you see `--`.

Results read `P8 L7`: P is right, L is left.

## Editing a set

1. Open the session, then the exercise, then the set.
2. `EDYCJA` (edit): set the reps. Press `START: dalej` (next). A one-handed set asks for the right hand, then the left.
3. Set the weight. Press `START: zapisz` (save).

`BACK: wróć` goes a step back. `BACK: anuluj` cancels. The set keeps its place and times.

## Finishing and the summary

Select `Zakończ trening`. A set under correction is saved first. With no sets, you see `Brak serii` (no sets).

Page 1 shows:

- plan and date
- total volume in kg (weight × reps, both hands)
- `Serie 12 · Powt. 96` (sets, reps)
- `Czas 55 min` (time, from first start to last stop), or `Czas nieznany` (unknown)
- the change in volume since your last session with this plan, such as `+120 kg od 05.03`

The next pages show each exercise: up to the last ten sets, and `Ostatnio` (last time) with your best set from then. Best means more weight, then more reps. A green triangle means you beat it today.

Press **`START: zakończ`** (finish) on page 1 to close the session. `Zapisano` (saved) appears. START on another page only returns to page 1. BACK before that leaves the session open.

## Deleting a session

1. On `SESJE`, select an older session.
2. In the exercise list, select `Usuń sesję` (delete session).
3. Select `Usuń` (delete). `Wróć` (back) is preselected.

You cannot delete the open session. Finish it first. Deleting is permanent. Single sets cannot be deleted.

For older sessions you also find `Podsumowanie` (summary) in the exercise list.

## Diagnostics

`SESJE` → `Diagnostyka` opens `ODCZYT / WYNIK` (reading / result).

- `Zapis ruchu` (movement recording): `WŁ.` on, `WYŁ.` off. When on, [log](data.md#movement-data) lines get movement data, and the bottom of the screen can show movement strength in mG during a set.
- `Trafione` (hits): `8 z 10` means the counter matched your result in 8 of 10 sets.
- One row per set of the open session, newest first: the watch's reading and your result. `--` means no reading.

## Label glossary

| Label | Meaning |
| --- | --- |
| `SESJE` | Sessions |
| `Teraz` | Now (the open session) |
| `+ Nowa sesja`, `NOWA SESJA` | New session |
| `Zakończ trening` | Finish workout |
| `Diagnostyka` | Diagnostics |
| `Wyjdź` | Exit |
| `ĆWICZENIA` | Exercises |
| `Przejdź tutaj` | Go here |
| `Kontynuuj` | Continue |
| `Wróć do serii` | Back to the set |
| `Jednorącz`, `1 RĘKA` | One-handed |
| `TAK` / `NIE` | Yes / No |
| `SERIA` | Set |
| `PRAWA` / `LEWA`, `P` / `L` | Right / Left |
| `START` / `STOP` | Start / Stop |
| `KOREKTA` | Correction |
| `powtórzeń` | Reps |
| `START: lewa ręka` | START: left hand |
| `START: kolejna seria` | START: next set |
| `BACK: pomiń lewą` | BACK: skip the left |
| `BACK: następne ćw.` | BACK: next exercise |
| `Przerwa` | Rest |
| `kg · krok 0,25` | kg, step 0.25 |
| `CO DALEJ?` | What next? |
| `ZROBIONE`, `Zrobione` | Done |
| `EDYCJA` | Edit |
| `powt. prawą ręką` / `powt. lewą ręką` | Reps with the right / left hand |
| `START: dalej` | START: next |
| `START: zapisz` | START: save |
| `BACK: wróć` / `BACK: anuluj` | BACK: go back / cancel |
| `Serie`, `Powt.` | Sets, reps |
| `Czas`, `Czas nieznany` | Time, time unknown |
| `od` | Since |
| `Ostatnio` | Last time |
| `START: zakończ` | START: finish |
| `Zapisano` | Saved |
| `Podsumowanie` | Summary |
| `Usuń sesję` | Delete session |
| `USUNĄĆ 05.03?` | Delete the session of 05.03? |
| `Usuń` / `Wróć` | Delete / Back |
| `ODCZYT / WYNIK` | Reading / result |
| `Zapis ruchu`, `WŁ.` / `WYŁ.` | Movement recording, on / off |
| `Trafione 8 z 10` | Hits: 8 of 10 |
| `Zakończ serię` | Finish the set first |
| `Brak serii` | No sets |
| `Brak miejsca` | No storage space: the last change may exist only in memory |
| `Błąd odczytu` | A stored session could not be read |

If the app shows `plan.json` and a message instead of the sessions list, the plan is invalid. See [plan errors](plans.md#error-messages).
