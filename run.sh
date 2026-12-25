#!/bin/bash
# Usage: ./run.sh build | test | app | install | logs | backup
#   app      run in the Windows simulator
#   install  save logs and app data, then copy the app to the watch connected by USB
#   logs     copy IronWatch logs from the watch to ./logs
#   backup   copy encrypted app data from the watch to ./backup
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
"$SDK/monkeyc" -f "$JUNGLE" -d $DEVICE -y "$CIQ/developer_key.der" -o "$OUT" -w "${FLAGS[@]}"
[ "$MODE" = build ] && exit

win() { (cd /mnt/c && cmd.exe /c "echo %$1%" 2>/dev/null | tr -d '\r'); }
WIN_SDK="$(tr -d '\r\n' < "$(wslpath "$(win APPDATA)")/Garmin/ConnectIQ/current-sdk.cfg")bin"
TMP_WIN="$(win TEMP)"
cp "$OUT" "$(wslpath "$TMP_WIN")/"
PRG="$TMP_WIN\\$(basename "$OUT")"
watch() { cp tools/watch.ps1 "$(wslpath "$TMP_WIN")/ironwatch-watch.ps1"
    (cd /mnt/c && timeout 100 powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$TMP_WIN\\ironwatch-watch.ps1" "$@" "$WATCH_NAME" | tr -d '\r'); }
fetch() { # fetch logs|backup: copies files from the watch to ./logs or ./backup
    local stamp dir; stamp=$(date +%F_%H%M%S)
    dir="$(wslpath "$TMP_WIN")/ironwatch-$1-$stamp"; mkdir -p "$dir" "$1"
    watch "$1" "$TMP_WIN\\ironwatch-$1-$stamp"
    cp -r "$dir" "$1/$stamp"; echo "Saved in $1/$stamp"
}
if [ "$MODE" = logs ] || [ "$MODE" = backup ]; then fetch "$MODE"; exit; fi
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
