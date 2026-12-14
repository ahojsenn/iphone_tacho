#!/bin/bash
# Baut und testet die App im iOS-Simulator mit Code Coverage und prüft den Schwellenwert.
# Aufruf: tools/ci/ios-test.sh <Mindestabdeckung in Prozent>
# Läuft in GitHub Actions (Job „ios“) und lokal, sofern ein iOS-Simulator installiert ist.
# Kein Signieren nötig (CODE_SIGNING_ALLOWED=NO), also keine Schlüssel im Spiel.
set -euo pipefail
cd "$(dirname "$0")/../.."
MIN="${1:?Mindestabdeckung in Prozent angeben}"
OUT="${TACHO_IOS_OUT:-$PWD/build/ios}"   # DerivedData, Testergebnisse; build/ ist in .gitignore
RESULT="$OUT/Tests.xcresult"
rm -rf "$OUT"; mkdir -p "$OUT"

# Erstes verfügbares iPhone mit der neuesten iOS-Version wählen.
SIM=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
devs = json.load(sys.stdin)["devices"]
# Nur allgemeine Laufzeiten wie ...SimRuntime.iOS-27-2, keine gerätespezifischen (iOS-27-2-iPhone19-4).
ver = {k: [int(x) for x in m.group(1).split("-")] for k in devs if (m := re.search(r"\.iOS-(\d+(?:-\d+)*)$", k))}
ios = sorted(ver, key=ver.get, reverse=True)
for k in ios:
    for d in devs[k]:
        if d["name"].startswith("iPhone"):
            print(d["udid"]); sys.exit()
sys.exit("Kein iPhone-Simulator verfügbar")')
echo "Simulator: $SIM"

rc=0
xcodebuild test -project Tacho.xcodeproj -scheme Tacho -destination "id=$SIM" \
  -derivedDataPath "$OUT/dd" -resultBundlePath "$RESULT" -enableCodeCoverage YES \
  CODE_SIGNING_ALLOWED=NO > "$OUT/xcodebuild.log" 2>&1 || rc=$?
grep -E "error:|✔|✘|[Tt]est .*(passed|failed)|\*\* .* \*\*" "$OUT/xcodebuild.log" || true
if [ "$rc" -ne 0 ]; then
  echo "xcodebuild test fehlgeschlagen (Exit $rc). Letzte Zeilen des Logs:"
  tail -60 "$OUT/xcodebuild.log"
  exit "$rc"
fi

xcrun xccov view --report --json "$RESULT" > "$OUT/coverage.json"
python3 - "$OUT/coverage.json" "$MIN" <<'PY'
import json, os, sys
report, minimum = json.load(open(sys.argv[1])), float(sys.argv[2])
target = next(t for t in report["targets"] if t["name"] == "Tacho.app")
pct = 100 * target["lineCoverage"]
lines = [f"| Datei | Zeilen | Abdeckung |", "|---|---:|---:|"]
for f in sorted(target["files"], key=lambda f: f["name"]):
    lines.append(f"| {f['name']} | {f['coveredLines']}/{f['executableLines']} | {100*f['lineCoverage']:.1f} % |")
summary = f"### iOS-Testabdeckung (Tacho.app)\n\n**{pct:.2f} %** Zeilen, Schwellenwert {minimum:.2f} %\n\n" + "\n".join(lines) + "\n"
print(summary)
if os.environ.get("GITHUB_STEP_SUMMARY"):
    open(os.environ["GITHUB_STEP_SUMMARY"], "a").write(summary)
if pct < minimum:
    sys.exit(f"Abdeckung {pct:.2f} % liegt unter dem Schwellenwert {minimum:.2f} %")
PY
