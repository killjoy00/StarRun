# Android banner candidate — issue #103

Production IDs supplied by owner on December 2, 2026 are recorded in `data/admob_android.json` separately from iOS. **Disabled by default.** The existing Android production bundle is unchanged. The Android export uses the same pinned Poing v5.1.0 release and verified Godot 4.6.3 Android template. Only Android ad-enabled exports install the SDK and grant INTERNET; default exports remain SDK-free. AdMob-specific PR CI (branch prefix `codex/android-admob-`) uses Google's sample app and fixed-size banner IDs, with a disposable CI signing key, and checks the compiled AAB manifest. The signed Play workflow receives no test-mode flag.

Android uses a native bottom banner on title/results only, after the first-flight onboarding. UMP refresh is required in each app session before SDK initialization/ad requests; a late required form is deferred until an eligible screen. If consent, initialization, or an ad load fails, the game stays playable. Privacy options discard the banner for the remainder of the session. No Android purchase flow, rewarded ads, or gameplay changes; iOS configuration stays untouched.

## Gates before enabling live ads

- Check Play public developer website is https://killjoy00.github.io/ and the published root app-ads.txt has the publisher record. Owner reported making the website change; AdMob verification and readiness remain unverified.
- Publish applicable AdMob privacy messaging and confirm age/target-audience configuration. PG creative cap is not an age gate. Review SDK data collection; update Play Contains ads, Data safety and publicly available privacy disclosures; remove the old ad-free listing claim with the actual ad-supported release.
- Require green PR CI and physical Android/emulator test ad proof (including UMP required/not required, privacy choices, offline/no-fill, app background/resume, 320dp and current devices, safe-area and bottom-nav overlap, onboarding, combat, drafts, settings, results). Do not click live ads.
- Only after gates, enable the reviewed Android config in a separate change, verify exact manifest and signed AAB using the existing EZTrivia release request. Draft/internal first; production promotion only with explicit owner approval.
- Revert config to disabled and rebuild to roll back ad requests and SDK.

Reference: https://poingstudios.github.io/godot-admob-plugin/5.1/ ; https://developers.google.com/admob/android/next-gen/test-ads ; https://developers.google.com/admob/android/privacy .
