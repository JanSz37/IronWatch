#!/bin/bash
# Usage: tools/dev/screens.sh out.png "keys" ["keys" ...]
# Shows the app after each group of keys and joins the screens into one picture.
# Keys: G start, B back, + up, - down, M hold up, F hold down. "" captures the first screen.
# Works on a temporary copy with its own app id, so real data in the simulator is safe.
set -euo pipefail
OUT=$(realpath -m "$1"); shift
for KEYS in "$@"; do [[ "$KEYS" =~ ^[GBMF+-]*$ ]] || { echo "Unknown key in: $KEYS"; exit 1; }; done
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
COPY=$(mktemp -d /tmp/ironwatch-screens.XXXXXX)
cd "$ROOT"
for f in plan history; do [ -f $f.json ] || cp $f.example.json $f.json; done
cp -r manifest.xml monkey.jungle plan.json history.json resources source tests tools run.sh "$COPY/"
sed -i -E 's/(application id=")[0-9a-f]{8}/\111111111/' "$COPY/manifest.xml"
sed -i 's#bin/IronWatch\.prg#bin/IronWatch-screens.prg#' "$COPY/run.sh"
python3 - "$COPY/source" "$@" <<'PY'
import sys
root, steps = sys.argv[1], sys.argv[2:]
path = root + '/MainView.mc'
text = open(path).read()
old = '    function tick() as Void {\n'
assert text.count(old) == 1
plan = ', '.join('"%s"' % s for s in steps)
text = text.replace(old, '''    private var _tick as Number = 0;
    function tick() as Void {
        var steps = [%s] as Array<String>;
        var map = { 'G' => KEY_GO, 'B' => KEY_BACK, '+' => KEY_PLUS, '-' => KEY_MINUS, 'M' => KEY_OVERVIEW, 'F' => KEY_FINE };
        if (_tick %% 3 == 0 && _tick / 3 < steps.size()) {
            var keys = steps[_tick / 3].toCharArray();
            for (var i = 0; i < keys.size(); i++) { _nav.press(map[keys[i]] as Key, Time.now().value()); }
            System.println("SCREEN " + (_tick / 3));
            if (_nav.exitRequested) { System.exit(); } // normally done by MainDelegate
        }
        _tick++;
''' % plan).replace('import Toybox.Time;\n', 'import Toybox.System;\nimport Toybox.Time;\n')
open(path, 'w').write(text)
path = root + '/IronWatchApp.mc'
text = open(path).read()
old = '        var plan = Application.loadResource'
assert text.count(old) == 1
open(path, 'w').write(text.replace(old, '        Application.Storage.clearValues();\n' + old))
PY
TMP_WIN="$(cd /mnt/c && cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')"
TMP="$(wslpath "$TMP_WIN")"
cp tools/dev/screens.ps1 "$TMP/ironwatch-screens.ps1"
timeout $(($# * 3 + 40)) "$COPY/run.sh" app > "$COPY/app.txt" 2>&1 &
for _ in $(seq 60); do grep -q 'SCREEN 0' "$COPY/app.txt" && break; sleep 0.5; done
grep -q 'SCREEN 0' "$COPY/app.txt" || { cat "$COPY/app.txt"; echo "App did not start"; exit 1; }
sleep 1
(cd /mnt/c && timeout $(($# * 3 + 30)) powershell.exe -NoProfile -ExecutionPolicy Bypass \
    -File "$TMP_WIN\\ironwatch-screens.ps1" $# 2900 "$TMP_WIN\\ironwatch-screens.png") > /dev/null
cp "$TMP/ironwatch-screens.png" "$OUT"
grep -iE 'error|exception' "$COPY/app.txt" || true
echo "Saved $OUT"
