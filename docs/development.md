# Development

`app/core/` is shared logic, `app/pairing/` the Edge side of the QR pairing, `app/devices/<model>/` screens, fonts and
layout of one Edge model, `server/` the route server, `tools/` build and test scripts.

## Build, run, sideload
1. Install the Connect IQ SDK via SDK Manager (needs a Garmin login; tested with 9.3.0), download the `edge1050` device, install a JDK.
2. Developer key outside the repo: `mkdir -p ~/.garmin && openssl genrsa -out /tmp/k.pem 4096 &&
   openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/k.pem -out ~/.garmin/developer_key.der -nocrypt`.
3. `make build-all` builds the three apps (or `make route|heart|daylight`); no route is baked unless
   `GPX=` is given (`make build-all GPX=path/to/route.gpx` bakes profile + elevation graphic).
4. `make test` = Python tests + Monkey C unit tests on the simulator (started headless under Xvfb if no DISPLAY; ~19 s, of which ~12 s is the compile and ~10 s simulator start-up, so the number of tests hardly matters). `make server-test` ~3 s (the test database runs without fsync).
5. Sideload: connect the Edge by USB (MTP), open it once in the file manager so gvfs mounts it, then
   `make sideload-all` (or `make sideload-route` ...). Eject, then on the Edge add the field to a data page
   (1 field per page, full screen) from the Connect IQ fields list.
6. Demo builds (`make demo-all`, optional `DEMO=<scenario>`; `make sideload-demo-all`): ignore real data and play a synthetic
   ride along the synthetic demo route (`tools/testdata/demo.gpx`, the default GPX of demo builds; 6 Dec, 13:00 start, synthetic HR, 2 km off-route detour in the middle).
   Scenarios: `loop` (default, ~1 km per 2 s), `route:0.47` (fixed point of the ride), `route:0.08` (early ride, <20 min),
   `off`, `noroute`, `small:0.45`; wind in the status row (ride of `route:0.47`): `wind:<from-degrees>` (28 km/h, 0 = in the face, 90 = from the right), `wind-long` (worst case: -12°, -15..-10°, 45 km/h, 100%), `wind-none`, `wind-nohead` (no heading: ring); every other scenario has 28 km/h from 20 degrees right of ahead; rain (ride of `route:0.47`, fixed hours): `rain` (rain ahead with a heavy hour), `rain-light` (light rain now), `rain-dry`, `rain-garmin` (the Garmin fallback: first 15 h unknown, 12 h known, no mm), each also with `-open` to start with the RAIN screen; every other scenario has the `rain-light` data; `rain-route` (Route at the place of `climbs-route` with light, heavy and normal rain ahead on the profile); setup screen: `setup` (code + Skip / Done), `setup-wait`, `setup-error`, `setup-phone`, `setup-paired` (a paired rider tapped the checklist: QR for the next GPX), `skipped-paired` (a paired rider skipped this course: bar + "Tap to add elevation"); profile area: `waiting`, `waiting-phone`, `skipped`, `noprofile`; one checklist state each: `steps-phone`, `steps-code`, `steps-done`, `steps-upload`, `steps-error`, `steps-gps`, `steps-course`, `steps-away`, `steps-upload-new` (paired, the server has answered: "Elevation: tap for QR"), `steps-waiting-new` (the same after Done on the QR: "Elevation: waiting for GPX…"), `steps-match` (server not asked yet: "Elevation: loading…"). Climbs (Route): `climbs-route`, `climbs-on`, `climbs-top`, `climbs-approach`, `climbs-next`, `climbs-later`, `climbs-done` (a done climb opened from the list), `climbs-list`, `climbs-list2`, `climbs-list3`, `climbs-listnow`, `climbs-off`, `climbs-flat`, `climbs-small` (described in `app/core/DemoRide.mc`). surface (Route; every other scenario has a synthetic surface string with all five categories): `surface-none` (no surface data: no band, no SURFACE block, taller profile), `surface-end` (the last 8 km: the window is cut at the route end), `surface-off` (off route: the strip stays at the last on-course position), `surface-short` (route start, many short pieces), `surface-asphalt` (almost all asphalt), `surface-list` / `surface-list-asphalt` (the surface of the whole route, opened with a tap on SURFACE), `surface-list-off` (off route), `surface-list-crumbs` (pieces too narrow to draw); `arc` / `arc-off` (the day arc opened by a tap), `rain-off-open`. Daylight speed note: `slow` (14.2 km/h, below the average: red), `stopped`. Daylight battery block (`make demo-daylight DEMO=...`): `batt:ok`, `batt:tight`, `batt:empty`, `batt:empty-long` (empty in 8 h 10 min), `batt:charge`, `batt:charge-full`, `batt:measure`, `batt:end` (~12 min before the finish: now and finish ticks share the height), `batt:last` (the same, the battery dies in 5 min: three ticks), `batt:noroute`, `batt:off` (setting off); they replay a synthetic history through the real `Battery` model; `:phone-ok`, `:phone-tight`, `:phone-empty`, `:phone-same`, `:phone-last`, `:phone-charge`, `:phone-measure`, and the states without a fresh reading `:phone-connecting`, `:phone-lost`, `:phone-silent`, `:phone-away`, `:phone-asleep` after any scenario add the PHONE row; `:nospeed`, `:noride`, `:nobattery` after any scenario switch a Daylight block off (combinable; all three = the full-screen layout, e.g. `route:0.47:nospeed:noride:nobattery`). Taps on the demo screens work like on the Edge (nothing is stored). Normal builds contain no demo code (`:demo` annotation).
