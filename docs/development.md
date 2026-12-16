# Development

`app/core/` is shared logic, `app/pairing/` the Edge side of the QR pairing, `app/devices/<model>/` screens, fonts and
layout of one Edge model, `server/` the route server, `tools/` build and test scripts.

## Build, run, sideload
1. Install the Connect IQ SDK via SDK Manager (needs a Garmin login; tested with 9.3.0), download the `edge1050` device, install a JDK.
2. Developer key outside the repo: `mkdir -p ~/.garmin && openssl genrsa -out /tmp/k.pem 4096 &&
   openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/k.pem -out ~/.garmin/developer_key.der -nocrypt`.
3. `make build-all` builds the three apps (or `make route|heart|daylight`); no route is baked unless
   `GPX=` is given (`make build-all GPX=path/to/route.gpx` bakes profile + elevation graphic).
4. `make test` = Python tests + Monkey C unit tests on the simulator (started headless under Xvfb if no DISPLAY).
5. Sideload: connect the Edge by USB (MTP), open it once in the file manager so gvfs mounts it, then
   `make sideload-all` (or `make sideload-route` ...). Eject, then on the Edge add the field to a data page
   (1 field per page, full screen) from the Connect IQ fields list.
6. Demo builds (`make demo-all`, optional `DEMO=<scenario>`; `make sideload-demo-all`): ignore real data and play a synthetic
   ride along the synthetic demo route (`tools/testdata/demo.gpx`, the default GPX of demo builds; 6 Dec, 13:00 start, synthetic HR, 2 km off-route detour in the middle).
   Scenarios: `loop` (default, ~1 km per 2 s), `route:0.47` (fixed point of the ride), `route:0.08` (early ride, <20 min), `minmax-big` (highest / lowest point 4808 / 1035 m, ~12 h 45 m left),
   `off`, `noroute`, `small:0.45`; wind in the status row (ride of `route:0.47`): `wind:<from-degrees>` (28 km/h, 0 = in the face, 90 = from the right), `wind-long` (worst case: -12°, -15..-10°, 45 km/h, 100%), `wind-none`, `wind-nohead` (no heading: ring); every other scenario has 28 km/h from 20 degrees right of ahead; setup screen: `setup` (code + Skip / Done), `setup-wait`, `setup-error`, `setup-phone`, `setup-paired` (a paired rider tapped the checklist: QR for the next GPX), `skipped-paired` (a paired rider skipped this course: bar + "Tap to add elevation"); profile area: `waiting`, `waiting-phone`, `skipped`, `noprofile`; one checklist state each: `steps-phone`, `steps-code`, `steps-done`, `steps-upload`, `steps-error`, `steps-gps`, `steps-course`, `steps-away`, `steps-upload-new` (paired, away from the course: "Elevation: tap for QR"), `steps-waiting-new` (the same after Done on the QR: "Elevation: countdown"), `steps-match`. Taps on the demo screens work like on the Edge (nothing is stored). Normal builds contain no demo code (`:demo` annotation).
7. Screenshots: `bash tools/sim_shot.sh bin/EdgeUnfuckedDemo-Route.prg shot.png` (own Xvfb + simulator, 480x800 PNG).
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

## Off route
Course known but `distanceToDestination` null: remaining distance/ascent are estimated, shown grey with `~` and an
"Off route" pill (layout never moves); exact values return automatically when back on course. A distance to destination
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

## Release
The store only gets a version that already has a GitHub release; version numbers match.
1. Bump the version in `README.md` and in the `server/web.py` footer.
2. `make store` and `make test`.
3. Commit. Create the branch `release-vX.Y.Z` holding only the `.prg` files, `SHA256SUMS` and `NOTES.md`
   (`.github/workflows/release.yml` checks out that branch) and push it. Tag `vX.Y.Z` on main and push the tag: the
   workflow creates the GitHub release.
4. Check that the release exists on GitHub.
5. Upload the same `.iq` files to the Connect IQ Store with the same version number.
