# Field guide

What every number, colour and arrow means.

[Bottom row](#bottom-row-all-three-screens) · [Off route](#off-route-all-three-screens) · [Route](#route) ([checklist](#the-checklist), [climbs](#climbs)) ·
[Heart](#heart) · [Daylight](#daylight)

## Bottom row (all three screens)

| What | Meaning |
|---|---|
| **13:51** | Clock, always 24 h. |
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

## Off route (all three screens)

<img src="images/off-route-all.png" width="720" alt="Route, Heart and Daylight while off route">

Off the course, also on the way to its start, all three screens turn **brown** <img src="images/swatches/off-route.png" width="24" height="10" alt=""> with a yellow <img src="images/swatches/yellow.png" width="24" height="10" alt=""> **OFF ROUTE** label at the
top and a thin yellow line at the top and the bottom. Nothing is covered and nothing moves. Back on the course the screens are
black again.

- On Route the profile stays and your position freezes where you left. TO GO and TO CLIMB turn grey with a `~`: estimates.
- While the ride is paused the yellow lines are hidden, because Garmin draws its own frame there.

## Route

<img src="images/route.png" height="400" alt="Route screen">

The bar at the top switches between the whole route, the list of climbs and one climb, see [Climbs](#climbs). A route without
climbs has no bar ([edge cases](edge-cases.md)).

**Profile colours** (the ridden part is grey, the dashed line is you):

| <img src="images/swatches/grade-green.png" width="48" height="20" alt=""><br>Green | <img src="images/swatches/grade-lime.png" width="48" height="20" alt=""><br>Lime | <img src="images/swatches/grade-yellow.png" width="48" height="20" alt=""><br>Yellow | <img src="images/swatches/grade-orange.png" width="48" height="20" alt=""><br>Orange | <img src="images/swatches/grade-red.png" width="48" height="20" alt=""><br>Red | <img src="images/swatches/grade-pink.png" width="48" height="20" alt=""><br>Pink |
|:---:|:---:|:---:|:---:|:---:|:---:|
| under 2 % and descents | 2-5 % | 5-8 % | 8-12 % | 12-18 % | 18 %+ |

Red means hard, pink means brutal. On long routes one colour covers a longer piece of road, so the profile shows red and pink
even for a single short piece; the [climb screen](#climbs) shows it in more detail.

**The line under the profile:**

| | |
|---|---|
| **30% done** | Your position along the route, not the odometer. |
| **▲563 ▼96 m** | The **highest and lowest point** of the route, not climbing totals. |
| **~2h 0m left** | Time to the estimated finish. |

**Without server data** (a Garmin course is loaded but no uploaded route matches, or you tapped Skip) there is no
half-way state: no bar, no "% done", no surface, only one grey line, **Tap to add elevation & surface**. Tap it
to open the QR and add the route; with the route you get elevation and surface together. TO GO / TO CLIMB stay below.

<img src="images/route-no-data.png" height="400" alt="Route screen without server data">

**TO GO / TO CLIMB:** distance and climbing left; under them what you have ridden and climbed. Grey <img src="images/swatches/grey.png" width="24" height="10" alt=""> with a `~` = estimates,
because you are off the route or not on it yet.

**Surface** (needs the route server, same pairing as the profile): a 10 px band under the profile shows the whole route,
and **SURFACE** the next 20 km from you: the length in km inside each part (the rest of the current one), the name
under it where it fits. Where the road goes on, the right end fades out; where the route ends, a cyan <img src="images/swatches/cyan.png" width="24" height="10" alt=""> flag stands after
the strip. Without surface data for the route the band and SURFACE are simply not there.

| <img src="images/swatches/surface-asphalt.png" width="48" height="20" alt=""><br>Ultramarine | <img src="images/swatches/surface-cobbles.png" width="48" height="20" alt=""><br>Orchid | <img src="images/swatches/surface-gravel.png" width="48" height="20" alt=""><br>Peach | <img src="images/swatches/surface-trail.png" width="48" height="20" alt=""><br>Rust | <img src="images/swatches/surface-unknown.png" width="48" height="20" alt=""><br>Hatched |
|:---:|:---:|:---:|:---:|:---:|
| asphalt | cobbles | gravel | trail | unknown |

### The checklist

<img src="images/checklist.png" height="400" alt="Checklist on the Edge"> <img src="images/setup.png" height="400" alt="QR code on the Edge">

A course is running and its profile is not here yet: three steps say what is missing. Cyan <img src="images/swatches/cyan.png" width="24" height="10" alt=""> = done, the blinking white one is
the current step, the grey text says why.

| Step | Text | What to do |
|---|---|---|
| **Phone** | not connected | Turn on Bluetooth, open Garmin Connect |
| **Route** | not selected | Start a course on the Edge |
| | waiting for GPS | Go outside |
| | loading | Wait, the Edge is loading the course |
| **Elevation** | loading | Wait, the Edge is asking the server |
| | tap for QR | Tap, scan the QR and add the GPX of this route |
| | waiting for GPX | You tapped **Done**; the Edge is waiting for the file |
| | no server | The server did not answer. The Edge tries again every 30 seconds |

A tap anywhere on the list opens the QR. The same QR pairs the Edge and adds the GPX.

While the page is open the Edge asks the server every ~10 seconds, so a fresh upload should arrive within seconds (the
fallback is Garmin's background check, once every 5 minutes). **The phone is only needed to fetch a route.** A route that is on
the Edge opens without it, with its climbs and surface, also after a restart. The list goes back to **Phone** only when there is
no profile on screen and the phone has been gone for 5 seconds.

### Climbs

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="images/climb.png" width="240" alt="The climb you are on"></td>
<td align="center" valign="top" width="33%"><img src="images/climb-ahead.png" width="240" alt="A climb ahead"></td>
<td align="center" valign="top" width="33%"><img src="images/climbs-list.png" width="240" alt="The list of climbs"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><b>The climb you are on</b></td>
<td align="center" valign="top" width="33%"><b>A climb ahead</b></td>
<td align="center" valign="top" width="33%"><b>All climbs</b></td>
</tr>
</table>

The server finds the climbs: at least 80 m of gain, 500 m long, 3 % on average. The bar at the top is the same on all three
screens, the one you are on is filled. The whole strip above the graphic is the button, so it works with gloves:

| ROUTE | 10 CLIMBS | #5 |
|:---:|:---:|:---:|
| the whole route | the list of all climbs | one climb: the one you are on, else the next |

**By itself:** the climb screen comes up 300 m before a climb and goes away 200 m after its top. A tap on ROUTE sends it away
for that climb only. It never comes up off route or before the start.

**The climb you are on**
- The profile of the climb in the [grade colours](#route), the ridden part grey, you are the dashed line.
- **21% climbed**: of its height, not its length. On the right its full length and gain.
- **TO TOP** (km) and **GAIN LEFT** (m).
- **GRADE**: the next 2 km of the climb, one piece per part, the grade in % inside. The first piece is where you are now. Where the
  climb goes on, the strip fades out; where it ends, a white flag marks the top.

**A climb ahead:** how far it is to the start, its average and maximum grade, **LENGTH** and **GAIN**.

**All climbs**
- The whole route with every climb as a wedge: the higher, the more gain; the colour is the average grade; done ones are grey. You are
  the dashed line.
- One row per climb: distance to its start, length, gain, average grade. The climb you are on is outlined and says **now**, a done one is
  grey and says **done**.
- Tap a row to open that climb. With more than 4 climbs, **UP** and **DOWN** turn the pages.

### Route settings

Stuck with an old route, or a matched route hides the QR? On the Edge: Connect IQ Data Fields > Unf\*cked: Route >
**Settings** > **Reset Unf\*cked route data**. It deletes the stored routes and the pairing info on the Edge and asks the server
at once for a fresh code and your current routes. The server still knows your Edge.

Changed the GPX? Upload it again: the newest copy with the same name and length replaces all its data on the Edge.

### Estimated finish

**now + distance left / average speed including stops.** A long coffee stop pushes it back, as it should. (The **avg**
next to the speed is moving speed only.) Shown on Route and Daylight; `--` without a route, before you reach it, or in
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

## Daylight

<img src="images/daylight.png" height="400" alt="Daylight screen">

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
