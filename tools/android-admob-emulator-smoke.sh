#!/usr/bin/env bash
# Exercise the actual Godot Android runtime using only Google's demo inventory.
# No Play credentials, no real ad requests, no taps on ads.
set -euo pipefail
aab=build/android/StarRun.aab
work="${RUNNER_TEMP:?}/starrun-android-export"
output=build/android/admob-smoke
mkdir -p "$output"
python3 - "$aab" <<'PY'
import json, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as z:
    config = next(n for n in z.namelist() if n.endswith("/assets/data/admob_android.json"))
    d = json.loads(z.read(config))
    assert d["enabled"] is True and d["test_mode"] is True
    assert d["app_id"] == "ca-app-pub-3940256099942544~3347511713"
    assert d["banner_unit_id"] == "ca-app-pub-3940256099942544/6300978111"
PY
jar="$work/bundletool-all-1.18.3.jar"
test -s "$jar"
java -jar "$jar" build-apks --bundle="$aab" --output="$output/demo.apks" \
  --connected-device --ks="$RUNNER_TEMP/starrun-ci-only.p12" --ks-key-alias=ci-only \
  --ks-pass=pass:ci-only-password --key-pass=pass:ci-only-password
java -jar "$jar" install-apks --apks="$output/demo.apks"
rm -f "$output/demo.apks"
adb shell pm clear com.rsm.starrun >/dev/null
adb logcat -c
adb shell monkey -p com.rsm.starrun -c android.intent.category.LAUNCHER 1
# Boot the actual installed Android package, without skipping UMP.
for _ in $(seq 1 36); do
  adb logcat -d -v brief | grep -E 'STARRUN_ADS:|SCRIPT ERROR:|FATAL EXCEPTION|Missing native plugin' > "$output/events.log" || true
  if grep -Fq 'STARRUN_ADS: Banner visible' "$output/events.log"; then
    break
  fi
  if grep -Eq 'STARRUN_ADS: Retry in|STARRUN_ADS: Showing consent choices' "$output/events.log"; then
    break
  fi
  sleep 5
done
adb exec-out screencap -p > "$output/screen.png"
cat "$output/events.log"
grep -Fq 'STARRUN_ADS: Runtime configured' "$output/events.log"
grep -Fq 'STARRUN_ADS: Consent requested' "$output/events.log"
if grep -Eq 'Missing native plugin|SCRIPT ERROR:|FATAL EXCEPTION' "$output/events.log"; then
  echo "::error::Native runtime or app error"
  exit 1
fi
if grep -Fq 'STARRUN_ADS: Banner visible' "$output/events.log"; then
  grep -Fq 'STARRUN_ADS: Banner requested' "$output/events.log"
  grep -Fq 'STARRUN_ADS: Banner loaded' "$output/events.log"
  echo 'DEMO_BANNER_VISIBLE' | tee "$output/verdict.txt"
elif grep -Eq 'STARRUN_ADS: Retry in|STARRUN_ADS: Showing consent choices' "$output/events.log"; then
  echo 'EXTERNAL_CONSENT_OR_AD_RESPONSE; VISIBILITY NOT PROVEN' | tee "$output/verdict.txt"
  echo "::warning::SDK is running but demo banner visibility was not established; inspect events and screenshot."
else
  echo "::error::No banner callback or consent outcome within smoke window"
  exit 1
fi
adb shell pidof com.rsm.starrun >/dev/null
