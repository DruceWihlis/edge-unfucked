# Field guide

What every number, colour and arrow means.

[Bottom row](#bottom-row-all-three-screens) · [Route](#route) · [Heart](#heart) · [Daylight](#daylight)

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

**Too much?** Switch off Riding time and/or Daylight; the rest gets more room. On the Edge: on the Route page, hold the
screen > ⚙ (bottom right) > ⚙ (green, bottom) > **Connect IQ Data Fields** > **Unf\*cked: Route** > **Settings**.

| No Daylight | No Riding time | Neither |
|:---:|:---:|:---:|
| <img src="images/route-no-daylight.png" height="400" alt="Route without Daylight"> | <img src="images/route-no-riding.png" height="400" alt="Route without Riding time"> | <img src="images/route-minimal.png" height="400" alt="Route without both"> |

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

**TO GO / TO CLIMB** turn grey with a `~` when you are off the route: then they are estimates.

**Riding bar:** the share of the elapsed time you were moving.

**Daylight bar:** 00:00 to 24:00. White tick = now, cyan tick = estimated finish.

| Dark blue | Light blue | Orange | Pale yellow |
|:---:|:---:|:---:|:---:|
| night | twilight | first and last hour of sun | day |

### Estimated finish

**now + distance left / average speed including stops.** A long coffee stop pushes it back, as it should. (The **avg**
next to the speed is moving speed only.) Shown on Route and Daylight; `--` without a route, before you reach it, or in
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

## Daylight

<img src="images/daylight.png" height="400" alt="Daylight screen">

The arc is the whole day, midnight to midnight, in the same colours as the daylight bar on Route. White tick = now, cyan
tick = [estimated finish](#estimated-finish).

| When | Big number |
|---|---|
| Day | **SUN LEFT** until sunset |
| After sunset | **AFTER SUNSET** |
| Night | **SUNRISE IN** |

**First light / last light** = civil twilight, sun 6° below the horizon: lights on before it. Sun times are calculated
on the Edge from your position, no internet needed.

**ESTIMATED FINISH** (with a route) says how far from sunset you land: "1h 46m before sunset".
