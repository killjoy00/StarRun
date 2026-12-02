#!/usr/bin/env bash
# Install pinned Poing v5.1.0 for Android ONLY, in a disposable export checkout.
set -euo pipefail
mode="${STARRUN_ANDROID_ADMOB_TEST_MODE:-0}"
[[ "$mode" == 0 || "$mode" == 1 ]] || { echo "Invalid Android AdMob test mode" >&2; exit 1; }
config=data/admob_android.json
ids="$(python3 - "$config" "$mode" <<'PY'
import json, re, sys
c = json.load(open(sys.argv[1]))
if sys.argv[2] == "1":
    print("ca-app-pub-3940256099942544~3347511713")
    print("ca-app-pub-3940256099942544/6300978111")
elif c.get("enabled") is True:
    app, banner = c["app_id"], c["banner_unit_id"]
    if not re.fullmatch(r"ca-app-pub-1217971050094766~[0-9]{10}", app):
        raise SystemExit("Invalid Android production app ID")
    if not re.fullmatch(r"ca-app-pub-1217971050094766/[0-9]{10}", banner):
        raise SystemExit("Invalid Android production banner ID")
    print(app)
    print(banner)
else:
    print("disabled")
PY
)"
if [[ "$ids" == disabled ]]; then
    echo "Android AdMob disabled; no advertising SDK installed."
    exit 0
fi
app_id="$(printf '%s\n' "$ids" | sed -n '1p')"
banner_id="$(printf '%s\n' "$ids" | sed -n '2p')"
version=v5.1.0
base="https://github.com/poingstudios/godot-admob-plugin/releases/download/$version"
cache="${RUNNER_TEMP:-/tmp}/starrun-android-admob-$version"
mkdir -p "$cache"
download_verified() {
    local name="$1" hash="$2"
    if [[ ! -s "$cache/$name" ]]; then
        curl --fail --location --retry 3 "$base/$name" -o "$cache/$name"
    fi
    echo "$hash  $cache/$name" | sha256sum -c -
}
download_verified poing-godot-admob-v5.1.0.zip 8c53ff52719edf6a81cc7d32a9cdaad2d9e11693c85faca25008a1c19355726f
download_verified android-template-v4.6.3.zip f7fdf644d50c0e231d8f02ae044057e489d0bcafcf50e908a4858477e7ee05ee
python3 - "$cache" "$app_id" "$banner_id" "$mode" <<'PY'
import json, pathlib, sys, zipfile
cache, app, banner, test = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4] == "1"
root = pathlib.Path(".")
addon = root / "addons/admob"
def members(name):
    with zipfile.ZipFile(cache / name) as z:
        for e in z.infolist():
            p = pathlib.PurePosixPath(e.filename)
            if e.is_dir():
                continue
            if p.is_absolute() or ".." in p.parts or chr(92) in e.filename:
                raise SystemExit("Unsafe AdMob archive path")
            yield p.parts, z.read(e)
def write(dest, payload):
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(payload)
for parts, payload in members("poing-godot-admob-v5.1.0.zip"):
    if "addons" in parts:
        write(root.joinpath(*parts[parts.index("addons"):]), payload)
if not (addon / "plugin.cfg").is_file():
    raise SystemExit("AdMob editor addon missing")
binroot = addon / "android/bin"
for parts, payload in members("android-template-v4.6.3.zip"):
    write(binroot.joinpath(*parts), payload)
if len(list(binroot.rglob("*.aar"))) < 3:
    raise SystemExit("Android AdMob native ads/core/UMP libraries missing")
(binroot / "package.gd").write_text('const VERSION := "v5.1.0"\n')
project = root / "project.godot"
p = project.read_text()
# The Android export starts from a clean checkout without editor plugins.
if "[editor_plugins]" in p or "[admob]" in p:
    raise SystemExit("Unexpected pre-existing editor/admob settings; review before export")
p += '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/admob/plugin.cfg")\n'
p += '\n[admob]\n\ngeneral/android/enabled=true\ngeneral/android/app_id="%s"\ngeneral/ios/enabled=false\n' % app
project.write_text(p)
preset = root / "export_presets.cfg"
p = preset.read_text()
head, marker, android = p.partition("[preset.4.options]")
if not marker or android.count("permissions/internet=false") != 1:
    raise SystemExit("Expected Android internet permission was not found")
preset.write_text(head + marker + android.replace("permissions/internet=false", "permissions/internet=true", 1))
native = root / "scripts/admob_android_runtime.gd.txt"
(root / "scripts/admob_native_runtime.gd").write_text(native.read_text())
cfgpath = root / "data/admob_android.json"
cfg = json.loads(cfgpath.read_text())
cfg.update(enabled=True, app_id=app, banner_unit_id=banner, test_mode=test)
cfgpath.write_text(json.dumps(cfg, indent=2) + "\n")
print("Installed pinned Android AdMob/UMP with", "Google demo IDs" if test else "configured live IDs")
PY
