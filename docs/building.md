# Building and installing

## Requirements

- A Garmin fēnix 7X Pro with Connect IQ 5.0 or newer.
- Connect IQ SDK. Version 9.3.1 was used.
- Java 17 for the compiler.
- The `fenix7xpro` device profile. You download it with Garmin's SDK Manager after a free login.
- A developer key (see below).
- For `run.sh`: WSL on Windows. The simulator and the USB transfer run on the Windows side.

## Why WSL plus Windows

On Ubuntu 22.04 the Linux SDK Manager and simulator do not start, because they need glibc 2.38. This project therefore compiles in WSL and runs the simulator on Windows. On another system you can use [plain monkeyc](#without-runsh).

## Setup for WSL

1. In Windows, install the SDK Manager from [Garmin's developer site](https://developer.garmin.com/connect-iq/sdk/). Log in, then download an SDK and the fēnix 7X Pro device.
2. In WSL, install Java 17:
   ```sh
   sudo apt install openjdk-17-jre
   ```
3. Download the Linux version of the SDK and unpack it under `~/.Garmin/ConnectIQ/Sdks/`.
4. Link the device profiles and fonts that Windows downloaded. Replace `<you>` with your Windows user folder. The two link targets must not exist yet.
   ```sh
   mkdir -p ~/.Garmin/ConnectIQ
   WIN=/mnt/c/Users/<you>/AppData/Roaming/Garmin/ConnectIQ
   ln -s "$WIN/Devices" ~/.Garmin/ConnectIQ/Devices
   ln -s "$WIN/Fonts" ~/.Garmin/ConnectIQ/Fonts
   ```
5. Tell `run.sh` where the SDK is. The path must end with a slash.
   ```sh
   echo "$HOME/.Garmin/ConnectIQ/Sdks/<sdk folder>/" > ~/.Garmin/ConnectIQ/current-sdk.cfg
   ```

## Developer key

Every build is signed. `run.sh` expects the key at `~/.Garmin/ConnectIQ/developer_key.der`. It is a 4096-bit RSA key in PKCS8 DER format without a passphrase:

```sh
cd ~/.Garmin/ConnectIQ
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
rm developer_key.pem
```

Do this once. Do not run it over an existing key. Back the file up somewhere safe. Never commit it.

## Your files

| File | Purpose |
| --- | --- |
| `plan.json` | Your plans, see [plans](plans.md) |
| `history.json` | Past sessions to import, see [data](data.md) |
| `local.env` | Optional settings |

All three are ignored by git. When `plan.json` or `history.json` is missing, `run.sh` copies the matching `.example.json` file.

`local.env` can set `WATCH_NAME`, the file name the app gets on the watch. The default is `IronWatch`.

```sh
WATCH_NAME=IronWatch
```

`run.sh` reads this file as a shell script.

**Warning:** workouts on the watch are stored under this file name. If you change it later, the app starts with empty data.

## run.sh commands

| Command | What it does |
| --- | --- |
| `./run.sh` or `./run.sh build` | Compiles `bin/IronWatch.prg` |
| `./run.sh test` | Builds and runs the tests in the Windows simulator |
| `./run.sh app` | Builds and runs the app in the Windows simulator |
| `./run.sh install` | Builds, copies logs and app data from the watch, then copies the app to the watch. Creates the log file if needed. |
| `./run.sh logs` | Builds, then copies logs from the watch to `./logs/<date_time>/` |
| `./run.sh backup` | Builds, then copies the encrypted app data to `./backup/<date_time>/` |
| `./run.sh store` | Makes `bin/IronWatch.iq` for the Connect IQ store, with the example plan |
| `./run.sh motion` | Copies recorded wrist movement and checks the rep counter on it, see [rep counter](rep-counter.md#on-your-own-sets) |

`app` and `test` start the simulator if it is not running.

For `install`, `logs`, `backup` and `motion`, connect the watch by USB and unlock it.

The tests delete app storage, so they are built with their own app id and do not touch your sessions. The suite takes about a minute, because one test fills the simulator storage. It is not stuck. The result is also saved in `bin/test.log`.

## Without run.sh

On other systems, compile with `monkeyc` from the SDK. Create the two JSON files first.

```sh
cp plan.example.json plan.json
cp history.example.json history.json
monkeyc -f monkey.jungle -d fenix7xpro -y path/to/developer_key.der -o bin/IronWatch.prg -w
```

## Manual install

1. Connect the watch by USB.
2. Copy `bin/IronWatch.prg` to `GARMIN/APPS` on the watch. If you set `WATCH_NAME`, rename the copy to `<WATCH_NAME>.prg`.
3. If you want the [log](data.md#the-log), create an empty file `GARMIN/APPS/LOGS/IronWatch.TXT`. Use the same base name as the `.prg`.
4. Disconnect the watch.

Keep the same file name for later updates, or the app starts with empty data.

Back up your logs before you replace the app.

## Garmin Connect fields

Garmin Connect takes the names of the exercise, set and total fields from the Connect IQ store, not from the app on the watch. A private beta is enough:

1. Put your own app id in `manifest.xml`: 32 random hex digits. Do this before the first install, because an app with a new id starts without data.
2. Run `./run.sh store`. It makes `bin/IronWatch.iq` with the example plan, so your own plan is not uploaded.
3. Upload the file in the [Connect IQ store](https://developer.garmin.com/connect-iq/submit-an-app/) with a free developer account and check "Beta App". Only you can see it.

Use the same developer key for every upload.

## Development tools

- `tools/dev/screens.sh out.png "keys" ...` presses keys in the simulator and saves the screens as one picture. It works on a temporary copy of the app. The key letters are listed at the top of the script.
- `tools/dev/detector.py` scores the rep detector, see [rep counter](rep-counter.md).
