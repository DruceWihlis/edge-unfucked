# Handoff: next session at the computer (written 26 Dec 2026)

Temporary. Delete this file when everything here is done or has moved to [roadmap.md](roadmap.md).

Branch: `feature/phone-app` (pushed, not merged, `main` untouched). All unit tests pass and all three fields build; the screens were
looked at **only in the simulator**. Nothing below "New since the ride" has run on a real Edge or phone.

## 1-2. Done: the restart and the surface bug
See [findings.md](findings.md). Ride files are copied to a folder outside the repository. Still open: the server on Railway runs the old
matching until it is deployed; after installing, share the route again.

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
