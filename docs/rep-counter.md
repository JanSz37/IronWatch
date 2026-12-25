# Rep counter

## How it works

1. The watch reads wrist acceleration 25 times per second while a set runs.
2. It smooths the signal to remove shaking, and removes gravity and slow turns of the wrist.
3. A rep swings the signal to one side and back. The watch collects these half swings in nine directions.
4. It uses the direction with the most movement.
5. It cleans up: weak movement at the start and end (getting into position) is cut, very short swings are dropped, and a short pause inside a rep is joined.
6. Two half swings make one rep.

It never adds a rep because time passed. The code is in `source/RepDetector.mc`.

## Limits

- It sees only the wrist with the watch. In one-handed sets, the other hand is not counted.
- **A still wrist gives no reading.** This applies when your hands hold still while the rest of you moves.
- Very short sets may give no reading: it needs a repeating movement.
- Movement before or after the set can be counted as reps. Press START when you are ready, and STOP as soon as you finish.
- Always check the number on the `REVIEW` screen.

## Accuracy

Measured on the public [MM-Fit](https://mmfit.github.io) smartwatch dataset (Strömbäck, Huang, Radu, 2020, DOI [10.1145/3432701](https://doi.org/10.1145/3432701)). The settings were tuned on one half of the workouts. These figures come from the other half: 362 set recordings.

| Input | Exact | Within one rep |
| --- | --- | --- |
| The set only | 90% | 98% |
| With 3 s of movement before and 2 s after | 49% | 85% |

The second row is closer to what happens if you press the button early or late.

Read the figures with care:

- The dataset has **no barbell work and no sets to failure**. Expect worse results there until measured.
- Only upper-body exercises are scored: push-ups, dumbbell shoulder press, dumbbell rows, triceps extensions, biceps curls and lateral raises. Sets under 4 reps or 3 seconds are left out.
- Curls were done with alternating arms, so half of the labelled count is expected, and a half-rep difference counts as exact.
- The figures are from recordings, not from this watch in a gym.

## tools/dev/detector.py

A Python copy of the detector that scores it on MM-Fit. It needs Python 3 and no extra packages.

```sh
tools/dev/detector.py fetch    # downloads watch data and labels, 184 MB
tools/dev/detector.py check    # prints scores for the current settings
```

`fetch` caches data in your `~/.cache` folder. `check` prints two groups: `tuning` and `held out`. Tune only on `tuning`, and report `held out`.

The settings at the top of the script must match `source/RepDetector.mc`. Change both together.

## On your own sets

1. Turn on `Motion log` before the workout.
2. After every set, correct the reps to the real number.
3. Connect the watch and run `./run.sh motion`.

It prints the real reps, the watch's count and the count with the settings in `detector.py` for every set, then a summary. One-handed sets are listed but not scored. To check files you already copied, run `tools/dev/motion.py motion/<date_time>`.
