# Research: own ClimbPro screen (climb list)

Status: research only, nothing built. Question: a screen with the climbs of the loaded route, shown nicely, for road, gravel and MTB.
Sources are linked inline; "tested" means I ran it here, "untested" means it needs the real Edge 1050.

## 1. Climb detection

### What the others do

| | Minimum | Categories | Source |
|---|---|---|---|
| Garmin ClimbPro | length >= 500 m, avg grade >= 3 %, climb score >= threshold | score = length (m) x grade (%). Cat 4 > 8000, Cat 3 > 16000, Cat 2 > 32000, Cat 1 > 64000, HC > 80000, "uncategorized" > 1500. Setting "sensitivity": All >= 1500, Medium-Large >= 3500 (default), Large only >= 8000 | [Garmin manual: Climb Categories](https://www8.garmin.com/manuals/webhelp/GUID-0083D0A0-EA6E-41F0-8207-3F1498875E61/EN-US/GUID-913F9C1F-7348-4BEB-8382-6699DB1E3DE3.html), [Understanding ClimbPro on the Edge (Garmin forum PDF)](https://forums.garmin.com/cfs-file/__key/communityserver-discussions-components-files/403/Understanding-ClimbPro-on-the-Edge-V1.7.pdf) (older build: Cat 1 > 48000, HC > 64000) |
| Karoo "Climber" | length >= 400 m, avg grade >= 3 %; higher thresholds for Medium / Large (values not published) | Small / Medium / Large (sensitivity setting) | [Hammerhead support](https://support.hammerhead.io/hc/en-us/articles/4402644758043-Karoo-1-CLIMBER) (as quoted by a search; the page itself returned 403 to me), [DC Rainmaker 2022](https://dcrainmaker.com/2022/03/climing-comparison-hammerhead.html) |
| Wahoo Summit (routed) | 500 m at 3 % (older article); Wahoo support now says "below 3 % or shorter than 250 m is not a climb". Summit Freeride (no route): 400 m at 3 % or 250 m at 7 % | small / medium / large by length and grade; setting All / Medium+Large / Large only | [Wahoo support](https://support.wahoofitness.com/hc/en-us/articles/8342425823250), [the5krunner](https://the5krunner.com/2022/10/31/wahoo-summit-segments/), [DC Rainmaker Freeride](https://dcrainmaker.com/2023/04/announces-freeride-thoughts.html). The sources disagree, treat the numbers as approximate |
| Strava | segment is a climb when length x grade > 8000 | Cat 4 > 8000, 3 > 16000, 2 > 32000, 1 > 64000, HC > 80000, "similar to UCI, modified" | [Strava help](https://support.strava.com/hc/en-us/articles/216917057-Climb-Categorization) |

Joining across dips: Garmin has no dip rule; as long as the whole stretch keeps avg >= 3 % it is one climb (their FAQ: Mount Hamilton with two
significant descents is one climb at 4 %). Their own counter-example: 5 km at 6 % followed by 15 km at 1.5 % is NOT a climb, the algorithm
reports a shorter one and the summit is not guaranteed to be included. DC Rainmaker: Garmin "groups" multi-part climbs as one, Karoo "often
splits" them, and Karoo's gradient data has spikes and its "to top" ignores mid-climb descents (same source). Garmin also does not
document its elevation source ("Most course planning sites use DEM data", from the PDF above): noisy elevation is the main quality risk for everyone.

### Key insight: "score" is just gain

length (m) x grade (%) = length x 100 x gain / length = **100 x gain (m)**. So the Strava / Garmin categories are pure ascent tiers:
Cat 4 = 80 m, Cat 3 = 160 m, Cat 2 = 320 m, Cat 1 = 640 m, HC = 800 m. Garmin's sensitivity levels are 15 m / 35 m / 80 m of gain. The
only thing length and grade add is the floor (500 m, 3 %). "About 100 m baseline" is therefore essentially Cat 4.

### Proposed universal rule (server, same smoothed elevation as the profile)

1. Work on the existing 20 m resample, 100 m smoothed elevation `ys` (`gpxprofile.resample` + `smooth`), so climbs and the profile agree.
2. Segment by peak / valley with a **relative dip tolerance** instead of a fixed one: a climb continues while the elevation stays within
   `max(10 m, 10 % of the gain so far)` below its running top; a deeper drop ends it, and the next climb starts at that valley. Then trim the
   start to the last local minimum and the end to the top. (Fixed tolerance is fragile: see the test below.)
3. Keep a climb when **gain >= 80 m AND length >= 500 m AND avg grade >= 3 %** (= Cat 4 equivalent, matches Garmin "Only large" and Strava's lowest category).
4. Per climb: start, length, gain, avg grade, max grade over ~100 m (from the smoothed data), grade profile in bins (section 2).

Quick prototype (tested here, not committed; scratch script, server `gpxprofile` functions, 20 m / 100 m smoothing) on the real planned Komoot
route in `data/routes/` (46.9 km, about 800 m ascent): fixed dip 10 m gives climbs at 3.3 km (3.7 km, +142 m, 3.9 %, max 10 %), 11.8 km
(4.4 km, +322 m, 7.3 %, max 16 %), 16.9 km (4.0 km, +166 m, 4.1 %); fixed dip 20 m merges the second one with the lead-in into
5.8 km, +329 m, 5.6 %. Same gain, different start and grade: the dip rule changes what the rider sees as "the climb". On the synthetic
40 km track dip 10 m finds one climb (5.3 km, +161 m), dip 20 m none (it is a gentle 3.1 % ramp). Conclusion: the dip rule needs a ride-based
check (a few real GPX files with known climbs) before it is frozen; start with 10 m + 10 % and tune.

Gravel / MTB: the 3 % / 500 m floors are road-minded; many MTB climbs are 300-400 m at 10-15 % (gain 40-60 m) and would not show at 80 m.
Options: (a) one rule, 80 m (simple, but MTB lists stay short); (b) the server computes at a low gain floor (40 m) and tags each climb, the
Edge filters by a setting "Climbs: all / medium / big" (the three-level sensitivity is the industry standard anyway, see table). I recommend
(b) later and (a) for v1: one rule, no setting.

### Categories: show them or not?

Recommendation: **do not show Cat 4..HC names.** Reasons: they are gain tiers in disguise (80 / 160 / 320 / 640 / 800 m), invented for
road racing where most riders know them from the Tour; on gravel and MTB nearly everything is "Cat 4 or below" and the label says
nothing; Garmin and Strava even disagree on the HC / Cat 1 limits across versions. What carries the information better and is universal:
the **grade colour** we already own (green..pink, features.md) plus the numbers (km, +m, avg %). If a "size" cue is wanted, use three
tiers by gain only (small < 150 m, medium 150-400 m, big > 400 m) as bar width or a 1-3 dot mark, no names; it matches Garmin / Karoo /
Wahoo's own three levels. Decision for the owner (open question 1).

## 2. Architecture

### Server
Compute in `gpxprofile.build` next to `elevation_shape`, store in the route like `e` / `t` (needs the GPX, so only for newly uploaded routes;
old routes show no climbs, same as `s` earlier; the GPX is never stored). Reply key `c` per route:

```
c1;<unit>;<n>;<climb>;<climb>;...        climb = start(2) len(2) gain(2) maxgrade(1) bins(N)
```
Base-64 alphabet already used by `p` / `e` / `t` (`gpxprofile.ALPHABET`): start and length in `<unit>` metres (50 m, 2 chars = up to 204 km; the
header unit becomes 100 for longer routes), gain in whole metres (2 chars, 0..4095), max grade 1 char (0..63 %), then the grade profile: N bins
of equal length, one char each (grade + 8 clamped to -8..55 %, so short descents inside a climb stay visible). N = clamp(length / 250 m, 6, 40).
Avg grade is derived (gain / len), so not sent.

Bytes: 7 header chars + N + 1 separator. 4 km climb: N = 16 -> 24 B. 200 km route with 15 climbs of 4.5 km average: about 26 B each = 390 B + 8 B header,
about 400 B. 30 climbs (a very hilly 200 km) about 800 B: cap `c` at ~500 B and drop the smallest climbs first (same idea as `s` <= 400 B).
Estimate only (not generated); the encoder is a day of work, the numbers are easy to confirm then.

### Is the 4500 byte budget still binding?
- `Background.exit` (the 5 min temporal run, still the refresh path and the fallback) is limited to about 8 KB including serialization overhead:
  `docs/platform-notes.md`, `server/main.py` `MAX_RESPONSE`. Yes, still binding for that path as long as it fetches `/v1/routes`.
- Foreground requests (`docs/findings.md`, "Faster route delivery") have no `Background.exit` limit, but they can fail with `-402
  NETWORK_RESPONSE_TOO_LARGE` or `-403 NETWORK_RESPONSE_OUT_OF_MEMORY` (listed in the SDK `Communications` docs; the size is not documented), and a
  parsed reply costs about 1.5 x its wire size in heap (6.5 KB for 4.4 KB, platform-notes). Measured foreground use: 72 KB used of 127 KB, so
  there is room, but nothing is measured above 4.5 KB. And the background run would break first.
- Budget today for one long route: `p` <= 2000, `e` about 245, `t` about 210, `s` <= 400, QR about 250, names / ids about 100 = about 3.2 KB. `c` of 400-500 B
  fits next to it for ONE route, not for four. Because the Edge matches a course against any stored route (not only the newest), `c` should be
  kept on the matched route: shed order in `fit_routes` = `c` of old routes, then `s` of old routes, then old routes. If that is too tight:
  phase 2 = a separate `GET /v1/routes/{id}/climbs` fetched in the foreground only for the matched route (no shared budget, still the same token,
  so one pairing). Recommend inline `c` first, endpoint only if real routes do not fit.

### Which Edge app
- One Connect IQ data field app = one data field: the manifest has one entry point (`type="datafield"`, one `getInitialView`); a forum thread
  ([multiple SimpleDataFields in one app](https://forums.garmin.com/developer/connect-iq/f/discussion/221086/way-to-create-multiple-simpledatafield-s-in-same-app))
  says the SDK does not support more than one and is unanswered; workarounds are "all in one" fields that switch content themselves. I found nothing in
  the SDK 9.3.0 docs that allows two fields per app.
- `Application.Storage` belongs to one app ("only available to the application", SDK docs, Persisting Data); no cross-app storage. So a separate "Climbs" app
  would have its own token and its own pairing: the rider would scan a second QR, which breaks the one-QR rule. A server-side link between two apps
  would still need some pairing step on the second app. No.
- The same Route field can be put on two data pages, but both instances share the app's Storage and settings, and an instance cannot learn which page
  it is on, so "page 1 = profile, page 2 = climbs" cannot be configured per instance.

Options for the Route app: (a) tap toggles Profile / Climbs (mode in Storage); (b) auto-switch to the climb view when a climb is near and back after it;
(c) separate app (rejected above). **Recommend (a) + (b)**: auto-switch like ClimbPro does (to the climb view ~300 m before the start, back ~200 m after
the top, with a tap overriding until the next climb), plus a tap flip for the rider who wants the list now. Without climbs data (`c` missing) nothing
changes, the screen stays as today. Note the matched-route tap is free today (only Skip / Done / the unmatched profile area handle taps,
rule 32): add one more handled area then.

## 3. Scrolling on the Edge

- SDK 9.3.0, `Core_Topics/Input_Handling`: "A watch face can only know if it has been pressed and data fields can only know if they have been tapped."
  Garmin's data field UX guidance (as quoted from developer.garmin.com by a search) says the same: only `onTap()` is supported, "triggered when the
  user touches a point inside the data field when it is active". Our own note (`docs/platform-notes.md`) matches.
- Contradiction inside the SDK reference: `InputDelegate.onSwipe`, `onDrag` (API 3.3.0), `onFlick` (3.3.0) list "Data Field" among their app types
  and list the Edge 1050. On the Edge, horizontal swipes also switch data pages (the system keeps those; the pause frame / page indicator are drawn
  over the field, platform-notes). I found no forum report of `onDrag` or `onSwipe` working in an Edge data field. **Untested, do not depend on it.**
  A cheap experiment: log `onSwipe` / `onDrag` / `onFlick` in a scratch field on the real Edge, vertical drag on a full-screen field. If it works it is a bonus, not the design.
- Design on taps only. Options:
  1. **Tap zones**: tap bottom half = next page, top half = previous page, or a visible "next 4 climbs" button. Visible labels needed (the owner's rule: never
     rely on an unlabelled tap area).
  2. **Auto-follow**: the list is always anchored on the current / next climb; done climbs collapse into one grey line ("3 done"), so no scrolling is needed in normal riding.
  3. **Compact overview**: all climbs on one strip (the whole route profile with climbs coloured by grade, the rider dot), the way Garmin's elevation page
     shows the "macro" view; 15 climbs fit as marks on 400 px. No scrolling.
  Recommend 3 + 2 + 1: overview strip at the top (everything at a glance), the next 3-4 climbs as rows below, a tap on the rows pages through the rest,
  a tap on a row opens that climb's profile (this is how Garmin's list works too, "touch one of the entries", PDF above). On 480 x 800 with rows of 96 px about 4
  rows fit under the strip and the detail block.

## 4. What riders like in the existing screens

Evidence is thin and mostly one review; I found no systematic user study. DC Rainmaker's
[climb comparison](https://dcrainmaker.com/2022/03/climing-comparison-hammerhead.html) and the Garmin forum PDF give:
- Karoo is called the most visually appealing: the whole climb in 500 m coloured sections with the rider position, a scrolling ticker of 100 m gradient chunks,
  distance and elevation to the top; a list of upcoming climbs (distance to start, avg grade, length), tap to expand. Complaints: noisy / spiky gradient,
  "to top" that ignores mid-climb descents (smooth the data, count remaining ascent honestly: our server profile already smooths at 100 m).
- Garmin ClimbPro: list of climbs with distance from the start, length, avg grade; on approach it switches page and gives an overview of the whole climb, "Go!" at the
  start, then a zoomed profile with ascent / distance remaining and the distance to the next climb on the top bar; grade colours by zone; a plain "elevation page"
  with the climbs marked. Complaints: it covers navigation prompts, short steep climbs are hidden (500 m minimum), ClimbPro 1030 Plus grade lag of 10-15 s.
- Wahoo Summit: climbs screen with a list toggle (completed, current, upcoming); live page with time on climb and vertical metres to go; praised for simplicity.
- Common to all: current climb = remaining distance and remaining gain as the two biggest numbers (our TO GO / TO CLIMB language fits), grade-coloured climb profile
  with the rider, next climb distance, list with done / current / next. Which also matches our design principles (black background, colour only when it means something).

Rows in a list therefore: distance to the start (or a check mark / grey if done), length, +gain, avg %, a tiny grade-coloured bar. Current climb highlighted, done climbs grey.

## Recommendation

1. Server: climb detection on the existing smoothed profile, rule "gain >= 80 m, length >= 500 m, avg >= 3 %, relative dip tolerance", `c1` string, <= 500 B, shed first.
2. Edge: inside the Route field, a Climbs mode (strip + current climb + next climbs), tap flip plus auto-switch near a climb. No second app (it cannot share the pairing).
3. No Cat 4..HC names. Grade colours + numbers; optional 3 size tiers by gain only.
4. Scrolling by tap zones, auto-follow and an overview strip; treat swipe / drag as an experiment only.

## Open questions
1. Show a size / category cue at all, and where do MTB / gravel riders want the gain floor (80 m vs 40 m with a setting)?
2. Dip rule values (10 m + 10 %): tune on a few real rides / GPX (planned vs ridden elevation differ); the Edge's own altimetry is not used.
3. On the real Edge: do `onSwipe` / `onDrag` reach a full-screen data field? Is a tap on a matched Route page free for us (no Garmin action)?
4. Is the Route screen's profile + surface + TO GO / TO CLIMB too dense to share, i.e. is auto-switching the whole screen acceptable while riding (like ClimbPro)?
5. Real reply size with `c` on a 200 km route (foreground reply above 4.5 KB: `-402` / `-403`?); only needed if the inline version does not fit.
6. Old routes have no `c` (GPX is not kept): ask the rider to re-upload, or accept.

## Rough complexity
- Server: detection + encoder + decoder + tests with real GPX: about 1 day. Budget / shed order in `fit_routes`: a few hours.
- Edge: `RouteClimbs.mc` (parse, query: current / next, remaining distance and gain) + unit tests: about 1 day. View (strip, detail block, list, rows, paging, tap areas, auto-switch,
  layout rules + `ink_rows` checks, demo mode): 2-3 days. Mockups first (HTML), screenshots and docs: half a day.
- Risk: elevation quality (spikes), the dip rule, on-device taps. Total: about one working week, the server half is cheap.
