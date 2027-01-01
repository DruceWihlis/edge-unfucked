# Findings

- Battery (Daylight): n84 had no "%" glyph; it was added to the n84 charset in `tools/mkfont.py` (also used by Route, unchanged there).
- The MEASURING note "now · forecast ~20 min" is 218 px wide in s22 and ran 20 px into the right safe margin; it is "now · ~20m to forecast" now.
- `Application.Storage.setValue` needs a cast (`as Application.Storage.ValueType`) for a Dictionary built in Monkey C, else a type-check warning.
- The simulator screenshots of `batt:off` and the default build are byte-identical to `docs/images/daylight.png`.
- A data field's first `onUpdate` can come before the first `compute()` (seen on the Edge 1050 at every opening). Whatever the
  layout or a shown value depends on must be read in `initialize()` (phone memory, battery level, clock).

## Road surface (server)
- Probe `server/tools/surface_probe.py tools/testdata/demo.gpx` against the public Valhalla (synthetic route, 2182 points ->
  373 after downsampling, 47.0 km, 1 request, 1.0 s):
  ```
  status: ok, time: 1.0 s
  string (53 bytes): s1;A1138T39A175G64A363U13A579U8T87U10A1204T548U10T461
  share: {'A': '74%', 'G': '1%', 'T': '24%', 'U': '1%'}
  ```
- Unpainted edges (gaps between Valhalla edges) become `U`; `U` runs shorter than 50 m are absorbed like any short run.
- Overpass matching: a single long way must not be rasterised over the whole grid (clamped to the track's cells).
- Routes stored before the feature cannot be computed later: the GPX is never stored (the 49-point `t` is too coarse).

## Screens v2 (Edge side)
- Monkey C: `Char.toNumber()` is the code point, not the digit value; digits are parsed with `ch.toNumber() - 48`. `String.find`
  on a one-letter string is the simple way to map the category letters.
- `dc.setClip` / `clearClip` works for the hatched "unknown" surface: fill dark, clip to the run, draw 3 px diagonal lines
  every 8 px, clear the clip (no pattern fill in the Dc).
- Gaps are measured on the ink with `tools/ink_rows.py` (threshold 60): the faint zone grid of the Heart sparkline (0x222222)
  does not count, so the sparkline's block is its box (232..322) while the visible line may stop short of it (data
  dependent): the ink gap above / below it can differ by the empty part of the box.
- Rule 11b (equal inner gaps 16 px) is kept when a numeral steps down: the block gets shorter (`RouteLayout.tops(surf, togoH)`,
  `DaylightView.finishK`), the gaps between blocks are shared again. Demo `route:0.47` already steps TO GO / TO CLIMB to n84
  ("24.0 km" does not fit 208 px in n108), so both columns are n84 there.
- Daylight sun times: the mockup columns x 24/136/248/360 push "LAST LIGHT" (l17, 89 px) to x 463, past the safe margin.
  Column widths are fixed (label or "00:00") and the free width is shared equally instead (x about 24 / 146 / 249 / 353).
- Route settings (showRiding / showDaylight) are gone; the Route app no longer has an on-device settings view. `routeProfile`
  remains a Garmin Connect setting.
- Several simulator screenshots in one shell loop must be waited for: the first run of a loop that hit the 120 s tool timeout
  left a stale screenshot (surface-end looked like surface-off) until it was taken again alone.

## Faster route delivery (research; built, see the result below)
Question: after pairing + GPX upload the route arrives only via a background temporal event (5 min rule). Can it be sooner?
- **Data fields may call `Communications.makeWebRequest` from the FOREGROUND.** SDK 9.3.0 docs: `Toybox.Communications` lists
  "Data Field" under app types and says "made available to foreground data fields with API 5.0.0"; `App_Types.html`: "Communications
  support in data field introduced in API level 5.0.0"; release notes v7.0.0: "Allow data fields to use the Communications module
  ... without having to use backgrounding". The manifest still needs the `Communications` permission (docs footnote: it also wants
  `Background`, which Route already has). Route's manifest says `minApiLevel="4.2.0"`: it must become `5.0.0` for foreground use
  (Edge 1050 is far above that). Forum (Dave Brillhart, discussion 427067): newer Edge/watch devices can do it "as often as
  desired in the foreground".
