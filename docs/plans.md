# Plans

`plan.json` in the project root holds your training plans. It is built into the app, so **every change needs a rebuild and a new install** ([building](building.md)). Your copy is ignored by git. Start from `plan.example.json`.

## Example

```json
{
  "version": 1,
  "watchHand": "left",
  "plans": [
    {
      "name": "Upper",
      "exercises": [
        { "id": "bench-press", "name": "Bench press", "startKg": 40 },
        { "id": "cable-row", "name": "Cable row", "startKg": 35 },
        { "id": "one-arm-pushdown", "name": "One-arm pushdown", "startKg": 10, "oneHanded": true }
      ],
      "extra": [
        { "id": "dumbbell-press", "name": "Dumbbell press", "startKg": 16, "insteadOf": "bench-press" },
        { "id": "face-pull", "name": "Face pull", "startKg": 12.5 }
      ]
    },
    {
      "name": "Lower",
      "exercises": [
        { "id": "squat", "name": "Squat", "startKg": 50 },
        { "id": "leg-curl", "name": "Leg curl", "startKg": 21.25 },
        { "id": "plank", "name": "Plank" }
      ]
    }
  ]
}
```

A file with a single plan can skip `plans` and put `name`, `exercises` and `extra` next to `version`.

## Fields

### Top level

| Field | Required | Meaning |
| --- | --- | --- |
| `version` | yes | Must be `1` |
| `plans` | no | List of plans. Their order is the order they take turns. |
| `watchHand` | no | `"left"` (default) or `"right"`: the wrist that wears the watch |

### Plan

| Field | Required | Meaning |
| --- | --- | --- |
| `name` | yes | Shown on the watch |
| `exercises` | yes | Your usual exercises, in order |
| `extra` | no | Exercises you do only now and then |

### Exercise

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Permanent key for history |
| `name` | yes | Shown on the watch. Long names are shortened on screen. |
| `startKg` | no | Weight used when there is no history. Default 0. |
| `oneHanded` | no | `true` starts the exercise in one-handed mode |
| `insteadOf` | no | `id` of the usual exercise this one replaces |
| `garmin` | no | Garmin's name for the exercise, used only by `./run.sh garmin` |

Avoid `;` in names and ids, because the [log](data.md#the-log) uses it as a separator.

## Validation rules

- The file is a JSON object and `version` is the number `1`.
- `plans`, if present, is a non-empty list.
- `watchHand`, if present, is `"left"` or `"right"`.
- Each plan is an object with a non-blank `name` and a non-empty `exercises` list.
- `extra`, if present, is a list.
- Plan names are unique.
- Each exercise is an object with a non-blank `id` and `name`.
- An `id` appears once per plan, counting `extra`.
- The same `id` in different plans must have the same `name`.
- `oneHanded`, if present, is `true` or `false`, without quotes.
- `insteadOf` is allowed only in `extra`. It is the `id` of an exercise in `exercises` of the same plan.
- `startKg`, if present, is a number from 0 to 998.75 in steps of 0.25.

## extra and insteadOf

Extra exercises appear after the usual ones, marked `+` on the what-next list.

`insteadOf` links a replacement to a usual exercise. When you save a set of any exercise in that group, the whole group leaves the what-next list. Several exercises can replace the same one. An extra cannot replace another extra.

## oneHanded and watchHand

`oneHanded` sets the default. You can switch it on the watch for the current session. History is kept separately for normal and one-handed sets.

The rep counter works only for the hand named by `watchHand`.

## Garmin exercise names

`garmin` is a category from Garmin's list, or a category and an exercise: `"row"` or `"row/seated_cable_row"`. Search the list with:

```sh
tools/garmin.py search seated row
```

Garmin has no entry for many machines. Then use the closest exercise, or only the category. The watch ignores this field, so a change needs no new install.

## Keep ids stable

History is matched by `id`, also across plans. Earlier results and suggested weights depend on it.

- You can change a `name` and keep the history. Old sessions still show the old name.
- If you change an `id`, the app treats it as a new exercise.
- Do not reuse an old `id` for a different exercise.

Plan names matter too. "Change since last time" and plan alternation find sessions by plan name. `history.json` also refers to plans by name.

## When a change takes effect

- **The open session** keeps its own copy of the old plan.
- **The next session** you start with `+ New session` uses the new plan.
- `watchHand` applies from the next app start.
- `startKg` is used only for exercises without history.

## Error messages

If the plan is invalid, the app shows `plan.json` and one of these messages:

- `Not a JSON object.` (the file or one of the plans)
- `version must be 1.`
- `plans must be a non-empty list.`
- `watchHand: left or right.`
- `A plan needs name and exercises.`
- `extra must be a list.`
- `Duplicate plan: X`
- `X, exercise 3: no id or name.` (`X` is the plan)
- `Duplicate id: x` (within one plan)
- `Id x has two names.`
- `N: oneHanded must be true or false.` (`N` is the exercise)
- `N: insteadOf has a wrong id.`
- `N: weight 0-998.75 in 0.25 kg steps.` (`startKg` of exercise `N`)
