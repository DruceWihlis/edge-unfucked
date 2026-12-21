# Edge Unfucked route server

FastAPI service. People pair their Edge with a browser using a 6-character code (no accounts, no passwords), upload GPX
files, and the Edge fetches compact route profiles. The profile code is `gpxprofile.py`, shared with `tools/gpx2profile.py`.

## Edge API
- `GET /health` -> `ok`
- `POST /v1/devices` -> `{"v":1,"token","code"}`. The token is random and only its SHA-256 is stored.
- `GET /v1/routes?limit=8` with `Authorization: Bearer <device token>` ->
  `{"v":1,"routes":[{"id","name","len","asc","p","e","t","changed","hi","lo"}],"code":"ABC234"}`. `code` is a currently valid
  unused pairing code (stable until used or expired after 24 h, then a new one; a used code is never handed out again). The `qr` (of `<PUBLIC_URL>/#<code>`) is sent also when `paired` (the rider taps the checklist to upload the next route). Whole reply <= 4500 bytes incl. the QR (oldest routes
  dropped). Unknown token -> 401.
- `hi` / `lo` are the exact highest and lowest elevation of the route in whole metres, taken from the GPX elevations
  before resampling (the 121-sample shape `e` cuts sharp peaks). Both are left out for routes stored before they existed.
- `s` is the road surface, `s1;A120R30G35T105U20...`: category letter + run length in 10 m units from the route start (same
  distance axis as `len`; the units sum to `len/10`). `A` asphalt, `R` cobbles (rough paved), `G` gravel, `T` trail, `U` unknown.
  At most 400 bytes (shortest runs are merged into neighbours; runs under 50 m never appear). Left out while the route's
  `surface_status` is `pending` or `failed` and for routes stored before the feature (never computed later: the GPX is not kept).
  When the 4500-byte budget is tight, `s` is taken off the oldest routes first (the newest keeps it longest), only then routes are dropped.
- `t` is the coarse track `t1;<n>;<lat0>,<lon0>;<data>` (see `gpxprofile.encode_track`).

## Web
`GET /` (code entry, or routes + upload when paired), `GET /privacy`, `POST /pair`, `POST /routes?name=` (raw GPX body),
`POST /routes/{id}/delete`, `POST /delete-all`, `POST /logout`. Session cookie: random, hashed in the DB, HttpOnly, Secure
(except on localhost), SameSite=Strict, 30 days. State-changing requests must carry a same-site `Origin`. CSP with nonces,
`Cache-Control: no-store`. Upload needs JavaScript (fetch); everything else works without.

## Surface
`POST /routes` answers as before; afterwards one process-wide background worker (`surface.py`, one job at a time, queue of 50)
computes the surface from ~1 point per 120 m kept in memory (the raw GPX is never stored or logged). Valhalla `trace_attributes`
(`https://valhalla1.openstreetmap.de`, bicycle, map_snap) in chunks of at most 800 points, at least 1.1 s between requests,
30 s timeout, 2 retries with backoff on 5xx / 429 / network errors; a chunk Valhalla cannot do goes to an Overpass matcher
(`overpass-api.de`, tags -> category), and a chunk neither can do is `U`. All `U` or all chunks failed -> `failed`.
Columns `routes.surface` and `routes.surface_status` (`pending` / `ok` / `failed`) are added at start, idempotently. A `pending`
route older than 10 minutes counts as `failed` (the process restarted). The routes page shows "surface: ok / pending / failed".
Privacy: the downsampled route coordinates (no name, no elevation) go to the public FOSSGIS Valhalla instance and bbox queries to
Overpass; `GET /privacy` says so. Descriptive User-Agent, no personal data. Manual check: `python3 tools/surface_probe.py <gpx>`.
Tests never reach the public services (`tests/conftest.py` blocks the HTTP function).

