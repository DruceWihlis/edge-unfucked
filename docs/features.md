# Field guide

What every number, colour and arrow means.

[Bottom row](#bottom-row-all-three-screens) · [Route](#route) · [Heart](#heart) · [Day & ride](#day--ride)

## Bottom row (all three screens)

| What | Meaning |
|---|---|
| **14:24** | Clock, always 24 h. |
| Weather icon, **12°** | Now, from the forecast your phone syncs to the Edge. |
| **8-15°** | Today's low and high. |
| Arrow + **28** | Wind, km/h. See below. |
| Drop + **40%** | Chance of rain: the highest in the next 3 hours. |

### The wind arrow

<img src="images/wind-arrows.png" width="720" alt="The wind arrow in seven situations">

Up is where you are heading; the arrow points where the wind **blows to**. Down = headwind, up = tailwind.

| Colour | Means |
|---|---|
| <img src="images/swatches/red.png" width="48" height="20" alt=""> **Red** | 8+ km/h of it straight against you |
| <img src="images/swatches/green.png" width="48" height="20" alt=""> **Green** | 8+ km/h of it pushing you |
| <img src="images/swatches/white.png" width="48" height="20" alt=""> **White** | anything less, including a strong crosswind |

The colour counts only the part of the wind along your direction, and stays until that part drops below 6 km/h, so it
does not blink. A ring instead of an arrow: no heading yet (you have not moved). It is a forecast, not a sensor.

## Route

<img src="images/route.png" height="400" alt="Route screen">

Whenever you are off the course (also on the way to the route start) all three screens turn brown, with a yellow <img src="images/swatches/yellow.png" width="24" height="10" alt=""> **OFF ROUTE** label at the top and thin yellow lines at the top and bottom edge (the lines go away while the ride is paused, when Garmin draws its own frame). While the Route field waits for the server (pairing, your GPX) it checks every ~10 s by itself, so a freshly uploaded route should arrive within seconds (not yet verified on a real Edge; Garmin's background check, once every 5 minutes, is the fallback). The checklist says "waiting" / "checking".

**Settings** (stuck with an old route? Cannot reach the QR because a route is matched?): on the Edge, Connect IQ Data Fields >
Unf\*cked: Route > **Settings**. **Reset Unf\*cked route data** deletes the stored routes, pairing info and setup
acknowledgements on the Edge (the device token stays, the server still knows the Edge), drops the current match and asks the
server at once for a fresh code and the current route list. Uploading the same GPX again on the site is enough to refresh a
matched route: the newest copy with the same name and length supplies all its data (profile, elevation, surface, climbs).

**Profile colours** (the ridden part is grey, the dashed line is you):

| <img src="images/swatches/grade-green.png" width="48" height="20" alt=""><br>Green | <img src="images/swatches/grade-lime.png" width="48" height="20" alt=""><br>Lime | <img src="images/swatches/grade-yellow.png" width="48" height="20" alt=""><br>Yellow | <img src="images/swatches/grade-orange.png" width="48" height="20" alt=""><br>Orange | <img src="images/swatches/grade-red.png" width="48" height="20" alt=""><br>Red | <img src="images/swatches/grade-pink.png" width="48" height="20" alt=""><br>Pink |
|:---:|:---:|:---:|:---:|:---:|:---:|
| under 2 % and descents | 2-4 % | 4-6 % | 6-8 % | 8-11 % | 11 %+ |

**The line under the profile:**

| | |
|---|---|
| **49% done** | Your position along the route, not the odometer. |
| **▲563 ▼96 m** | The **highest and lowest point** of the route, not climbing totals. |
| **~1h 27m left** | Time to the estimated finish. |

**Without server data** (a Garmin course is loaded but no uploaded route matches, or you tapped Skip) there is no
half-way state: no bar, no "% done", no surface, only one grey line, **Tap to add elevation & surface**. Tap it
to open the QR and add the route; with the route you get elevation and surface together. TO GO / TO CLIMB stay below.

<img src="images/route-no-data.png" height="400" alt="Route screen without server data">

**TO GO / TO CLIMB** turn grey <img src="images/swatches/grey.png" width="24" height="10" alt=""> with a `~` when you are off the route: then they are estimates.

**Surface** (needs the route server, same pairing as the profile): a 10 px band under the profile shows the whole route,
and **SURFACE** the next 20 km from you: the length in km inside each part (the rest of the current one), the name
under it where it fits. Where the road goes on, the right end fades out; where the route ends, a cyan <img src="images/swatches/cyan.png" width="24" height="10" alt=""> flag stands after
the strip. Without surface data for the route the band and SURFACE are simply not there.

| <img src="images/swatches/surface-asphalt.png" width="48" height="20" alt=""><br>Ultramarine | <img src="images/swatches/surface-cobbles.png" width="48" height="20" alt=""><br>Orchid | <img src="images/swatches/surface-gravel.png" width="48" height="20" alt=""><br>Peach | <img src="images/swatches/surface-trail.png" width="48" height="20" alt=""><br>Rust | <img src="images/swatches/surface-unknown.png" width="48" height="20" alt=""><br>Hatched |
|:---:|:---:|:---:|:---:|:---:|
| asphalt | cobbles | gravel | trail | unknown |

### Climbs

A route with climbs (the server finds them: at least 80 m of gain, 500 m long, 3 % average) gets a full-width tab bar at the top of the Route screen, **ROUTE | 10 CLIMBS | #5**, the screen you are on filled (it is the same
on the climb screen and the list). Tap the strip above the graphic: left = the whole route, middle = the list of all climbs, right =
one climb (the one you are on, else the next; **#k** names it). A route without climbs has no bar. The wedges of the list have a short slope
on the right. From 300 m before a climb until 200 m after its top the climb screen
comes up by itself; a tap on ROUTE sends it away for that climb only. It never switches by itself off route or before the start.

<img src="images/climb.png" height="400" alt="Climb screen"> <img src="images/climbs-list.png" height="400" alt="List of climbs">

**One climb:** its profile in the grade colours (same as the route profile: <img src="images/swatches/grade-green.png" width="24" height="10" alt=""> green, <img src="images/swatches/grade-lime.png" width="24" height="10" alt=""> lime, <img src="images/swatches/grade-yellow.png" width="24" height="10" alt=""> yellow, <img src="images/swatches/grade-orange.png" width="24" height="10" alt=""> orange, <img src="images/swatches/grade-red.png" width="24" height="10" alt=""> red, <img src="images/swatches/grade-pink.png" width="24" height="10" alt=""> pink),
the ridden part grey, you are the dashed line. Under it, left, **33% climbed** (of its height, not its length) (or **300 m to start** / **49.0 km to start** / **done**), right, the
climb's length and gain. A climb you are not riding shows **LENGTH** and **GAIN** big and its average and maximum grade on the right.
On the climb you get **TO TOP** (km) and **GAIN LEFT** (m). **GRADE** is a strip of the next 2 km of the climb like SURFACE on Route:
one piece per part of the climb in its grade colour, the grade in % inside; the first piece is the part you are in (the grade right now).
Where the climb goes on, the right end fades out; where the top is inside the 2 km, the strip ends there and a white flag follows.

**All climbs:** the whole route with every climb as a wedge (height = gain, colour = average grade, done ones grey), then one row per
climb: number, distance to its start, length, gain, average grade. Done climbs are grey with **done**, the climb you are on is outlined
with **now**. A tap on a row opens that climb. With more than 4 climbs, **UP** and **DOWN** page the list (a dimmed button has nothing more that way).

### Estimated finish

**now + distance left / average speed including stops.** A long coffee stop pushes it back, as it should. (The **avg**
next to the speed is moving speed only.) Shown on Route and Day & ride; `--` without a route, before you reach it, or in
the first minute / 100 m.

## Heart

<img src="images/heart.png" height="400" alt="Heart screen">

**Zones** come from the cycling heart rate zones in your Garmin profile.

| <img src="images/swatches/zone-1.png" width="48" height="20" alt=""><br>Z1 | <img src="images/swatches/zone-2.png" width="48" height="20" alt=""><br>Z2 | <img src="images/swatches/zone-3.png" width="48" height="20" alt=""><br>Z3 | <img src="images/swatches/zone-4.png" width="48" height="20" alt=""><br>Z4 | <img src="images/swatches/zone-5.png" width="48" height="20" alt=""><br>Z5 |
|:---:|:---:|:---:|:---:|:---:|
| Recovery | Endurance | Tempo | Threshold | Max |

**Time in zones** counts riding time only; the white outline is the zone you are in now.

**SO FAR THIS IS ...** appears after 20 minutes of riding. First match wins:

| Verdict | Line under it | When |
|---|---|---|
| **Punchy ride** | "7 hard surges": the exact count, live | 5+ hard surges (60 s or more in Z4-Z5) |
| **Threshold ride** | "long hard efforts" | 20 %+ of the time in Z4-Z5 |
| **Tempo ride** | "steady, comfortably hard" | 30 %+ in Z3-Z5 |
| **Recovery ride** | "very easy spinning" | 70 %+ in Z1 |
| **Endurance ride** | "easy aerobic riding" | everything else |

## Day & ride

<img src="images/daylight.png" height="400" alt="Day & ride screen">

Four blocks. **Riding time** with the share of the elapsed time you were moving. **Speed**: average (moving) and
maximum left and right, the current speed in the middle; under it how far you are above (<img src="images/swatches/green.png" width="24" height="10" alt=""> green) or below (<img src="images/swatches/red.png" width="24" height="10" alt=""> red) your
average. The **day strip** is the whole day, midnight to midnight (colours below). Under it the four sun times in a row: **first light, sunrise, sunset, last light** (past ones grey <img src="images/swatches/grey.png" width="24" height="10" alt="">). First / last light =
civil twilight, sun 6° below the horizon: lights on before it. Sun times are calculated on the Edge from your position,
no internet needed. Then **ESTIMATED FINISH** (with a route) and the battery.

| <img src="images/swatches/day-night.png" width="48" height="20" alt=""><br>Night | <img src="images/swatches/day-twilight.png" width="48" height="20" alt=""><br>Twilight | <img src="images/swatches/day-golden.png" width="48" height="20" alt=""><br>First / last hour of sun | <img src="images/swatches/day-day.png" width="48" height="20" alt=""><br>Day | <img src="images/swatches/white.png" width="48" height="20" alt=""><br>Tick: now | <img src="images/swatches/cyan.png" width="48" height="20" alt=""><br>Tick: [finish](#estimated-finish) |
|:---:|:---:|:---:|:---:|:---:|:---:|

**ESTIMATED FINISH** says how far from sunset you land: "1h 46m before sunset".

### Battery at the finish

The bottom block is split in halves: **ESTIMATED FINISH** on the left, **BATTERY** on the right. There is no icon: the colour of the big value is the state (white <img src="images/swatches/white.png" width="24" height="10" alt="">, yellow <img src="images/swatches/yellow.png" width="24" height="10" alt="">, red <img src="images/swatches/red.png" width="24" height="10" alt="">, green <img src="images/swatches/green.png" width="24" height="10" alt="">); the drain rate is measured over the last hour (ready after 20 min and a 2 % drop).

| Label | Big value | Note | Means |
|---|---|---|---|
| **BATTERY 71%** | <img src="images/swatches/white.png" width="48" height="20" alt=""> **~34%** | at finish | Enough: 20 % or more left at the finish. The label says the level now. |
| **BATTERY 40%** | <img src="images/swatches/yellow.png" width="48" height="20" alt=""> **~8%** | at finish | Tight: under 20 % at the finish. |
| **BATTERY 30%** | <img src="images/swatches/red.png" width="48" height="20" alt=""> **~56 min** / **~8h 10m** | not enough to finish | The battery dies before the finish; the big value is the time it lasts. |
| **CHARGING** | <img src="images/swatches/green.png" width="48" height="20" alt=""> **88%** | ~10 min to full / full | Charging (the part above 80 % counts at half speed). |
| White | <img src="images/swatches/white.png" width="48" height="20" alt=""> **71%** | now · ~20m to forecast | Still measuring (first 20 min, or after unplugging). |
| White | <img src="images/swatches/white.png" width="48" height="20" alt=""> **71%** | no route | No route loaded. With a route loaded but not followed (off it): no note. |

The measurement survives a restart of the field (course selected, Resume). **Setting "Show battery"** (default on): on
the Edge, Connect IQ Data Fields > **Unf\*cked: Daylight** > **Settings**. Off: the finish is alone, centred.