- Simulator experiment (scratch data field, `makeWebRequest` from `onUpdate`, built with minApiLevel 5.0.0 and 4.2.0): no
  exception, callback `code=200`, `phoneConnected=true`; the simulator does not enforce API levels, so it proves nothing about
  the phone proxy on the real Edge (needs one on-device test: look for code 200 vs -104/-1001 in the `EU` log line).
- Foreground has no 32 KB / 8 KB `Background.exit` limit and no 30 s service kill; the callback can write `Storage` directly.
- **Temporal event rule** (docs): "cannot be set to occur less than 5 minutes after the last temporal event occurred";
  a Moment in the past "triggers immediately"; the 5 min restriction is cleared at app start only "for watch-apps and widgets"
  (not data fields). `getLastTemporalEventTime()` returns null after the app was restarted, so the current code
  (`FetchSchedule.nextAllowed`) then registers `Moment(now)`; the forum bug report "registerForTemporalEvent pastMoment triggers
  5 minutes later" (data field, acknowledged by Garmin) says the platform may still wait until last+5 min. So the code schedules
  as early as the API allows; nothing is left to gain there. Today the first run (needed for the pairing code) spends the slot,
  after Done the next one is at (first run + 5 min): worst 5:00 after the code fetch, i.e. typically 3-4 min after Done,
  matching the observed ~5 min.
- `Background.requestApplicationWake`: shows a "launch app?" dialog; docs: only for widgets / device apps. No for data fields,
  and a dialog while riding is unacceptable.
- Phone push (Mobile SDK companion app + `registerForPhoneAppMessageEvent` / foreground message listener): works technically
  but needs a separate Android / iOS app in both stores; far too heavy for a GPX web upload. No.
- Server long poll (hold `GET /v1/routes` up to ~20 s): the background service is killed after 30 s, so one run could wait
  for an upload only if it happens in that window; no gain for the 5 min gap itself. Marginal, not worth it.
- Retry sooner on "not uploaded yet": impossible in the background (5 min), trivial in the foreground.

| Option | Typical / worst delay after upload | Edge 1050 data field | Cost / risk |
|---|---|---|---|
| Today (temporal only) | ~3-4 min / 5 min | yes | none |
| Foreground poll every 10-15 s while the setup screen waits (after Done, window of ~10 min, then back to temporal) | ~5-8 s / ~15-20 s | yes per docs, needs on-device check | minApiLevel 5.0.0; one BLE request per 10-15 s only while waiting (small battery); keep timer in view, stop on reply / leaving screen |
| Foreground for everything (also pairing code fetch) | pairing code appears in seconds, route as above | same | more rewrite; background could be dropped, simpler, no -104 5 min waste |
| Long poll in background | no real change | yes | server change, little value |
| requestApplicationWake / phone push | - | no / too heavy | - |

Recommendation (implemented): foreground polling during the wait (and ideally the first pairing fetch in the foreground too, so a failed
-104 request is retried in seconds instead of 5 min), temporal event stays as the slow background refresh. Verify first on the
real Edge that a foreground request from the field returns 200 while a ride is NOT recording and while it is.

Result in the simulator (local server, real Route build): the pairing code appears ~1 s after start (`fg-register` +
`fg-routes` 200); pairing seen within <=10 s of `POST /pair`; after the GPX upload the route arrived at the next foreground
poll, 6 s later (worst case 10 s + the round trip). Server stopped: `fg-fail code=0` every 30 s, back to 10 s once it was
back, no extra requests in flight. Foreground used memory: 72048 B idle without polling, peak 72488 B with polling (sampled
each second; total 127424 B), i.e. about +0.5 KB, plenty of headroom. The simulator does not enforce API levels or the phone
proxy, so on the real Edge still to check: code 200 for `fg-` requests, and that a request while a ride is recording works.
`Background.registerForTemporalEvent(Duration)` is now only called when no event is pending (the poll succeeds every 10 s and
must not push the pending event back).

## Surface missing on the Edge (race), 94 km route
- Cause confirmed by code: the Edge polled in the foreground only until the route was matched (`FgPoll.wanted`: matched ->
  false). The route arrived within seconds while the server still computed the surface (`pending`, no `s` in the reply);
  the stored routes are replaced by every later reply (so a later `s` does update the screen), but nothing asked again
  except the 5 min background run. Fix: the server marks such a route `"sp":1` (dropped when ok / failed / after 10 min,
  `Store.PENDING_TIMEOUT`); the Edge keeps polling every 10 s while the matched route has no `s` and `sp`==1
  (`FgPoll.surfaceWait`), then stops. `sp` is not sent for a route whose `s` was cut by the reply budget.
