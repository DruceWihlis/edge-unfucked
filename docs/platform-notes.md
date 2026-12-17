# Platform notes: Connect IQ and Edge 1050

Facts about the platform and the SDK (9.3.0) that shaped the code. Target: Edge 1050, 480x800, Connect IQ 6.0.x /
API 6.0.0 (the device file of SDK 9.3.0 says `connectIQVersion` 6.0.3, the highest; the Route manifest requires 6.0.3 for the
foreground web requests, Heart and Daylight stay at 4.2.0).

## API level
- The simulator emulates the latest API: newer calls compile and run there but crash on the device (the "IQ" icon
  appears instead of the field). Check `@since` in the SDK's `api.mir` for every call; nothing newer than 6.0.0.
- `String.split()` is `@since 6.0.3`: use a hand-written split (`splitString`).
- `Garmin/Apps/OUT.BIN` lists the installed apps (protobuf-like; per app: 16-byte UUID = field 1, title = 3, file name
  = 6, installed size in bytes = field 7 as varint). The Edge rewrites it when USB is connected, so it shows the state
  after the last restart / unplug, not the live one. The installed size equals the `.prg` size, so it tells which build
  is on the Edge (`make check-device`, `tools/check_device.py`). A copied file can still be an old build.
- Crash logs on the device: `Garmin/Apps/LOGS/CIQ_LOG.YML`. `System.println` output goes to
  `Garmin/Apps/LOGS/<PRG name>.TXT` if that (empty) file exists.

## Data a data field can read
- There is no remaining-ascent value, no course elevation profile, no ClimbPro state, and no course geometry.
  `PersistedContent.Course` / `Route` expose only `getName()`, `getId()`, `toIntent()`.
- Elevation-related fields: `Activity.Info.totalAscent` (ascent so far, m), `elevationAtDestination` and
  `elevationAtNextPoint` (`elevationAtDestination` is unreliable: it tracks the current altitude, so it is ignored).
- Course fields: `distanceToDestination`, `distanceToNextPoint`, `offCourseDistance`, `nameOfDestination`,
  `nextPointName`.
- Course states as seen on the device:
  - No course: `distanceToDestination` and `offCourseDistance` are null.
  - Course just selected: `distanceToDestination` = 0, `offCourseDistance` = 0.0, destination name `--`, for a while.
  - Rider not on the course (not reached yet, or left it): `distanceToDestination` = 0 (not null),
    `offCourseDistance` = distance to the course.
  - On the course: `distanceToDestination` > 0, measured from the rider's nearest course point. When the rider joins
    mid-route, elapsed distance + distance to destination is not the route length.
  - `distanceToDestination` can also be > 0 while the rider is away from the course: the length of Garmin's temporary
    path to the start (after Resume), or a one-second glimpse of the full course. `offCourseDistance` stays truthful, so
    we trust the distance only within 50 m (course not joined yet) / 100 m (joined) of the course.
  - `nameOfDestination` is sometimes the course end name, sometimes a cue name, often `--`.
- The simulator without activity data reports `distanceToDestination` = 0.0 (non-null).
- `Weather.getCurrentConditions()` (API 3.2.0) returns the phone-synced Garmin forecast; it can be null.
  `CurrentConditions.observationLocationPosition` can serve as a last-resort place for sun times.
- Wind: `CurrentConditions.windSpeed` (m/s) and `windBearing` (deg), same on `HourlyForecast` (all @since 3.2.0). The
  docs say only "North = 0, East = 90, South = 180, West = 270". Convention checked in the source of the open source
  field uaraven/windsock (`ATWView.mc`): it takes `angle = heading - windBearing` and the component along the ride as
  `-speed * cos(angle)`, so a bearing equal to the heading (wind from straight ahead) is a headwind: the bearing is the
  direction the wind comes FROM (meteorological). `Wind.rel` / `Wind.along` use the same. One owner reported a null
  current wind with a filled forecast, hence the fallback to the nearest hourly entry within 90 min (`wind-hour`).