7. Screenshots: `bash tools/sim_shot.sh bin/EdgeUnfuckedDemo-Route.prg tmp/shot.png` (own Xvfb + simulator, 480x800 PNG).
8. Route server: `server/` (FastAPI; see `server/README.md`). `make server-test`, `make server-run` (`server/.env` is optional;
   see `server/.env.example`). Normal, sideload and release builds bake the server URL `SERVER_URL`
   (default `https://edge-unfucked.up.railway.app`; override on the command line, e.g. `SERVER_URL=http://localhost:8000`)
   via `tools/gen_server_config.py` into `gen/route/source/ServerConfig.mc`; the Edge pairs itself (QR + code).
   `SERVER_URL=` (empty) builds with the server feature off. Demo builds and `make test` always use an empty URL.

## Which build is on the Edge?
`make check-device` (or `python3 tools/check_device.py [OUT.BIN]`) reads `Garmin/Apps/OUT.BIN` from the mounted Edge (or
a copy) and prints per app the installed size and which local build (`bin/`, `release/`) it equals, else "OLD / unknown
build". The Edge rewrites that file when USB is connected, so it shows the state after the last restart / unplug, not
the live one: restart the Edge after copying, then check. Tests: `tools/test_check_device.py` (synthetic bytes).

## Wind in the status row
Logic in `app/core/Wind.mc` (relative angle, component, colour hysteresis, arrow step, smoothing, nearest hourly entry;
tests in `WindTest.mc`), data in `Wx.read` (stored in the `wx` entry), drawing in `EpField.drawStatus`. The Route build
logs `EU t=<epoch> wind-cur|wind-hour|wind-none code=- phone=<0|1>` when the source changes (Heart and Daylight have no
log helper). Fonts n28 (range) and t20 (low / high column) come from `python3 tools/mkfont.py n28 t20`.

## Rain forecast (Route profile, Daylight, RAIN screen)
`Rain` (app/core, tested in `RainTest.mc`) holds 48 hours from local midnight and does the parsing, the facts in words, the rain ahead on a route, day change and
storage (key `rain`). `RainClient` (source/common, all three fields) asks Open-Meteo from the foreground while the phone is
connected and a position is known (latitude / longitude with 2 decimals): at start, then every 60 min, after a failure in 2,
5, then every 15 min; one request in flight, given up after 45 s. Open-Meteo's `precipitation` is the sum of the hour BEFORE
its time stamp. Without it, or when it is older than 6 h, Garmin's `getHourlyForecast()` condition and temperature fill in
(never its precipitation chance, see findings). Log: `EU t=.. rain-ok|rain-fail|rain-wx code=..` (no position). Demo builds
never ask.

## Phone battery (Daylight + android/)
`PhoneLink` (app/core, tested in `PhoneLinkTest.mc`) decides when to ask and whether the row exists, `PhoneClient` sends
`GET http://127.0.0.1:27615/battery` (Garmin Connect passes it to the phone itself), a second `Battery` makes the forecast. The answer:
`{"v":1,"pct":64,"chg":0,"sig":2,"net":"4G"}`. `sig` and `net` are the status row signal: every field asks every 10 s while on screen, Daylight every 30 s when hidden, after 3 failures every 30 s, never less often (`PhoneSignal`, tested in `PhoneSignalTest.mc`; demo `:sig-5g|4g|3g|weak|none`). What the row says without a fresh reading is `PhoneLink.state` (design rule 26c). The same reply has `rv`, the version of the app's route list: when it changes, the Route field fetches the list from the app.
Android side: `android/`, build with `tools/build_apk.sh`. Test without a phone: run any server on port 27615 on this computer and start the
normal build in the simulator (`make daylight`), it asks 127.0.0.1 of the computer.

