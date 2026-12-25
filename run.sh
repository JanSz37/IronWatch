#!/bin/bash
# Usage: ./run.sh build | test | app | install | logs | backup | motion | garmin | store
#   app      run in the Windows simulator
#   install  save logs and app data, then copy the app to the watch connected by USB
#   logs     copy IronWatch logs from the watch to ./logs
#   backup   copy encrypted app data from the watch to ./backup
#   motion   copy recorded wrist movement to ./motion and check the rep counter on it
#   garmin   make activity files with real sets, for import on connect.garmin.com
#   store    make bin/IronWatch.iq for the Connect IQ store, with the example plan instead of yours
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
# The owner's files are not in git, so a fresh clone builds with the examples.
for f in plan history; do [ -f $f.json ] || cp $f.example.json $f.json; done
# The file name on the watch. The watch stores app data under it, so changing it loses that data.
WATCH_NAME=IronWatch
[ ! -f local.env ] || . ./local.env
DEVICE=fenix7xpro
CIQ=~/.Garmin/ConnectIQ
SDK="$(cat "$CIQ/current-sdk.cfg")bin"
MODE=${1:-build}
OUT=bin/IronWatch.prg; JUNGLE=monkey.jungle; FLAGS=()
mkdir -p bin
if [ "$MODE" = test ]; then
    # Tests wipe storage, so they get their own app id and never touch real sessions.
    OUT=bin/IronWatch-test.prg; JUNGLE=test.jungle; FLAGS=(-t)
    sed -E 's/(application id=")[0-9a-f]{8}/\100000000/' manifest.xml > bin/manifest-test.xml
fi
if [ "$MODE" = store ]; then
    COPY=$(mktemp -d /tmp/ironwatch-store.XXXXXX)
    cp -r manifest.xml monkey.jungle resources source tests "$COPY/"
    for f in plan history; do cp $f.example.json "$COPY/$f.json"; done
    "$SDK/monkeyc" -e -r -f "$COPY/monkey.jungle" -y "$CIQ/developer_key.der" -o "$ROOT/bin/IronWatch.iq" -w
    ls -l bin/IronWatch.iq; exit
fi
"$SDK/monkeyc" -f "$JUNGLE" -d $DEVICE -y "$CIQ/developer_key.der" -o "$OUT" -w "${FLAGS[@]}"
[ "$MODE" = build ] && exit