- `Activity.Info.currentHeading` (rad, true north, @since 1.0.0) is only trusted while the speed is >= 1.5 m/s and is
  smoothed as a unit vector (about 5 s); `Math.atan2` is @since 1.3.0.
- `UserProfile.getHeartRateZones(HR_ZONE_SPORT_BIKING)` (@since 1.2.6) returns
  `[z1Min, z1Max, z2Max, z3Max, z4Max, z5Max]`; the last value is the max HR.
- Local time = UTC + `ClockTime.timeZoneOffset` (includes DST).
- Selecting a course re-creates the data field, so model state is lost: persist what must survive (weather, place) in
  `Application.Storage`.
- Safe area: Garmin draws its pause frame on all edges and the page-swipe indicator at the bottom over full-screen
  fields. Measured on a screenshot (Edge 1050, 2026-12-13): the auto-pause frame is `0xffba00`, pixels 2..13 on every side with black
  outside; the page-swipe indicator is y 774..785 above it.

## Networking and background
- Web requests from the device go through Garmin Connect on the phone. Without a Bluetooth link the request fails with
  `-104` (`BLE_CONNECTION_UNAVAILABLE`); background requests can fail with `-104` even while connected.
- A background temporal event has a 5 minute minimum interval and about 32 KB of memory. `Background.exit()` data is
  limited to roughly 8 KB including serialization overhead (keep replies under about 4.5 KB).
- The temporal event can be registered as a `Moment` (run as soon as allowed) or a `Duration`; periodic registration
  must be renewed from the foreground, so it continues only while the field runs.
- `System.getDeviceSettings().phoneConnected` (`@since 1.1.0`, so fine on API 6.0.0; checked in the SDK 9.3.0 docs) is
  readable from a data field without any permission. It is a Bluetooth link flag, not proof that Garmin Connect is
  open. Shortly after boot it is false and the first temporal event would fail with `-104`, wasting 5 minutes. The
  Route field therefore registers its event only after the flag has been true for 10 s (checked once per second from
  `compute()`), deletes a pending event when the phone goes away, and registers again at `last event + 300 s` (a
  `Moment` earlier than that throws). If the flag never turns true (e.g. it is wrong although the phone is connected),
  it tries anyway after 60 s, so nobody gets stuck. `Background.getTemporalEventRegisteredTime()` tells whether an
  event is pending. The rules are `app/pairing/FetchSchedule.mc`.
- The pairing state is stored by the foreground in `Application.Storage` and read by the background service too:
  `skip`, `done`, `seen` (epoch seconds, only the newest is kept; `skip` is also what earlier versions wrote, so an old
  install reads as "skipped"), `su` (last pairing info), `dev` (device token). A selected course re-creates the data
  field and loses all object state, so "the rider has seen the setup screen" must live in Storage, not in the view.
  A code counts as seen after 5 s of uninterrupted drawing (`onUpdate`), not after 5 s of `compute()`, because the field
  may be computing on a page that is not on screen.
- Marking the AppBase `(:background)` produces "not available in all scopes" warnings for foreground code; mark the
  foreground methods `(:typecheck(false))`. Never call view code from the service delegate.
- A background service can read `Application.Storage` and make several web requests in one run (POST, then GET).
  The simulator runs the first temporal event shortly after start.
- Any `(:background)` annotation in the sources of an app requires the `Background` permission in its manifest, even if
  the app never uses it. Jungle `sourcePath` entries are recursive, so background-only code must live in a folder that
  only the apps with that permission include.
- Receiving phone app messages needs the `Background` and `Communications` permissions.

## Touch input
- A data field can only see taps (`InputDelegate.onTap`); no swipes, holds or buttons. Return the delegate from
  `getInitialView()` as the second element: `[view, delegate]`.
