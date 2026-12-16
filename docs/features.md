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
| **Red** | 8+ km/h of it straight against you |
| **Green** | 8+ km/h of it pushing you |
| **White** | anything less, including a strong crosswind |

The colour counts only the part of the wind along your direction, and stays until that part drops below 6 km/h, so it
does not blink. A ring instead of an arrow: no heading yet (you have not moved). It is a forecast, not a sensor.

## Route

<img src="images/route.png" height="400" alt="Route screen">

The yellow **Off route** pill (top right) shows on all three screens whenever you are off the course, including on the way to the route start. While the Route field waits for the server (pairing, your GPX) it checks every ~10 s by itself, so a freshly uploaded route should arrive within seconds (not yet verified on a real Edge; Garmin's background check, once every 5 minutes, is the fallback). The checklist says "waiting" / "checking".

**Profile colours** (the ridden part is grey, the dot and dashed line are you):

| Green | Lime | Yellow | Orange | Red | Pink |
|:---:|:---:|:---:|:---:|:---:|:---:|
| under 2 % and descents | 2-4 % | 4-6 % | 6-8 % | 8-11 % | 11 %+ |

**The line under the profile:**

| | |
|---|---|
| **49% done** | Your position along the route, not the odometer. |
| **▲563 ▼96 m** | The **highest and lowest point** of the route, not climbing totals. |
| **~1h 27m left** | Time to the estimated finish. |

**Without server data** (a Garmin course is loaded but no uploaded route matches, or you tapped Skip) there is no
half-way state: no bar, no "% done", no surface, only one grey line at the top, **Tap to add elevation & surface**. Tap it
to open the QR and add the route; with the route you get elevation and surface together. TO GO / TO CLIMB stay below.

<img src="images/route-no-data.png" height="400" alt="Route screen without server data">

**TO GO / TO CLIMB** turn grey with a `~` when you are off the route: then they are estimates.

**Surface** (needs the route server, same pairing as the profile): a 10 px band under the profile shows the whole route,
and **SURFACE** the next 20 km from you: the length in km inside each part (the rest of the current one), the name
under it where it fits. Where the road goes on, the right end fades out; where the route ends, a cyan flag stands after
the strip. Without surface data for the route the band and SURFACE are simply not there and the profile gets the room.

| Ultramarine | Orchid | Peach | Rust | Hatched |
|:---:|:---:|:---:|:---:|:---:|
| asphalt | cobbles | gravel | trail | unknown |

### Estimated finish

**now + distance left / average speed including stops.** A long coffee stop pushes it back, as it should. (The **avg**
next to the speed is moving speed only.) Shown on Route and Day & ride; `--` without a route, before you reach it, or in
the first minute / 100 m.

## Heart

<img src="images/heart.png" height="400" alt="Heart screen">

**Zones** come from the cycling heart rate zones in your Garmin profile.

| Z1 | Z2 | Z3 | Z4 | Z5 |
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
maximum left and right, the current speed in the middle; under it how far you are above (green) or below (red) your
average. The **day strip** is the whole day, midnight to midnight: dark blue night, light blue twilight, orange the
first and last hour of sun, pale yellow day; white tick = now, cyan tick = [estimated finish](#estimated-finish). Under
it the four sun times in a row: **first light, sunrise, sunset, last light** (past ones grey). First / last light =
civil twilight, sun 6° below the horizon: lights on before it. Sun times are calculated on the Edge from your position,
no internet needed. Then **ESTIMATED FINISH** (with a route) and the battery.

**ESTIMATED FINISH** says how far from sunset you land: "1h 46m before sunset".

### Battery at the finish

The bottom block is split in halves: **ESTIMATED FINISH** on the left, **BATTERY** on the right. There is no icon: the colour of the big value is the state (white, yellow, red, green); the drain rate is measured over the last hour (ready after 20 min and a 2 % drop).

| Label | Big value | Note | Means |
|---|---|---|---|
| **BATTERY 71%** | **~34%** white | at finish | Enough: 20 % or more left at the finish. The label says the level now. |
| **BATTERY 40%** | **~8%** yellow | at finish | Tight: under 20 % at the finish. |
| **BATTERY 30%** | **~56 min** / **~8h 10m** red | not enough to finish | The battery dies before the finish; the big value is the time it lasts. |
| **CHARGING** | **88%** green | ~10 min to full / full | Charging (the part above 80 % counts at half speed). |
| White | **71%** | now · forecast ~20m | Still measuring (first 20 min, or after unplugging). |
| White | **71%** | no route | No route loaded. With a route loaded but not followed (off it): no note. |

The measurement survives a restart of the field (course selected, Resume). **Setting "Show battery"** (default on): on
the Edge, Connect IQ Data Fields > **Unf\*cked: Daylight** > **Settings**. Off: the finish is alone, centred.