win() { (cd /mnt/c && cmd.exe /c "echo %$1%" 2>/dev/null | tr -d '\r'); }
WIN_SDK="$(tr -d '\r\n' < "$(wslpath "$(win APPDATA)")/Garmin/ConnectIQ/current-sdk.cfg")bin"
TMP_WIN="$(win TEMP)"
cp "$OUT" "$(wslpath "$TMP_WIN")/"
PRG="$TMP_WIN\\$(basename "$OUT")"
watch() { cp tools/watch.ps1 "$(wslpath "$TMP_WIN")/ironwatch-watch.ps1"
    (cd /mnt/c && timeout 100 powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$TMP_WIN\\ironwatch-watch.ps1" "$1" "$2" "$WATCH_NAME" "${3:-}" | tr -d '\r'); }
fetch() { # fetch logs|backup: copies files from the watch to ./logs or ./backup
    local stamp dir; stamp=$(date +%F_%H%M%S)
    dir="$(wslpath "$TMP_WIN")/ironwatch-$1-$stamp"; mkdir -p "$dir" "$1"
    watch "$1" "$TMP_WIN\\ironwatch-$1-$stamp"
    cp -r "$dir" "$1/$stamp"; echo "Saved in $1/$stamp"
}
if [ "$MODE" = logs ] || [ "$MODE" = backup ]; then fetch "$MODE"; exit; fi
if [ "$MODE" = motion ] || [ "$MODE" = garmin ]; then
    fetch logs
    # Activity files are named after their start, which is in the ACTIVITY lines. Files copied earlier are skipped.
    NAMES=""
    for START in $(cat logs/*/*.TXT | tr -d '\r' | awk -F';' '$1 == "ACTIVITY" && NF == 6 && $6 == "saved" { print $3 }' | sort -u); do
        MORE="" # the file can start a second or two later
        for S in 0 1 2; do
            N=$(date -d @$((START + S)) +%F-%H-%M-%S)
            ! compgen -G "motion/*/$N.*" > /dev/null || { MORE=""; break; }
            MORE+="$N,"
        done
        NAMES+=$MORE
    done
    STAMP=$(date +%F_%H%M%S); DIR="$(wslpath "$TMP_WIN")/ironwatch-motion-$STAMP"; mkdir -p "$DIR" motion
    [ -z "$NAMES" ] || watch activities "$TMP_WIN\\ironwatch-motion-$STAMP" "${NAMES%,}"
    for L in logs/*/; do cat "$L"/*.TXT > "$DIR/log-$(basename "$L").TXT"; done # a full log may have lost older sets
    cp -r "$DIR" "motion/$STAMP"
    if [ "$MODE" = motion ]; then tools/dev/motion.py "motion/$STAMP"; exit; fi
    # Every recorded activity once, whichever command copied it from the watch.
    OUT_WIN="$(win USERPROFILE)\\Downloads\\IronWatch-garmin"; OUT_DIR="$(wslpath "$(win USERPROFILE)")/Downloads/IronWatch-garmin"; mkdir -p garmin "$OUT_DIR"
    TODO=()
    for F in motion/*/*.[fF][iI][tT]; do
        N=$(basename "${F%.*}"); [ ! -e "$F" ] || [ -e "garmin/$N-sets.fit" ] || TODO+=("$F")
    done
    if [ ${#TODO[@]} = 0 ]; then echo "No new activities."; exit; fi
    NEW=$(mktemp -d /tmp/ironwatch-garmin.XXXXXX)
    tools/garmin.py convert "${TODO[@]}" "$NEW"
    if compgen -G "$NEW/*.fit" > /dev/null; then
        cp "$NEW"/*.fit garmin/; cp "$NEW"/*.fit "$OUT_DIR/"
        echo "Import the files from $OUT_WIN on connect.garmin.com, then delete the original activities there."
    fi
    exit
fi
if [ "$MODE" = install ]; then
    # Replacing the app may clear its data, so both copies are taken first.
    fetch logs; fetch backup
    cp "$OUT" "$(wslpath "$TMP_WIN")/$WATCH_NAME.prg"
    watch install "$TMP_WIN\\$WATCH_NAME.prg"; exit
fi
cd /mnt/c
if ! tasklist.exe | grep -qi '^simulator.exe'; then
    powershell.exe -NoProfile -Command "Start-Process '$WIN_SDK\\simulator.exe'"
    sleep 12
fi
if [ "$MODE" = test ]; then
    # The result line ends the wait. The full storage test alone takes most of the time.
    LOG="$ROOT/bin/test.log"; : > "$LOG"
    cmd.exe /c "$WIN_SDK\\monkeydo.bat" "$PRG" $DEVICE /t > "$LOG" 2>&1 &
    for _ in $(seq 180); do
        grep -qE '^(PASSED|FAILED)' "$LOG" && break
        kill -0 $! 2>/dev/null || break
        sleep 0.5
    done
    tr -d '\r' < "$LOG"
    powershell.exe -NoProfile -Command "Get-CimInstance Win32_Process -Filter \"Name='java.exe'\" |
        Where-Object { \$_.CommandLine -match 'MonkeyDoDeux.*IronWatch-test' } |
        ForEach-Object { Get-CimInstance Win32_Process -Filter \"ParentProcessId=\$(\$_.ProcessId)\"; \$_ } |
        ForEach-Object { Stop-Process -Id \$_.ProcessId -Force -ErrorAction SilentlyContinue }"
    grep -q '^PASSED' "$LOG"
else
    cmd.exe /c "$WIN_SDK\\monkeydo.bat" "$PRG" $DEVICE
fi
