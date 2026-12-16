# Research: road surface along a route (server-side, at GPX upload)

Date: 2026-12-16. Status: research only, no code changed. Items marked (unverified) come from memory or
third-party pages, not from an official source.

## Target categories
ASPHALT, ROUGH_PAVED, GRAVEL, TRAIL, UNKNOWN. The elevation profile must never depend on this data.

## A. GraphHopper Map Matching API
- Endpoint: `POST https://graphhopper.com/api/1/match?profile=bike&key=...` with the GPX in the body
  ([docs](https://docs.graphhopper.com/openapi/map-matching)).
- Path details are supported on `/match` (repeat `details=surface&details=road_class&details=smoothness`).
  The result is in `paths[0].details.<name>` as `[from_idx, to_idx, value]` triples. `track_type` is
  also a GH path detail name (unverified for `/match`; the docs page I could fetch does not list names).
  Source: [forum thread](https://discuss.graphhopper.com/t/map-matching-get-back-surface-and-street-type-informations/7712).
- GH `surface` values are raw OSM values (asphalt, paved, cobblestone, gravel, compacted, ground...), which is
  finer than Valhalla. `smoothness` is raw OSM too, so it can feed ROUGH_PAVED.
- Requires an API key, which means an account. We were told not to create one, so **not tested**.
- Free plan ([pricing](https://www.graphhopper.com/pricing/)): 500 credits/day, 5 locations per request on routing,
  no SLA, forum support. The credit cost and per-request point cap of `/match` are not stated on the page.
  Credit cost depends on the number of GPS locations, per the match docs.
- Terms: **the Free plan is non-commercial only**. A hobby open-source app is likely fine; check the TOS before use.
- Self-hosting is possible (open source, Apache-2.0, `graphhopper/map-matching`) but needs planet or regional PBF
  and RAM. Not worth it here.

## B. Valhalla `trace_attributes` (FOSSGIS public instance)
- Host `https://valhalla1.openstreetmap.de` (version 3.9.3 at test time, `/status` lists `trace_attributes`).
  No key, no account.
- Policy ([FOSSGIS terms](https://fossgis.de/arbeitsgruppen/osm-server/nutzungsbedingungen)): volunteer-run, no
  availability guarantee, max 1 request/second, primarily meant for OSM contributors and the OSM website.
  Valhalla docs say "fair usage like the OSRM/Nominatim demo servers"
  (a CRAN vignette quotes 1 call/user/s, 100 calls/s total: unverified). Heavy or commercial use should self-host.
  Send a descriptive User-Agent.
- Request: `POST /trace_attributes` JSON with `shape` (lat/lon list), `costing: "bicycle"`,
  `shape_match: "map_snap"` (robust for noisy tracks; `edge_walk` only for exact-road tracks), optional
  `trace_options` (`search_radius`, `gps_accuracy`), and `filters` with `attributes` and `action: "include"` to keep
  the response small.
- Server-side hard limits in the default config (unverified for this instance, from Valhalla `valhalla.json`
  defaults): trace max_distance 200 km, max_shape 16000 points, max_gps_accuracy 100 m, max_search_radius 100 m.
- Valhalla `Surface` enum (confirmed in
  [graphconstants.h](https://github.com/valhalla/valhalla/blob/master/valhalla/baldr/graphconstants.h)):
  paved_smooth, paved, paved_rough, compacted, dirt, gravel, path, impassable.
- **Real test (synthetic fictional track `tools/testdata/demo.gpx`, 50 and 546 points, bicycle, map_snap):**

| Test | Points | HTTP | Time | Body |
|---|---|---|---|---|
| Berlin 4-point toy line | 4 | 200 | <1 s | 11 KB (unfiltered) |
| demo.gpx first 100, every 2nd | 50 | 200 | 1.95 s | 9.5 KB |
| demo.gpx every 4th | 546 | 200 | 1.91 s | 50 KB |

  Edge fields returned: `surface`, `use`, `road_class`, `length` (km), `begin_shape_index`, `end_shape_index`,
  plus `names`, `cycle_lane`, `bicycle_network` when requested. `begin/end_shape_index` index into the input shape,
  so edges map straight back to our points. Observed (surface, use) combinations over the 546-point test:
  paved_smooth/road, paved/footway, compacted/path, dirt/track (10.4 km), gravel/track, path/path,
  paved_rough/track, gravel/driveway, paved/steps. There is no `smoothness` and no `tracktype` field.
  Valhalla folds both into its surface (tracktype and smoothness are used by the graph builder, details lost).
- Use `use` to separate TRAIL from GRAVEL: `use=path|mountain_bike|footway` with surface in {compacted, dirt, path}
  is TRAIL; `use=track` is GRAVEL or TRAIL depending on surface.

## C. BRouter (https://brouter.de)
- Is a router, not a map matcher. `GET /brouter?lonlats=lon,lat|lon,lat&profile=trekking&alternativeidx=0&format=geojson`
  ([ServerHandler](https://github.com/abrensch/brouter/blob/master/brouter-server/src/main/java/btools/server/request/ServerHandler.java)).
- Tested: GeoJSON `properties.messages` is a table with columns `Longitude, Latitude, Elevation, Distance, ... WayTags, NodeTags`.
  `WayTags` is the raw OSM tag string per routed way, e.g. `highway=footway surface=paving_stones`.
  So raw `surface`, `highway`, `tracktype`, `smoothness` are available (as far as the tags exist).
- Problem: it re-routes between the points we give it, so the result is its own path, not our track. Following the
  track needs dense via-points (limited waypoint count, `straight` segments) and the path may deviate. No documented
  usage policy found for brouter.de (informal "be nice"); no rate limits published. Fallback only.

## D. Overpass API (do-it-ourselves matching)
- Query: `way(around:25,<lat,lon list>)[highway]; out geom tags;` per route chunk (bbox is cheaper than `around`
  with hundreds of points). Limits ([docs](https://dev.overpass-api.de/overpass-doc/en/preface/commons.html)):
  about 10k requests/day and 1 GB/day per IP, slots with cool-down, HTTP 429/504 when overloaded, default 180 s / 512 MiB.
- Pros: full raw tags (surface, tracktype, smoothness, highway, bicycle), no matching quality surprises from
  a third party, deterministic mapping table. Cons: we must write the matcher: project each track point to the nearest
  way segment within about 15-25 m, break ties by bearing, handle parallel ways (cycleway next to road), junction
  jitter, then smooth. A 150 km route needs several bbox queries and returns many MB (all roads in the corridor).
  Expected 5-30 s and about 200 lines of Python (shapely/rtree optional).
- Best raw-tag quality of all options, but the highest complexity. Good second fallback or later phase.

## E. Komoot / RideWithGPS / Strava
- Komoot [v007 docs](https://static.komoot.de/doc/external-api/v007/index.html) define `GET /tours/{id}/surfaces` and
  `/tours/{id}/way_types`: ordered segments with `from` (inclusive) / `to` (exclusive) indices into the tour
  coordinate array, **only for planned tours**. Official docs say partner contract required (OAuth). Third-party scrapers
  read public tours without login (unverified, undocumented use). `share_token` query param exists. ToS risk: using
  the API without a partner contract is prohibited. Only useful if the user imports from a Komoot link, which is
  a different feature. Surface enum values not seen in docs (unverified: e.g. `sf#asphalt`, `sf#cobbles`).
- RideWithGPS has a documented API, but it needs an API key and approval, and its surface data is per-route
  (`surface` in the route points) on their own tracks only. Strava: no public per-segment surface; not usable.
- Verdict: ignore for the upload path (we receive a plain GPX, not a link).

## F. Mapping table (OSM tags to our categories)
Evaluate top to bottom, first match wins. Tags of the way carrying the track point.

| Category | OSM condition |
|---|---|
| ASPHALT | `surface` in asphalt, paved, concrete:lanes, chipseal, metal (bridge); or `surface` unset and `highway` in motorway..residential, cycleway, living_street, service and `smoothness` not bad |
| ROUGH_PAVED | `surface` in paving_stones, sett, cobblestone, unhewn_cobblestone, concrete:plates, concrete, bricks, metal_grid, wood; or paved with `smoothness` in intermediate, bad, very_bad, horrible, very_horrible, impassable |
| GRAVEL | `surface` in gravel, fine_gravel, compacted, pebblestone, unpaved, rock; `tracktype` grade1-grade2 with no surface; `highway=track` unset surface and grade1-2 |
| TRAIL | `highway` in path, bridleway, footway (unpaved) or `track` with `tracktype` grade3-5 / unset, or `surface` in dirt, ground, earth, mud, sand, grass, grass_paver, woodchips, snow, ice |
| UNKNOWN | no usable tags, or Valhalla `impassable` |

Notes: `surface=concrete` alone is smooth (slab joints are `concrete:plates`); put it in ASPHALT unless `smoothness` is
bad. `highway=track` without surface/tracktype defaults to TRAIL-ish GRAVEL: choose GRAVEL (most are forest roads)
if `bicycle` is not `no`, TRAIL if `mtb:scale` is set.

| Service value | Our category |
|---|---|
| Valhalla `paved_smooth` | ASPHALT |
| Valhalla `paved` | ASPHALT |
| Valhalla `paved_rough` | ROUGH_PAVED |
| Valhalla `compacted` with use road/track/driveway/service_road/cycleway | GRAVEL |
| Valhalla `gravel` with use not path | GRAVEL |
| Valhalla `compacted`/`gravel` with use path/mountain_bike/footway/bridleway | TRAIL |
| Valhalla `dirt`, `path` | TRAIL (dirt on use=track can be GRAVEL; pick TRAIL, it is the safe pessimistic call) |
| Valhalla `impassable` or missing | UNKNOWN |
| GraphHopper / BRouter / Overpass raw tags | the OSM table above |

Caveat: Valhalla `paved` is the default for unset-surface roads, so it can hide unknowns. Consider reporting
`paved` with `road_class` residential/service as ASPHALT but flag low confidence. In the test, one `paved_rough/track`
and many `compacted/path` segments appeared, so the buckets are populated.

## G. Recommendation
1. **Primary: Valhalla `trace_attributes` on the FOSSGIS instance** (or a self-hosted container later with the same API).
   No key, 2 s for 546 points, edge indices map back to GPX points, enough categories via `surface` + `use`.
   Loses `smoothness` and `tracktype` detail, so GRAVEL vs TRAIL is a heuristic.
2. **Fallback: Overpass-based matcher** (raw tags, most accurate) when Valhalla fails or returns most edges as unmatched.
   Optional: GraphHopper `/match` with a server-side key once the project is clearly non-commercial and a key exists.
3. Downsample: keep one point per about 100-150 m (Douglas-Peucker, 5 m tolerance), always keep turns. 200 km then
   gives about 1500-2000 points, within `max_shape` 16000, and one request of about 150 KB with filtered attributes.
   Split into chunks of at most 500-1000 points with 5-10 points overlap if a request fails or times out; sleep at least
   1.1 s between requests (FOSSGIS 1 req/s). Use `filters.attributes` to cut the payload.
4. Latency estimate: 3-10 s for 80-200 km (about 2 s per 500 points measured, 2-4 chunks). Run in a background task and
   expose `surface_status` (pending/ok/failed) so the upload response and the elevation profile return immediately.
5. Failure handling: timeout 30 s per call, 2 retries with backoff on 5xx/429, then mark segments UNKNOWN. Never block or
   fail the elevation profile; cache the result per GPX hash on the server. Store a compact result: run-length
   `[start_dist_m, category]` list (5 categories), not per-point arrays, to fit the watch memory.
6. Interpolate Valhalla edges (`begin/end_shape_index`) back onto the original full-resolution points by cumulative distance.
7. Privacy: sending the route to a public service leaks it. Document this, and prefer self-hosted Valhalla if the service
   grows. Respect the 1 req/s limit and set a User-Agent with a contact address.

## Sources
- GraphHopper: https://docs.graphhopper.com/openapi/map-matching, https://www.graphhopper.com/pricing/
- Valhalla: https://valhalla.github.io/valhalla/api/map-matching/api-reference/, https://fossgis.de/arbeitsgruppen/osm-server/nutzungsbedingungen
- BRouter: https://github.com/abrensch/brouter
- Overpass: https://dev.overpass-api.de/overpass-doc/en/preface/commons.html
- Komoot: https://static.komoot.de/doc/external-api/v007/index.html
- OSM tags: https://wiki.openstreetmap.org/wiki/Key:surface, https://wiki.openstreetmap.org/wiki/Key:tracktype, https://wiki.openstreetmap.org/wiki/Key:smoothness