- Surface time with `surface_probe.py` on a contiguous synthetic 127.5 km track (6244 points -> 1032, 2 Valhalla chunks of
  800 points, 1.1 s spacing): 1.4 s, 396 byte string. A 94 km route is 2 chunks too: a few seconds when Valhalla answers.
  When Valhalla fails the Overpass fallback needs one query per 150 points at 1.1 s each: a track with teleports (stitched
  from unrelated files, 2800 km) took 283 s. So the pending window is short normally and long only on fallback; both are
  covered by the poll.

## Climbs on real GPX (server detector, 2026-12-17)
`gpxprofile.find_climbs` on the same 20 m resample + 100 m smoothing as the profile; rule in `server/README.md` (Climbs)
(gain >= 80 m, length >= 500 m, avg >= 3 %, dip max(10 m, 10 % of gain so far)). `c` string length cap 500 chars.

| Route | Length | Climb | Start km | Len km | Gain m | Avg % | Max % | `c` length |
|---|---|---|---|---|---|---|---|---|
| komoot-06_planned (real) | 46.9 km | 1 | 3.4 | 3.54 | 141 | 4.0 | 10 | 71 (both) |
| | | 2 | 11.9 | 9.06 | 465 | 5.1 | 16 | |
| tools/testdata/demo.gpx | 47.0 km | 1 | 3.8 | 2.58 | 111 | 4.3 | 8 | 85 |
| | | 2 | 19.3 | 8.76 | 402 | 4.6 | 8 | |
| | | 3 | 35.9 | 2.78 | 117 | 4.2 | 7 | |
| tools/testdata/synthetic_40km.gpx | 40.0 km | 1 | 5.6 | 6.68 | 235 | 3.5 | 10 | 40 |
| flat_20km, single_climb_25km (0.8 % slope) | | none | | | | | | 6 (`c1;50;`) |

- End trim (2026-12-17, `CLIMB_TRIM_M = 200`, `CLIMB_TRIM_PCT = 2.0`): before it demo.gpx was one 9.86 km, 408 m, 4.1 % climb at 18.3 km;
  now the gentle lead-in is cut (start 19.3 km, avg 4.6 %) and two more real climbs (3.8 km and 35.9 km) that were under the 3 % avg while glued to
  a gentle approach or plateau now pass the keep rule. synthetic_40km: 7.66 km / 3.2 % -> 6.68 km / 3.5 %. komoot-06 barely changes (starts 100 m later).
  The start lands ~100-150 m before the true ramp (the window already rises 4 m once ~60 m of the ramp are inside it).
- A git stash by a worker in the shared tree briefly swallowed another session's uncommitted work; do not use `git stash` here.
- Typical `c` is 50-80 chars, far below the 500 cap; the cap only matters for routes with ~10+ climbs.
- Climb 2 of the real route is one 9 km, 465 m block: the profile has a ~15 m dip at 16 km (373 -> 358 m) and a plateau at
  19-20 km, both absorbed because the tolerance grows to 10 % of the gain so far (~30 m by then). Per the rule, but for a
  rider it is a long "climb" with a saddle inside; worth a look on the device before retuning anything.
- `fit_routes` now sheds `c` of older routes before `s` (a route costs ~75 chars more in the reply); the existing `s`
  budget tests strip `c` from their fixtures because they are about `s`.

## Edge: RouteClimbs (monkeyc)
- A `static function parse` cannot touch `private var` members of the object it builds (error "private symbol will not be found"); fields are public
  with a `_` prefix, like `Surface` (which uses public vars). The 64-char alphabet is decoded by `RouteTrack.b64`.
- `RouteClimbs` keeps parallel Number arrays + one flat bins array with offsets; `done(d)` counts climbs with end <= d; `gainLeft` returns a rounded Number.

## Climbs screens (phase 2)
- **Call depth.** `drawText` from `onUpdate -> drawScreen -> drawClimbs -> drawList -> drawRow -> Gfx.value -> Gfx.text` died with
  "Stack Overflow Error" in the simulator (one call shallower it worked). The list rows draw their cells with two `Gfx.text` calls in
  `drawRow` instead of `Gfx.value`, and `drawGrade` is called from `drawClimbs`, not from `drawClimb`. Keep draw call chains of the
  Route field short (API call at depth 8 works, 9 fails).
