# Unf*cked: Battery

Small Android app (12+) for one job: it tells the [Daylight](../docs/features.md#phone-battery) screen on the Edge how full the phone is.
The launcher shows it as "Unf*cked", with "99%" as the icon.

How it works: the Edge asks `http://127.0.0.1:27615/battery` through Garmin Connect; the app answers `{"v":1,"pct":64,"chg":0}`. Only
apps on the phone itself can reach it. No internet, no account, nothing is sent anywhere.

## Set up (once)
1. Download `Unfucked-Battery.apk` from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases) and open it on the phone
   (Android asks to allow installing from this source).
2. Open it, tap **Connect Edge** and say yes to Android's questions: Nearby devices, notifications, the Edge, running in the background.

The only paired device whose name starts with "Edge" is taken by itself, otherwise you tap yours in the list. The Edge must be paired
in Garmin Connect already.

After that you never open it. Android starts it when the Edge connects and it stops about 6 minutes after the Edge is gone. While it runs
there is a silent notification. If you "Force stop" it in the settings, open it once.

## Screens
Pictures: [field guide](../docs/features.md#the-phone-app).

Every screen is a headline, at most one small line and at most one button. Set up and nothing wrong: whether the Edge is connected.
Otherwise one problem at a time with the button that fixes it (permission, Bluetooth off, no paired Edge, background not allowed).
All texts are in `src/.../Screens.java`.

**Hidden screen:** long press the headline. It has the diary (what woke the app, when the Edge asked) and **Choose another Edge**; Back
returns. "BLOCKED by Android" in the diary means the app was not allowed to start from the background.

## Build
`tools/build_apk.sh` (the tools it can use are listed at its top). It also tests the server and the choice of the screen. The server test
needs port 27615 to be free. An update installs only if it is signed with the same key as the app on the phone.

`python3 android/make_icon.py` (needs fonttools) rebuilds the icon: `res/drawable/icon_99.xml` and `app/icons/battery.svg`.
The fonts and their licence (OFL) are copied from `app/fonts-src/` into the APK.

Status: test version, works on a real phone with an Edge 1050 (December 2026). Its version number is the one of the release.
Only the APK for now, not in Google Play: [why, and how to ask for it](../docs/features.md#the-phone-app).