## Foreground route polling (Route)
`RouteFetcher` (app/pairing) is the one place that talks to the route server (POST /v1/devices once, GET /v1/routes); the
background `RouteServiceDelegate` and the foreground poll in `RouteApp.pollTick` both use it and hand the reply to
`RouteApp.onBackgroundData`. The view calls `pollFg()` once per second from `compute()`; `FgPoll` (pure, tested in
`FgPollTest.mc`) decides: wanted = server configured, window open and (unpaired, or paired without a matched route and with
no route stored / a QR closed with Done <10 min ago / the course not matched and the server not asked yet, or the rider away
from it), or the QR screen open without a code; a tap that opens the QR asks at once; one request in flight (given up after
30 s), 10 s between tries, 30 s after a failure. The temporal event stays the slow fallback. Needs `minApiLevel` 6.0.3
(the Edge 1050's own level) in `manifest-route.xml`. Log: `EU t=.. fg-register|fg-routes|fg-fail code=..`.
Local test: `make server-run` (or `DATA_DIR=/tmp/eu server/.venv/bin/uvicorn main:app --port 8000` in `server/`), build with
`make route SERVER_URL=http://localhost:8000`, run in the simulator (`monkeydo bin/EdgeUnfucked-Route.prg edge1050`, console
shows the `EU` lines; simulator storage lives in `/tmp/com.garmin.connectiq/GARMIN/APPS/DATA`, delete it for a fresh start).
Read the code from the screen, `curl -c jar -H 'Origin: http://localhost:8000' -d code=XXXXXX localhost:8000/pair`, then
`curl -b jar -H 'Origin: http://localhost:8000' --data-binary @tools/testdata/demo.gpx 'localhost:8000/routes?name=Demo'`.

## Off route
Course known but `distanceToDestination` null: remaining distance/ascent are estimated, shown grey with `~`, and the
three screens get a yellow striped warning curtain with an "OFF ROUTE" label (layout never moves); exact values return automatically when back on course. A distance to destination
reported more than 50 m (100 m once joined) from the course is not trusted; at the start of a loop a small one is
ignored until real progress.

## Route profile (ascent remaining)
Connect IQ has no remaining-ascent data, so the field computes it from the route's elevation profile.
1. Export the route from your route planner as GPX.
2. `python3 tools/gpx2profile.py route.gpx` — prints the profile string (stdout) and a summary (length, total ascent,
   string length; stderr). Compare the total ascent with your planner's number.
3. Build with it baked in: `make build-all GPX=path/to/route.gpx` (or `make sideload-all GPX=...`). The same run also bakes the elevation shape (resource `RouteElevation`, 121 samples) for the profile graphic. Without `GPX` the ascent
   remaining cell shows `--`. A new route = rebuild + copy again. Output goes to `gen/route/` (gitignored).
4. Later (Connect IQ Store install): paste the string into the app setting "Route profile" in Garmin Connect; the
   setting overrides the baked-in one. A plain number there = total planned ascent (remaining = total - ascent so far).
- Test routes: `python3 tools/gen_test_gpx.py` writes synthetic GPX files to `tools/testdata/`.
- Tests: `make test`.
- Field shows `--` if no position along the route is available, or if course length (elapsed + remaining) differs
  >15% from the profile (wrong route).

## Public build
`make release SERVER_URL=https://host` builds the three fields into `release/` (`SERVER_URL` must be https; `GPX=` is
ignored) without a baked route or demo code, and checks that with `tools/release_check.py`.
Publishing a release: push the files from `release/*.prg` and a `NOTES.md` as a branch named `release-<tag>`, then push
the tag. `.github/workflows/release.yml` creates the GitHub release from that branch. The signing key never leaves the
developer's machine.

`make store` does the same and adds the `.iq` packages for the Connect IQ Store, where the apps are called "Unf*cked".

## Where files go
Docs layout: `docs/README.md`. Anything generated on the way (screenshots, renders, scratch scripts) goes to `tmp/`
(git-ignored, delete freely). `docs/images/` holds only pictures the README / field guide use; a mockup that decided a
version goes to `docs/mockups/<version>/`; release notes to `docs/release-notes/<version>.md`.

## Tests in GitHub
`.github/workflows/tests.yml` runs on every push to main and every pull request: the Python tools, the route server and the
Android app. The Monkey C tests are not there (simulator and device files need a Garmin login): run `make test` before a release.

## Release
The store only gets a version that already has a GitHub release; version numbers match.
1. Bump `VERSION` in `server/web.py` (shown on the Privacy page) and `server/surface.py`, and `versionCode` + `versionName` in
   `android/AndroidManifest.xml`.
2. `make store`, `make test`, `make server-test` and `tools/build_apk.sh`. The APK must always be signed with the same key
   (`~/.android/debug.keystore` on the developer's machine), else nobody can update.
3. `tools/screens.sh docs/release-notes/X.Y.Z` (every screen state on five sheets), look through them, link them from
   `docs/release-notes/X.Y.Z.md`.
4. Commit. Create the branch `release-vX.Y.Z` holding only the `.prg` files, `Unfucked.apk`, `SHA256SUMS` and `NOTES.md`
   (`.github/workflows/release.yml` checks out that branch) and push it. Tag `vX.Y.Z` on main and push the tag: the
   workflow creates the GitHub release.
5. Check that the release exists on GitHub.
6. Upload the same `.iq` files to the Connect IQ Store with the same version number.
