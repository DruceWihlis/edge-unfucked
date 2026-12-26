# Handoff: next session at the computer (written 26 Dec 2026)

Temporary. Delete this file when everything here is done or has moved to [roadmap.md](roadmap.md).

Branch: `feature/phone-app` (pushed, not merged, `main` untouched). All unit tests pass and all three fields build; the screens were
looked at **only in the simulator**. Nothing below "New since the ride" has run on a real Edge or phone.

## 1. First: the Edge on the cable
The Edge restarted by itself on the ride of 26 Dec 2026. Then Route lost the elevation and surface until a tap on "Tap to add elevation &
surface", and Daylight lost the battery forecast and the phone row.

1. Copy off the Edge before installing anything (an install or a new crash can change the logs): `GARMIN/Apps/LOGS/` (all of it,
   `CIQ_LOG.*` and our own logs), the screenshots of the ride, the activity / course file of "26.12.2026".
   Put them **outside the repository**: they hold positions. Never commit them.
2. In `CIQ_LOG`: is there a crash of one of our fields at the time of the restart, which one, which error, which line? Compare with the
   version that was installed on that ride (ask the rider, line numbers belong to that build).
   First suspects, none proven: memory of Route (about 120 KB of 127.4 KB on the climbs list in the simulator), call depth
   ([findings.md](findings.md)). No entry of ours at that time = most likely Garmin's own restart: say so, do not guess.
3. Look at the rider's screenshots from after the restart: which state did each field show?

## 2. Bug: gravel shown as asphalt (not fixed)
Over 1 km on the descent after the climb was gravel or trail, the screen said asphalt; the route says 99 % asphalt.

- Likely cause (not proven): the road has no `surface` tag in OpenStreetMap, Valhalla then answers `paved` and we show that as a fact.
  Our Overpass fallback makes the same assumption (`osm_category`). The other possibility: matched to a parallel road.
- Check: `python3 server/tools/surface_probe.py ride.gpx <from km> <to km>`. It lists every road with what Valhalla says and its raw OSM tags;
  `ASSUMED` = no surface tag. It needs the internet, so it could not be run on the real track yet (tested with made-up answers only).
- Planned fix: also ask for the raw tags, never show an assumed surface of a small road (track, path, service, unclassified) as asphalt.
  The same change in `server/surface.py` and `android/.../Surface.java` (ports of each other, a golden test compares them), with tests.
- The second source exists already (Valhalla, then Overpass), but only for no answer, not for a doubtful one.

## 3. New since the ride: check on the real Edge
Build and install at home: `make sideload-all` (own developer key), the app with `tools/build_apk.sh`. **Delete no data on the Edge first**: the
point is to see an update over the old version.

| What | Where to look |
|---|---|
| After a restart the profile and surface come back without a tap | restart the Edge with a course on; `FgPoll.appOnly` |
| Phone battery forecast goes on after a restart of under 10 min | Daylight, storage key `pbat`. If a crash wipes our storage this cannot help |
| RAIN screen: live Open-Meteo answer, tap on the weather and on the RAIN row, BACK | never run live |
| OFF ROUTE in the ROUTE tab, on Heart and Daylight in the first label line | also with the timer paused: Garmin's frame is at y 2..13, our screens start at y 27 |
| Triangles on Daylight readable while riding? | 15 x 10 px |
| Rain hatching over the profile: colours, speed of drawing | Route |
| Climb screen: opens and closes by itself, GRADE % and SURFACE with flags, tick for done climbs | Route |
| Heart asks for new permissions (Positioning, Communications) | after the update |
| Free memory of Route | climbs list is the tightest |

## 4. Decisions of the rider (stay valid)
Rules are in [design-principles.md](design-principles.md). The short form: cyan = finish, white flag = top of a climb, pink = the worst (heavy
rain, brutal climb, phone dies), average speed grey, rain light blue / blue / pink, no humidity anywhere, no rain in the status row,
grade in percent, the same row geometry for DAYLIGHT, RAIN, EDGE and PHONE. New looks: first a picture with variants and a
recommendation, the rider picks, then code.

## 5. After that
- README: pictures of the real ride, Garmin's screens next to ours (the rider has both from the same piece of road). Check that no private place is
  recognisable before publishing.
- Phone signal (5G / 4G / H / none, strength) next to the phone battery: check the Android permissions first.
- Varia test field: `make sideload-varia`, [varia-test.md](varia-test.md).
- `docs/features.md` is still the old version: update at the release.
- Old branches `feature/daylight-ticks`, `feature/phone-battery`, `research/phone-battery` are still on GitHub: delete them if they are merged
  (rule in CONTRIBUTING.md); the cloud session had no right to.

Screens in the simulator: `make demo-daylight DEMO=rain:phone-tight`, then `bash tools/sim_shot.sh bin/EdgeUnfuckedDemo-Daylight.prg out.png 13`.
All scenarios are listed at the top of `app/core/DemoRide.mc`.
