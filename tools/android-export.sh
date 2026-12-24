#!/usr/bin/env bash
# Generate a signed, Google Play-compatible Android App Bundle from the exact Godot 4.6.3 source.
# Keystores are supplied through environment variables and never committed.
set -euo pipefail
version=4.6.3
template_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version.stable"
work="${RUNNER_TEMP:-/tmp}/starrun-android-export"
mkdir -p "$template_dir" "$work"
base="https://github.com/godotengine/godot/releases/download/$version-stable"

if [[ ! -s "$template_dir/android_source.zip" || ! -s "$template_dir/android_release.apk" || ! -s "$template_dir/android_debug.apk" ]]; then
  curl --fail --location --retry 3 "$base/Godot_v$version-stable_export_templates.tpz" -o "$work/templates.tpz"
  unzip -oqj "$work/templates.tpz" \
    'templates/android_source.zip' 'templates/android_release.apk' 'templates/android_debug.apk' \
    -d "$template_dir"
fi
for artifact in android_source.zip android_release.apk android_debug.apk; do
  test -s "$template_dir/$artifact"
done

: "${JAVA_HOME:?OpenJDK 17 is required}"
: "${ANDROID_HOME:?Android SDK installation is required}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Release keystore is required}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Release key alias is required}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Release key password is required}"
test -f "$ANDROID_HOME/platforms/android-36/android.jar"
test -s "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
test -s assets/icon.svg
grep -Fq 'gradle_build/target_sdk="36"' export_presets.cfg
grep -Fq 'package/unique_name="com.rsm.starrun"' export_presets.cfg
grep -Fq 'gradle_build/export_format=1' export_presets.cfg

# Version overrides apply only to this build's disposable checkout.
if [[ -n "${STARRUN_ANDROID_VERSION_CODE:-}" || -n "${STARRUN_ANDROID_VERSION_NAME:-}" ]]; then
  python3 - <<'PY'
import os
import re
from pathlib import Path

code = os.environ.get("STARRUN_ANDROID_VERSION_CODE", "")
name = os.environ.get("STARRUN_ANDROID_VERSION_NAME", "")
if not code.isdecimal() or not 1 <= int(code) <= 2100000000:
    raise SystemExit("Android release versionCode must be a positive Play-safe integer")
if not re.fullmatch(r"[0-9][A-Za-z0-9.+_-]{0,31}", name):
    raise SystemExit("Android release versionName contains unsupported characters")
path = Path("export_presets.cfg")
head, marker, android = path.read_text().partition("[preset.4.options]")
if not marker:
    raise SystemExit("Android preset is missing")
android, num_codes = re.subn(r"(?m)^version/code=[0-9]+$", f"version/code={code}", android, count=1)
android, num_names = re.subn(r'(?m)^version/name="[^"]*"$', f'version/name="{name}"', android, count=1)
if (num_codes, num_names) != (1, 1):
    raise SystemExit("Android version fields are missing from export preset")
path.write_text(head + marker + android)
print(f"Android versionName={name}, versionCode={code}")
PY
fi

bash tools/install-admob-android.sh

godot --headless --path . --script tools/generate-android-icon.gd
test -s assets/android-icon.png
godot --headless --path . --editor --import --quit 2>&1 | tee "$work/import.log"
godot --headless --path . --quit-after 10 2>&1 | tee "$work/startup.log"
if grep -Eq 'SCRIPT ERROR:|ERROR: Failed to load script' "$work/import.log" "$work/startup.log"; then
  echo "::error::Godot scripts failed to parse; Android export stopped"
  exit 1
fi

# Install the exact official Godot 4.6.3 Gradle source template into the
# Android build tree. The Godot CLI --install-android-build-template flag MUST
# be combined with an export, so that flag would build before we could patch
# the manifest. Match Godot ExportTemplateManager's installation layout:
# android/.build_version = Godot version, sources under android/build.
# This directory is generated in CI, never committed to the repository.
mkdir -p android/build
printf '%s\n' "$version.stable" > android/.build_version
unzip -oq "$template_dir/android_source.zip" -d android/build
touch android/build/.gdignore
test -s android/build/build.gradle
test -s android/build/src/main/AndroidManifest.xml
chmod +x android/build/gradlew

# Requesting portrait orientation otherwise IMPLICITLY requires portrait
# screen hardware. Override that requirement without changing screen rotation.
python3 tools/android-orientation-manifest.py patch android/build/src/main/AndroidManifest.xml

# Compile into the generated template. No native SDKs are added to desktop exports.
mkdir -p android/build/starrun_java/com/rsm/starrun/billing
cp tools/StarRunBilling.java android/build/starrun_java/com/rsm/starrun/billing/
cat >>android/build/build.gradle <<'GRADLE'

