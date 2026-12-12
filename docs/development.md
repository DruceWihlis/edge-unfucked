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
   Scenarios: `loop` (default, ~1 km per 2 s), `route:0.47` (fixed point of the ride), `route:0.08` (early ride, <20 min),
   `off`, `noroute`, `small:0.45`. Normal builds contain no demo code (`:demo` annotation).
7. Screenshots: `bash tools/sim_shot.sh bin/EdgeUnfuckedDemo-Route.prg shot.png` (own Xvfb + simulator, 480x800 PNG).
8. Route server: `server/` (FastAPI; see `server/README.md`). `make server-test`, `make server-run` (needs
   `server/.env` with Komoot creds + `API_TOKEN`). The Route field fetches from it
   when `~/.garmin/edge-unfucked-server.json` (`{"url","token"}`, outside the repo) exists at build time
   (`tools/gen_server_config.py` → `gen/route/source/ServerConfig.mc`); otherwise the feature is off.

## Off route
Course known but `distanceToDestination` null: remaining distance/ascent are estimated, shown grey with `~` and an
"OFF ROUTE" pill (layout never moves); exact values return automatically when back on course.

## Route profile (ascent remaining)
Connect IQ has no remaining-ascent data, so the field computes it from the route's elevation profile.
1. Export the route from Komoot as GPX.
2. `python3 tools/gpx2profile.py route.gpx` — prints the profile string (stdout) and a summary (length, total ascent,
   string length; stderr). Compare the total ascent with Komoot's number.
3. Build with it baked in: `make build-all GPX=path/to/route.gpx` (or `make sideload-all GPX=...`). The same run also bakes the elevation shape (resource `RouteElevation`, 121 samples) for the profile graphic. Without `GPX` the ascent
   remaining cell shows `--`. A new route = rebuild + copy again. Output goes to `gen/route/` (gitignored).
4. Later (Connect IQ Store install): paste the string into the app setting "Route profile" in Garmin Connect; the
   setting overrides the baked-in one. A plain number there = total planned ascent (remaining = total - ascent so far).
- Test routes: `python3 tools/gen_test_gpx.py` writes synthetic GPX files to `tools/testdata/`.
- Tests: `make test`.
- Field shows `--` if no position along the route is available, or if course length (elapsed + remaining) differs
  >15% from the profile (wrong route).

## Public build
`make release SERVER_URL=https://host` builds the three fields into `release/` without any personal config, owner token
or baked route, and checks that. Never share files from `bin/`: a personal build contains your server token.