- The strip code of SURFACE is shared with GRADE (`Gfx.stripPiece`; `Gfx.surfaceRect` takes a plain RGB colour above 4).
- n36 got a "." (the list rows); only n36's .fnt / .png changed when regenerating fonts. The tab font l19 is loaded only while a climbs
  screen shows and freed on return to Route.
- **Memory** (simulator, demo build, used of 127424 B, sampled in `onUpdate`): before phase 2 on the Route screen 83.4 KB; after,
  plain Route screen 93.5 KB (+10 KB, program code), on a climb 95.8 KB, list 95.7 KB (peak, +12.3 KB; includes the l19 font and the
  ClimbsView object, both freed on return to Route).

## Daylight v3 (speed bar, finish next to the riding time, battery bar)
- The spec said the n60 font exists, but `n60.fnt` is the Heart zone-name text font (letters, no digits: digits drew as empty boxes).
  The digit font of that size is `t60` (`NUM`, tracking -1); Daylight uses `t60` (n52 only as the step-down for very long rides,
  loaded lazily). n88, n72 and u44 are gone from the Daylight `fonts.xml`.
- The flag of EST. FINISH (`Gfx.iconLabel`) sticks 4 px above the label cap top, so the riding block starts 4 px lower than its
  label when there is a course (`FLAG_UP`); without a course the block is 4 px shorter, so the gaps stay equal in both states.
- The "%" and digits of the BATTERY label overshoot the cap line by 1 px; the row is drawn 1 px lower to get equal gaps.
- The block heights are measured with `tools/ink_rows.py` (speed 133, riding 137 with the flag, daylight 127, battery 46).
- The bolt (14 x 22) is `Gfx.bolt`, drawn from base-17 so it adds at most 1 px above the label ink.

## Daylight switchable blocks and full screen
- `make test` compiles only the Route jungle: a compile error in Heart / Daylight screen code shows up only in `make daylight`.
- The full-screen layout is the v0.3.0 screen (`DaylightFull`), moved 4 px down: a now / finish tick near 12:00 reached y 42,
  11 px under the Off route label (rule 25 wants 14). The arc itself (top y 52) was never in the way.
- Its fonts (n120, n40, l17) live only while it shows; the block fonts (t60) are released then, and back again.

## Off route warning curtain (2026-12-21)
- Drawn directly (no BufferedBitmap): per band `setClip` + pen 6 `drawLine` for only the lines that cross it; lines overshoot the
  band by 8 px so their caps stay outside the clip. Per update: 31 bands (bands dimmer than 0x0c are skipped), 699 `drawLine`
  calls, only while off route. Update time was not measured on the device.
- Pen width on a 45° line is wider than the canvas model: pen 7 gave 13 px yellow + 9 px black per 22 px row on the Edge (and the
  simulator, identical). Pen 6 gives 11 + 11, equal stripes.
- `tools/sim_shot.sh` used to crop at y 35, one pixel low (lost device row 0, added a black row at the bottom); the default is
  now y 34. Screenshots taken before 2026-12-22 can be 1 px off against newer ones.
- Garmin's pause frame on the Edge 1050 (screenshots 2026-12-21): 12 px wide, at x / y 2..13 from every edge (bottom 786..797),
  colour 0xffba00; while paused Garmin also dims the whole field to about half brightness (the curtain stays, dimmer).

## Out and home on the same road: the place jumped to the end
- Seen on a ride: about 50 m beside the course on the first km of a route that comes home on the same road, Route showed the route and
  its climbs as done. Within 100 m we trust `distanceToDestination`; the likely cause is that the Edge measured it from the way home.
- `RouteMatch.keepPlace` compares it with the last place + km ridden since. Unreachable (more than 1.5 km off), the rider still
  near the track there, and our place closer to the odometer: ours is kept. A shortcut or a turn for home leaves the track and the
  Edge is believed again after about 0.5-1.5 km. Log: `JUMP ignored dtd=..` / `JUMP over dtd=..`.
- Limits: needs the route's track and a position. Heart and Daylight have no route data, so the EST. FINISH of Daylight can still jump.

