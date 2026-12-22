# Edge phone battery

Small Android app (12+) for one job: it tells the [Daylight](../docs/features.md#phone-battery) screen on the Edge how full the phone is.

How it works: the Edge asks `http://127.0.0.1:27615/battery` through Garmin Connect; the app answers `{"v":1,"pct":64,"chg":0}`. Only
apps on the phone itself can reach it. No internet, no account, nothing is sent anywhere.

## Set up (once)
1. Install the APK (Android asks to allow installing from this source).
2. Open it, allow **Nearby devices** and notifications.
3. Choose your Edge in the list (it must be paired in Garmin Connect already) and confirm Android's dialog.
4. **Allow background**.

After that you never open it. Android starts it when the Edge connects and it stops about 6 minutes after the Edge is gone. While it runs
there is a silent notification. If you "Force stop" it in the settings, open it once.

**Diary** at the bottom of the app: what woke it ("Android saw the Edge", "Bluetooth connected", "app opened") and when the Edge asked.
"BLOCKED by Android" there means the app was not allowed to start from the background: check step 4.

## Build
`tools/build_apk.sh` (packages from the Ubuntu archive, see the top of the script). It also tests the server part.

Status: test version. Not tried on a real phone yet: whether Android wakes it for an Edge that belongs to Garmin Connect, and whether
Garmin Connect passes the request on.
