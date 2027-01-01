# Unf*cked (Android app)

Android app (12+) with two jobs: it keeps the routes for the [Route](../docs/features.md) screen (no QR, no account, no server) and tells the
Edge how full the phone is and how strong its signal is. The launcher shows it as "Unf*cked", with "99%" as the icon.
How the parts fit together: [phone-app.md](../docs/phone-app.md).

## Do you need it?
| On the Edge | Without the app | With the app |
|---|---|---|
| Rain: forecast and the rain screen | ✅ through Garmin Connect | ✅ |
| Elevation, surface, climbs, rain on the road ahead | ✅ add the GPX by [QR code](../docs/qr-code.md) | ✅ share the GPX to the app, no server |
| Phone signal in the bottom row | ❌ | ✅ |
| Phone battery on Daylight | ❌ | ✅ |
| Heart rate of a Garmin watch without starting its broadcast (test) | ❌ | ✅ |

Android 12 or newer, as an APK from the releases. Android only for now: iOS, Google Play and the App Store will come if enough of
you want them: star the repo or [open an issue](https://github.com/DruceWihlis/edge-unfucked/issues).

## Routes
Any GPX track or route with elevation: Komoot, Strava, Garmin Connect, a file from a friend. Open it with the app, share it to the app, or
tap **Add GPX**. The last added is on top. Elevation and climbs are there at once, worked out on the phone. The road
surface needs the internet once per route: the phone asks the public OpenStreetMap services itself (the coordinates of the route, nothing
else) and tries again later when it is offline. The Edge fetches the routes by itself. They stay until you delete them.

How it works: the Edge asks `http://127.0.0.1:27615/battery` through Garmin Connect; the app answers `{"v":1,"pct":64,"chg":0,"sig":2,"net":"4G"}` (`sig` = cellular signal 0..4, `net` = 5G/4G/3G/2G, both for the status row of all three fields). Only
apps on the phone itself can reach it. The routes go the same way: `GET /v1/routes`, the reply of the [server](../server/README.md).

## Set up (once)
1. Download the `.apk` from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases) and open it on the phone
   (Android asks to allow installing from this source).
2. Open it, tap **Connect Edge** and say yes to Android's questions: Nearby devices, notifications, the Edge, running in the background.

The only paired device whose name starts with "Edge" is taken by itself, otherwise you tap yours in the list. The Edge must be paired
in Garmin Connect already.

After that you never open it. Android starts it when the Edge connects and it stops about 6 minutes after the Edge is gone. While it runs
there is a silent notification, "Sharing data while you ride". With **Heart rate from my watch** on it runs all the time ("Ready when you ride"): the Edge
must find its sensor when it is switched on. The same once the watch app
(`app/watch`) has asked for the courses: it can ask at any time ("Ready for your watch"). If you "Force stop" it in the settings, open it once.

## Screens
Pictures: [field guide](../docs/features.md#the-phone-app).

Set up and nothing wrong: the routes, and on top a button for each device the rider has (**Edge**, **Watch**) with its state. Its page has
**Heart rate to Edge** and the **App log**. Every other screen is a headline, at most one small line and at most one button: one problem at a time
with the button that fixes it (permission, Bluetooth off, no paired Edge, background not allowed).
All texts are in `src/.../Screens.java`.

**App log:** what woke the app and when the Edge or the watch asked, with **Copy log** (also with a long press on a headline). "BLOCKED by
Android" in it means the app was not allowed to start from the background.

## Build
`tools/build_apk.sh` (the tools it can use are listed at its top). It also tests everything without a screen, and that the route maths
gives the same strings as the Python code of the server. The server test
needs port 27615 to be free. An update installs only if it is signed with the same key as the app on the phone.

`python3 android/make_icon.py` (needs fonttools) rebuilds the icon: `res/drawable/icon_99.xml` and `app/icons/battery.svg`.
The fonts and their licence (OFL) are copied from `app/fonts-src/` into the APK.

Status: works on a real phone with an Edge 1050 (December 2026). Its version number is the one of the release.