- `onTap` returns true if handled; return false for taps that are not yours so Garmin's own page controls keep working.
- `ClickEvent.getCoordinates()` is documented only as "the coordinates of the click event". In the simulator, for a
  full-screen field, they are device pixels (0..479, 0..799) and a click on the simulated screen arrives as an `onTap`.
  Whether the origin is the field or the screen on a smaller field is not documented: use a full-screen field and big areas.
- Taps can be driven headless in the simulator with XTEST (`libXtst` through ctypes: move the pointer, press, release);
  the device screen is at window offset (137, 35) on Xvfb.

## App settings and storage
- Edge 1050 path to a data field's on-device settings (getSettingsView), confirmed on the device 2026-12-16: hold
  the data page > gear (bottom right) > Data Screens opens with that page > green gear (bottom) > Connect IQ Data Fields >
  the field > Settings.
- The maximum length of a string setting is not documented (`maxLength` in `<settingConfig>` is an optional upper
  bound set by the developer). Keep strings short and validate them on load so a truncated value is rejected.
- Storage: 32 KB per value (SDK docs); the total size varies by device.
  Measured in the simulator: a 4.4 KB server reply (4 routes with track) takes about 6.5 KB of heap as a parsed
  dictionary; a parsed 29-module QR (rows as hex strings) about 1.4 KB.
- On-device settings via `AppBase.getSettingsView()` (data fields allowed since API 3.2.0) work for sideloaded builds;
  phone settings (Garmin Connect) only for store installs. The Route field shows a native `Menu2` with its two toggles.
- Sideloaded apps cannot be configured from the phone; data is baked into string resources at build time.
- An empty string resource gives a compiler warning: use a placeholder such as `none`.

## Language and compiler
- Strict type checking (`-l 2`) warns when a `Number or Null` is assigned to a non-null member: unpack into a local
  and null-check first.
- `Math.floor` and similar return Float-or-Double: add `.toFloat()` to avoid warnings.
- No `this` keyword. Module-level functions cannot be `private`.
- `Duration` and `Moment` live in `Toybox.Time` (import it).
- Floats are heap objects: keep hot paths integer-only where possible. A 32-bit Float cannot hold a Julian date to a
  minute: split the integer day number from the day fraction.
- Several annotations on one declaration are written `(:test, :typecheck(false))`. `ClickEvent` can be constructed in a
  test only with the type check off (`initialize` is internal).
- Unit tests (`(:test)` functions) are stripped from normal builds. Run `monkeyc ... -t`, then
  `monkeydo <prg> <device> -t` (needs the simulator; works under Xvfb).
- `(:demo)` / `(:nodemo)` annotations with `excludeAnnotations` in the jungle keep demo code out of normal builds.
- Launcher icon for edge1050: 68x68. The manifest needs at least one `<iq:language>`.

## Fonts and drawing
- BMFont (`.fnt` text + 8-bit gray `.png`, `alphaChnl=1`) with `antialias="true"` renders correctly. Fonts of about
  1-12 KB each; the graphics pool is small, so keep charsets minimal.
- Place text by baseline: `drawText(y = baseline - Graphics.getFontAscent(font))` (`Dc.getFontAscent` does not exist).
- Font cells paint their background: draw with `COLOR_TRANSPARENT` as background, or big number cells erase the label
  above.
- The built-in number fonts have no em dash glyph; missing values render as `--`. They do contain `~`.
- `fillPolygon` accepts at most 64 points; split long shapes.
- The device display is 16-bit colour LCD.

## Simulator
- Under Xvfb the default pixmap formats make saturated colours render as RGB stripes: start Xvfb with
  `-pixdepths 24 32`. The device screen is shown 1:1 at window offset (137, 35) and appears about 18 s after start.
- Defaults to imperial units; change in Settings to check km/m.
- Its menus (FIT/GPX playback, Settings, Phone App Message) cannot be driven headless without an input tool.

## Memory and size
- About 30 KB of the 124 KB heap per field; a `.prg` is about 150 KB (fonts and resources included).
- Course geometry has to come from elsewhere (a server or a baked resource), because the API exposes none.
