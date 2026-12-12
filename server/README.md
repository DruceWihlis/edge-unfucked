# Edge Unfucked route server

FastAPI service. People pair their Edge with a browser using a 6-character code (no accounts, no passwords), upload GPX
files, and the Edge fetches compact route profiles. The profile code is `gpxprofile.py`, shared with `tools/gpx2profile.py`.
An optional owner path serves the Komoot planned tours of one account from the environment.

## Edge API
- `GET /health` -> `ok`
- `POST /v1/devices` -> `{"v":1,"token","code"}`. The token is random and only its SHA-256 is stored.
- `GET /v1/routes?limit=8` with `Authorization: Bearer <device token>` ->
  `{"v":1,"routes":[{"id","name","len","asc","p","e","t","changed"}],"code":"ABC234"}`. `code` is a currently valid
  pairing code (stable until used or expired after 24 h, then a new one). Whole reply <= 4500 bytes (oldest routes
  dropped). Unknown token -> 401.
- Owner: if `API_TOKEN` is set, that exact token gets the Komoot routes (no `code`). No other token can reach them.
- `t` is the coarse track `t1;<n>;<lat0>,<lon0>;<data>` (see `gpxprofile.encode_track`).

## Web
`GET /` (code entry, or routes + upload when paired), `GET /privacy`, `POST /pair`, `POST /routes?name=` (raw GPX body),
`POST /routes/{id}/delete`, `POST /delete-all`, `POST /logout`. Session cookie: random, hashed in the DB, HttpOnly, Secure
(except on localhost), SameSite=Strict, 30 days. State-changing requests must carry a same-site `Origin`. CSP with nonces,
`Cache-Control: no-store`. Upload needs JavaScript (fetch); everything else works without.

## Limits
GPX max 5 MB (enforced while streaming), 20 routes per device, routes deleted after 30 days, devices unseen for 90 days
removed. Per client IP, in memory: pairing 10/min, device creation 10/h, uploads 30/h (429). At most 2 GPX parses at a time,
off the event loop. The raw GPX is never stored or logged.
Client IP: `X-Real-IP` when `RAILWAY_ENVIRONMENT` is set (Railway's documented header) or `CLIENT_IP_HEADER` names a
header, otherwise the TCP peer.

## Storage
SQLite at `$DATA_DIR/app.db` (WAL; default `./data`): `devices`, `codes`, `sessions`, `routes`, all keyed by device with
`ON DELETE CASCADE`. The Komoot owner cache is `$DATA_DIR/profiles.json`. Run a single instance.

## Config (env)
`DATA_DIR`, `PORT`, optional `API_TOKEN`, `KOMOOT_EMAIL`, `KOMOOT_PASSWORD`, `CLIENT_IP_HEADER`. See `.env.example`.

## Local
`make server-test` from the repo root, or `cd server && python3 -m venv .venv && .venv/bin/pip install -r requirements-dev.txt && .venv/bin/pytest -q`.
Run: `DATA_DIR=/tmp/eu .venv/bin/uvicorn main:app --port 8000`.

## Deploy (Railway)
Build from `Dockerfile`, attach a volume mounted at `/data` (the container fixes its ownership, then runs as a non-root user),
set the variables above, one replica. Without a volume all pairings are lost on every deploy.