android.sourceSets.main.java.srcDir("starrun_java")
dependencies { implementation 'com.android.billingclient:billing:8.3.0' }
GRADLE
python3 - <<'PYTHON'
from pathlib import Path
manifest = Path("android/build/src/main/AndroidManifest.xml")
raw = manifest.read_text()
assert raw.count("</application>") == 1
manifest.write_text(raw.replace("</application>", """
        <meta-data android:name="org.godotengine.plugin.v2.StarRunBilling"
            android:value="com.rsm.starrun.billing.StarRunBilling"/>
    </application>"""))
PYTHON
mkdir -p build/android
godot --headless --path . --export-release Android \
  build/android/StarRun.aab 2>&1 | tee "$work/export.log"
test -s build/android/StarRun.aab
unzip -tq build/android/StarRun.aab
unzip -Z -1 build/android/StarRun.aab | grep -Fqx 'base/manifest/AndroidManifest.xml'
jarsigner -verify build/android/StarRun.aab

# Always inspect the COMPILED manifest in the .aab, not just the template,
# since Play evaluates the compiled merged manifest when filtering devices.
bundletool_version="1.18.3"
bundletool="$work/bundletool-all-$bundletool_version.jar"
curl --fail --location --retry 3 \
  "https://github.com/google/bundletool/releases/download/$bundletool_version/bundletool-all-$bundletool_version.jar" \
  -o "$bundletool"
java -jar "$bundletool" dump manifest --bundle=build/android/StarRun.aab --module=base \
  > "$work/compiled-AndroidManifest.xml"
grep -Fq 'org.godotengine.plugin.v2.StarRunBilling' "$work/compiled-AndroidManifest.xml"
grep -Fq 'com.android.vending.BILLING' "$work/compiled-AndroidManifest.xml"
python3 tools/android-orientation-manifest.py verify "$work/compiled-AndroidManifest.xml"
# Haptics are silently disabled on Android without this permission.
grep -Fq 'android.permission.VIBRATE' "$work/compiled-AndroidManifest.xml" || {
  echo "::error::Compiled manifest lacks android.permission.VIBRATE; haptics would not work"
  exit 1
}
python3 - "$work/compiled-AndroidManifest.xml" <<'PY'
import json, sys, zipfile, xml.etree.ElementTree as ET
cfg = json.load(open("data/admob_android.json"))
root = ET.parse(sys.argv[1]).getroot()
a = "{http://schemas.android.com/apk/res/android}"
meta = {e.get(a + "name"): e.get(a + "value") for e in root.findall("./application/meta-data")}
permissions = {e.get(a + "name") for e in root.findall("./uses-permission")}
key = "com.google.android.gms.ads.APPLICATION_ID"
if cfg.get("enabled"):
    assert meta.get(key) == cfg["app_id"], "Compiled Android AdMob app ID missing or wrong"
    assert "android.permission.INTERNET" in permissions, "AdMob requires INTERNET permission"
    assert not any("CONFIGURATION_ERROR" in k for k in meta if k), "AdMob plugin reports missing libraries"
    for plugin in ("PoingGodotAdMob", "PoingGodotAdMobAdView", "PoingGodotAdMobConsentInformation", "PoingGodotAdMobUserMessagingPlatform"):
        assert meta.get("org.godotengine.plugin.v2." + plugin), f"Missing native singleton registration: {plugin}"
    with zipfile.ZipFile("build/android/StarRun.aab") as z:
        names = z.namelist()
        configs = [n for n in names if n.endswith("/assets/data/admob_android.json")]
        assert len(configs) == 1, "Missing or duplicate packaged Android ad configuration"
        assert json.loads(z.read(configs[0])) == cfg, "Packaged Android ad configuration differs from approved export"
        assert any(n.endswith("/assets/scripts/admob_native_runtime.gdc") or n.endswith("/assets/scripts/admob_native_runtime.gd") for n in names), "Packaged native ad runtime missing"
        assert any(n.endswith("/assets/scripts/admob_native_runtime.gd.remap") or n.endswith("/assets/scripts/admob_native_runtime.gd") for n in names), "Packaged script remap missing"
    print("Packaged Android ad config, runtime and native plugin registrations verified")
else:
    assert key not in meta, "Ads disabled but compiled manifest contains AdMob app ID"
print("Compiled Android AdMob manifest mode verified:", "enabled" if cfg.get("enabled") else "disabled")
PY
echo "Built signed Star/Run Android App Bundle with optional portrait hardware for com.rsm.starrun"