## Climbs
Found in `gpxprofile.find_climbs` on the profile's 20 m resample + 100 m smoothing. A climb starts at a local minimum and goes on
while the elevation stays above `top - max(10 m, 10 % of the climb so far)`; it ends at its top. Then the start moves forward and
the top back while 200 m of road rises less than 2 % (no flat lead-in, no summit plateau). Kept when gain >= 80 m, length
>= 500 m and average >= 3 %. Max grade = steepest 100 m. Constants at the top of `gpxprofile.py`. Background:
`docs/research/climbs.md`.

Wire format, reply key `c` per route (absent for routes stored before climbs existed):
```
c1;<U>;<climb>;<climb>;...
```
- `U` = metres per distance unit: 50 for routes <= 204 km, else 100 (<= 409 km), else 200.
- Numbers use `gpxprofile.ALPHABET` (64 chars): 1 char = 0..63, 2 chars = `idx(a) * 64 + idx(b)`.
- climb = `start`(2, units of U) `len`(2, units) `gain`(2, m, max 4095) `max`(1, %) `bins`(N chars): N equal parts of the climb,
  each its grade in whole % + 8 (clamped 0..63). Decoders take N from the length (`len(climb) - 7`).
- Route order. No climbs: `c1;<U>;`. Size cap 500 chars: the climbs with the smallest gain are dropped first.
- Golden vector (server and Edge tests): `c1;50;BAAqCMJNOPRQPOM;EABQEEKLOGQSP` = start 3200 m, len 2100 m, gain 140 m,
  max 9 %, bins [5, 6, 7, 9, 8, 7, 6, 4]; start 12800 m, len 4000 m, gain 260 m, max 10 %, bins [3, 6, -2, 8, 10, 7].

## Pairing codes
Single use, valid for 24 h. A used code is not deleted but marked (`codes.used`) and remembered until its original expiry, so
`POST /pair` can tell "used" from "unknown or expired" (same read-only work, same rate limits):
- valid code: opens a browser session (also for a browser that is connected to that Edge already; its old session ends);
- used code, browser has a live session for the same Edge: 303 to `/`, nothing changes;
- used code otherwise: 400 "This code has already been used, so your Edge is connected ..." (the Edge keeps fetching by itself);
- unknown or expired code: 400 "That code is not valid or has expired ...".

Someone who guesses a code (31^6, 10 tries a minute per IP) learns only that a code was used in the last 24 h, never whose.
The routes page is given the codes of its own device (valid and used) by `GET /`, only for a browser with a session, so its
script can hide the "switch Edge" note for them. The `#CODE` fragment itself never leaves the browser.
The Edge shows a cached code only while the last reply is at most 6 minutes old (see `docs/design-principles.md`, rule 29).

## Limits
GPX max 5 MB (enforced while streaming), 20 routes per device, routes deleted after 30 days, devices unseen for 90 days
removed. Per client IP, in memory: pairing 10/min, device creation 10/h, uploads 30/h (429). At most 2 GPX parses at a time,
off the event loop. The raw GPX is never stored or logged.
Client IP: `X-Real-IP` when `RAILWAY_ENVIRONMENT` is set (Railway's documented header) or `CLIENT_IP_HEADER` names a
header, otherwise the TCP peer.

## Storage
SQLite at `$DATA_DIR/app.db` (WAL; default `./data`): `devices`, `codes`, `sessions`, `routes`, all keyed by device with
`ON DELETE CASCADE`. Columns added later (`routes.hi`, `routes.lo`, `routes.surface`, `routes.surface_status`, `codes.used`, nullable) are added to an existing database at
start, idempotently; no row is touched. Run a single instance.

## Config (env)
`DATA_DIR`, `PORT`, `PUBLIC_URL`, `CLIENT_IP_HEADER`, all optional. `make server-run` works without a `.env`. See `.env.example`.

## Local
`make server-test` from the repo root, or `cd server && python3 -m venv .venv && .venv/bin/pip install -r requirements-dev.txt && .venv/bin/pytest -q`.
Run: `DATA_DIR=/tmp/eu .venv/bin/uvicorn main:app --port 8000`.

## Deploy (Railway)
Build from `Dockerfile`, attach a volume mounted at `/data` (the container fixes its ownership, then runs as a non-root user),
set the variables above, one replica. Without a volume all pairings are lost on every deploy.
