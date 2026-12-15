# Android / Google Play delivery

## Status

Star/Run is a **Godot 4.6.3** game with a single shared GDScript gameplay tree across
iOS, Web, Windows, Linux and Android. The Android preset is configured to produce a
Google Play **Android App Bundle (AAB)** under the package ID `com.rsm.starrun`.

- Player-facing name: **Star/Run**. Android `versionName` initially `1.3`; versionCode `1`.
- Target: **Android API 36** (Android 16), minimum API 26, arm64 and x86_64.
- First release: **free and ad-free**. No Android AdMob SDK, purchase or Play Games
  Services integration is claimed. Local saves, Daily scores and achievements remain available.
- Same gameplay and progression as the current main branch; Android Game Center is disabled.
- Icon: generated from the existing original `assets/icon.svg`, not a substitute design.
- CI workflow: [Android Play AAB build](../.github/workflows/android.yml) checks that a
  signed AAB can be produced using a **temporary CI-only key**. Never upload this
  disposable-key artifact to Google Play; it is not the production upload key.

- **Back button/gesture:** `application/config/quit_on_go_back` is off. Back pauses a
  flight, closes a sheet or steps back a menu (the same as Escape); only the title
  screen exits, and it saves first. Godot's default would quit instantly mid-flight.
- **Haptics:** the `VIBRATE` permission is enabled; without it Godot silently ignores
  `Input.vibrate_handheld()`. `tools/android-export.sh` fails if the compiled
  manifest lacks it.

Use an Android emulator or supported device to check rendering, touch, insets,
state persistence, resume/background, pacing, daily date rollover and all four
world bosses. Record the test environment and do not label emulator results
as handset measurements.

## Play Console portrait-hardware warning (resolved by Android v2)

Godot 4.6.3 exports the game's portrait orientation. Android interprets a
portrait-oriented activity as *implicitly requiring* portrait-capable hardware,
which blocks Play review and filters out some devices. Orientation is a
presentation preference, not required device hardware for Star/Run.

The Android release script now installs the Godot Gradle template separately,
adds `<uses-feature android:name="android.hardware.screen.portrait"
android:required="false" />` to its Android manifest, and then exports the AAB.
It decodes the **signed merged AAB manifest** using pinned Google bundletool
1.18.3 and fails if the portrait hardware feature is not explicitly optional
or if the activity stops requesting its original portrait layout. This is
Android-only: no iOS/desktop configuration changes are made.

The Play replacement must have a **higher versionCode than the original v1**.
Android v2 uses versionCode 2 and user-visible versionName 1.3.1. Updating an
already uploaded v1 AAB in place is unsupported. Before sending to review, use
the v2 release, not the original v1.

## Automated export and signing

The canonical export is `bash tools/android-export.sh` on a runner with
OpenJDK 17, Android SDK 36 and pinned Godot 4.6.3. It downloads matching Android
export templates, rasterizes the original logo with Godot, imports the game,
performs a script smoke test, installs the Android Gradle template, and exports
`build/android/StarRun.aab`.

The command requires Godot's standard release signing environment variables
`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`,
and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. Signing credentials are **not**
committed to this public repository. The shared EZTrivia release workflow should
use its existing Google Play service account and upload keystore, with its
publisher permissions explicitly checked for the new Star/Run app.

A publishing runner can provide `STARRUN_ANDROID_VERSION_CODE` and
`STARRUN_ANDROID_VERSION_NAME` to stamp a build number into its disposable
checkout. Never reuse a Play versionCode; no iOS marketing version is changed.

## Google Play account steps (one-time, browser only)

1. In [Google Play Console](https://play.google.com/console), click **Create app**.
   App name **Star/Run**, app type **Game**, free, default language **English (United States)**.
   Use Android package name **`com.rsm.starrun`**, if available.
2. Complete Play app signing enrollment. If asked, choose Google's managed app-signing
   key; the GitHub release workflow supplies the **upload** key. Do not upload a
   temporary CI-key build. Give the existing Play service account access to this
   new app's testing tracks if its current permissions are app-scoped.
3. Complete the **Games** listing, support email, public privacy policy URL,
   data safety, content rating, target audience and content declarations. Declare
   the actual shipped ad-free binary; do not claim Android ads, online leaderboards
   or purchases before they exist. Privacy-policy draft: [PRIVACY.md](../PRIVACY.md).
4. Upload the Play-signed AAB to **Internal testing** using the shared release
   workflow, then add testers and verify launch and restore in a Play-enabled test
   environment.
   This is **not** a production release.
5. After Android verification, start any required **closed testing** and obtain
   production access before promoting to a public launch. Personal developer
   accounts created after November 13, 2023 generally require at least **12 opted-in
   testers continuously for 14 days** before requesting production access.
6. Final public publication and countries/territories must be authorized separately.

## Play listing draft

**Title:** Star/Run

**Short description:** Build a powerful ship in a four-world tactical space roguelite.

**Full description:**

Your ship flies and fires automatically. Your job is choosing the upgrades that
change how it fights and saving your abilities for the moments that matter.

Fly through four worlds with different enemies, weapons, and bosses.
Pick from six ships and six pilots, build powerful combinations from active
abilities and passive upgrades, and choose your route after every boss fight.

Spend earned Cores on permanent Hangar upgrades. Return stronger, try a different
ship, or tackle a tougher difficulty. Daily Challenges give you a fresh run to
compare against your own best.

There's no steering or aiming. Star/Run is about build choices, tradeoffs and
deciding when to use the abilities you have.

Use genuine game captures (not mock cards) for phone screenshots, ideally from
a production-signed Android build. Suggested order: combat and ability buttons;
three-way upgrade; world/boss; route selection; Hangar; ship and pilot; Daily.

## Release guards

Do not publish to `production` in the first pipeline. An Android AAB build
and a Play Internal release do **not** establish runtime behavior,
store policy approval, or eligibility for production. Reuse Google Play signing
and API credentials through the shared EZTrivia repository; do not copy private
credentials into StarRun or any PR branch.