## Garmin's hourly precipitation chance is not usable
- Measured 26 Dec 2026 on an Edge 1050: `Weather.getHourlyForecast()[i].precipitationChance` was 85-95 % on a sunny, dry day
  while the icons of the same forecast showed no rain, and 0 % for the next day. The fields do not read it any more: rain comes
  from Open-Meteo, the fallback maps `condition` to nominal strengths (`Rain.nominal`).
- Memory with the rain data (simulator, Route, of 127424 B): about +10.6 KB on the waiting screen of a release build
  (92.6 -> 103.2 KB); demo climbs list 109.1 -> 118.5 KB. The reply parse adds a few KB for a moment. Little room is left on
  Route: measure before adding to it.

## After a restart of the Edge in mid ride the profile was gone
- Seen on 26 Dec 2026: the Edge restarted by itself, Route showed "Tap to add elevation & surface" and got everything back within seconds
  after a tap. That line means "not paired, the 1 h window is over": what we had stored was gone (likely not written before the crash),
  and without a pairing nobody is asked until the rider taps.
- Now the Android app on the phone is looked for by itself while a course without a match is on (`FgPoll.appOnly`): every 10 s
  (30 s after a failure). The server is still only asked by the old rules.
- The readings of the phone battery are stored like those of the Edge (`pbat`), so the forecast goes on after a restart of under 10 min.

## Surface was wrong on every route (fixed 26 Dec 2026)
- Valhalla `trace_attributes`: `edge.begin_shape_index` / `end_shape_index` count the points of Valhalla's own path geometry, not the
  points we send (a real ride: 489 points sent, indices up to 3429). Reading them as ours stretched the surface of about the first
  seventh of the route over all of it: 100 % asphalt over 7 km of dirt. The made-up answers of the tests had matching indices.
- Ties between our points and edges come from `matched_points` (one per point sent: `edge_index`, `distance_along_edge`).
  `surface.match_points`, `Surface.matchPoints`.
- The guess from the handoff (no `surface` tag, so `paved`) was not the cause: that dirt is tagged `highway=track surface=ground`.
  Small untagged roads still come out as asphalt.
- The phone drops strings made before the fix (`sv` in the stored route); share the route again.

## The restart of 26 Dec 2026: cause unknown
- The Edge event log has a power-on at 17:09:20 with no power-off before it, and `GARMIN/Debug/dump/ramdumpC2.zip` was written then
  (encrypted by Garmin, unreadable for us). Where to look after a restart: `Debug/EventLogs/`, `Debug/dump/`.
- No `CIQ_LOG` entry for any field since 12 Dec. Our Route log has its last line at 17:09:10, ordinary. Neither shows that a field
  did it, neither rules it out.

## Out of memory on a long route (fixed 27 Dec 2026)
- `CIQ_LOG.YML`: Out Of Memory in Route on a tap to the climbs tab. Device logs keep the old app name (`EdgePretty-Route.*`).
- The limit is 127424 B. Before: 114.5 KB with no route loaded; after: 102 KB, ~116 KB with a 400 km route on the climbs screens.
- Peaks were temporary copies: all characters of the profile string as one array, and a second copy of every stored route.
- Cost of code is the largest part: parts a field does not use are cut by annotation (`hr`, `sun`, `testOnly`) and by folder
  (`app/daylight`); `-O 3z`.
- A demo build carries the ride simulation on top (~8 KB): measure memory on a normal build with a route injected.
- Also fixed: at home, off the course, a shorter stored route was taken for the selected one (now rejected by the Edge's distance to go).

## Bluetooth between the phone and Garmin devices (1 Jan 2027)
- Is the phone's heart rate sensor on air and does it send? Subscribe from a PC (`bleak`); the app shows the PC as a listener.
- Does the Edge add sensors at all? Make the PC a strap (`bless`). It renames the PC's Bluetooth adapter: `bluetoothctl reset-alias` after.
- Which packets reach the phone: developer option "Bluetooth HCI snoop log", restart Bluetooth, then `adb bugreport`
  (`FS/data/misc/bluetooth/logs/btsnoop_hci.log`). It holds all Bluetooth traffic: delete it after.
- Adding the phone as a sensor to an Edge that knows it as its phone can fail for hours
  ([what was tried](research/watch-heart-rate.md#troubleshooting-2027-01-01-pairing-failed-when-adding-the-sensor-again)).
- Removing the phone from an Edge keeps the Edge's settings and profiles.
