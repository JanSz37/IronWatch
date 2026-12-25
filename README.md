# IronWatch

IronWatch is a strength-training app for the Garmin fēnix 7X Pro, written in Monkey C (Connect IQ). You run the whole workout from your wrist and prepare the plan on your computer.

![Sessions, weight, correction, what-next list and summary screens](docs/screens.png)

## Features

- Your plans come from a `plan.json` file. Several plans take turns (for example Upper and Lower).
- Set the weight, press START, lift, press STOP. The watch counts reps from wrist movement. You correct the number before it is saved.
- Weight changes in 1 kg steps, or 0.25 kg steps.
- One-handed sets, with the right and left hand recorded separately.
- Replacement exercises for busy machines.
- Results of your last two sessions appear before each set.
- Rest timer, session summary, editing and deleting.
- Full button control. Touch works too.
- Every saved set is also written to a log file that you can copy to your computer.
- The workout is saved as a strength activity, with heart rate and calories measured by the watch, and syncs to Garmin Connect like any other.
- A script on the computer adds your sets, with weights and reps, to the Garmin Connect activity.
- Exercises can be added on the phone.
- After a workout you can open a report on the phone, with every set next to the last time (new, not yet confirmed on a real phone).
- The app goes online only when you open one of these two pages. Your sets leave the watch only with the report and the Garmin activity.

## Status

- It works on one real fēnix 7X Pro. No other watch has been tried.
- The only supported device profile is `fenix7xpro`.
- The app's interface is in English.
- The rep counter is a starting point, not a referee. Check the number after each set.

## Quick start

You need the Connect IQ SDK, Java and a developer key. The helper script expects WSL with the simulator on Windows. See [building](docs/building.md).

```sh
git clone https://github.com/JanSz37/IronWatch.git
cd IronWatch
cp plan.example.json plan.json        # then edit it, see docs/plans.md
cp history.example.json history.json  # empty; fill it to import past workouts
./run.sh build                        # creates bin/IronWatch.prg
./run.sh install                      # copies it to a watch connected by USB
```

`run.sh` copies the example files for you when `plan.json` or `history.json` is missing. The example history is empty. To load past workouts, see [data](docs/data.md#historyjson-putting-data-in).

## Documentation

- [Building and installing](docs/building.md)
- [User guide](docs/user-guide.md)
- [Plans](docs/plans.md)
- [Your data](docs/data.md)
- [Rep counter](docs/rep-counter.md)

## Project layout

| Path | Contents |
| --- | --- |
| `source/` | The app |
| `tests/` | Unit tests |
| `resources/` | App name, icon, links to the plan and history files |
| `tools/garmin.py` | Adds sets to activities for Garmin Connect |
| `tools/watch.ps1` | USB transfer to and from the watch (Windows) |
| `tools/dev/` | Rep detector tuning and simulator screenshots |
| `docs/` | Documentation |
| `run.sh` | Build, test, run and install |
| `plan.json`, `history.json` | Your personal files, ignored by git |
| `plan.example.json`, `history.example.json` | Tracked examples |

## Rep counter accuracy

Measured on the public MM-Fit smartwatch dataset, on 362 set recordings that were not used for tuning:

| Input | Exact | Within one rep |
| --- | --- | --- |
| The set only | 90% | 98% |
| With 3 s of movement before and 2 s after | 49% | 85% |

The dataset has no barbell work and no sets to failure. A still wrist gives no reading. Details are in [rep counter](docs/rep-counter.md).

## Credits

- Rep detector tuned and checked on [MM-Fit](https://mmfit.github.io) (Strömbäck, Huang, Radu, 2020, DOI [10.1145/3432701](https://doi.org/10.1145/3432701)).
- Built with the Garmin Connect IQ SDK.

## Contributing

- Run `./run.sh test` before you send a change. It takes about a minute.
- Add a test in `tests/` for new logic.
- If you change the constants or steps in `source/RepDetector.mc`, make the same change in `tools/dev/detector.py` and run its `check`.
- Do not commit your `plan.json`, `history.json`, logs, backups or developer key.

## License

[MIT](LICENSE)
