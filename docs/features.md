# Field guide

What every number, colour and arrow means. The obvious bits (a big number is a big number) are skipped.

Contents: [Bottom row](#bottom-row-all-three-screens) · [Route](#route) · [Heart](#heart) · [Daylight](#daylight)

## Bottom row (all three screens)

Same strip at the bottom of every screen, left to right:

| What | Meaning |
|---|---|
| **14:24** | Clock. Always 24 h, whatever the Edge is set to. |
| Weather icon | Sun, partly cloudy, cloud, rain or snow, from the forecast your phone syncs to the Edge. Fog, haze and anything unknown show as a cloud. |
| **12°** | Temperature now. |
| **8-15°** | Today's low and high. If the row gets tight, they stack into a small column. |
| Arrow + **28** | Wind speed in km/h and where it blows. See below. |
| Drop + **40%** | Chance of rain: the highest value in the next 3 hours (the current conditions and the hourly forecast are both checked). |

No weather yet: you get a grey `--°` and nothing else. If the Edge keeps no fresh reading, the last one is reused for up to 3 hours.

### The wind arrow

<img src="images/wind-arrows.png" width="720" alt="The wind arrow in seven situations">

The arrow is drawn **from the rider's point of view: up is where you are heading**. It points where the wind is
*blowing to*:

- Arrow pointing **up**: the wind pushes you forward. Tailwind.
- Arrow pointing **down**: the wind comes at you. Headwind.
- Arrow pointing sideways: crosswind, from the side the arrow points away from.

Garmin reports where the wind comes *from*; the arrow turns that around, so you do not have to.

**Colour** says how much of the wind works along your ride, not how strong it is overall. The code takes the wind speed
times the cosine of the angle to your heading:

- **Red**: a headwind of 8 km/h or more along your direction.
- **Green**: a tailwind of 8 km/h or more along your direction.
- **White**: everything else. A strong crosswind is white, because it neither slows nor pushes you much.

Once red or green, the colour stays until the component drops below 6 km/h, so the arrow does not blink at the edge. The
arrow itself moves in 10 degree steps.

Where the heading comes from: the Edge's GPS heading, smoothed over about 5 seconds, and only updated while you go faster
than about 5 km/h (1.5 m/s). Stopped at a traffic light, the arrow keeps the last direction.

Corner cases:

- **No heading yet** (you have not moved since the start): a ring instead of an arrow, speed still shown, white.
- **No wind data at all**: arrow and number are left out.
- **Wind source**: the current conditions, else the hourly forecast entry closest in time (only if within 90 minutes).
  This is a forecast from your phone, not a sensor on the bike. Gusts at the next corner are on you.

## Route

<img src="images/route.png" height="400" alt="Route screen">

The checklist and QR code for the elevation profile: see [How to use it](../README.md#how-to-use-it).

**Elevation profile.** Colour is the steepness at that spot (smoothed, so one bad GPS wiggle does not paint a wall):

| Colour | Grade |
|---|---|
| Green | under 2 % (flat, and all descents) |
| Lime | 2 to 4 % |
| Yellow | 4 to 6 % |
| Orange | 6 to 8 % |
| Red | 8 to 11 % |
| Pink | 11 % or more |

The part you have already ridden turns grey. The dashed vertical line and the white dot are **you**. Without a profile
for the route, the area shows a plain progress bar instead.

**The grey line under the profile:**

- **49% done**: your position along the route, not the odometer. A detour does not count. Before you reach the route it
  reads "1.1 km to route" instead.
- **▲563 ▼96 m**: the **highest and lowest point of the route**, in metres above sea level. Not climbing and descending
  totals. If the line is too crowded, it is dropped rather than squeezed.
- **~1h 27m left**: time to the estimated finish (below), the same estimate as on Daylight. Hidden while unknown.

**TO GO / TO CLIMB.** Distance and ascent still ahead, with distance ridden and metres climbed so far below. Off the
route, or before you have reached it, these are estimates: grey, with a `~`, rounded to whole km and 10 m. Off the route
the distance is the last on-course value minus what you have ridden since, so a detour eats into it. Also then, the
"Off route" pill appears top right.

**RIDING TIME** is the timer (it stops when you do). On the right, **NOW KM/H** is your current speed, with **avg** (over
riding time, stops excluded) and **max** next to it.

**Riding bar.** How much of the elapsed time you were actually moving. The text under it says it in words: "89% riding ·
9m stopped · 1h 24m total".

**Daylight bar.** The whole day, 00:00 to 24:00, left to right:

| Colour | Means |
|---|---|
| Dark blue | night |
| Light blue | twilight (first light to sunrise, sunset to last light) |
| Orange | the hour after sunrise and the hour before sunset |
| Pale yellow | day |

The **white tick is now**, the **cyan tick is the estimated finish**. The grey text underneath is the next thing that
matters: "17:18 sunset · 2h 54m of sun" by day, "18:08 last light" after sunset, "8:28 sunrise · in 10h 2m" at night.
On the right, "~15:51 finish" in cyan. Details on the sun times are in [Daylight](#daylight).

### Estimated finish

Finish time = **now + distance left / average speed**, where the average speed is over the **whole ride including
stops**: distance ridden divided by elapsed time. So a long coffee stop pushes the finish back, as it should.

It shows `--` when:

- there is no route (no "distance to go" from the Edge),
- you have not reached the route yet,
- you have ridden less than 1 minute or less than 100 m, or
- the finish would be 100 hours or more away (the "time left" part only).

Past midnight it wraps around: a finish at 26:00 shows as 2:00, and the cyan tick moves to the left part of the bar.

Note the two averages: **avg** in the speed table is moving speed, the finish estimate uses speed with stops. They
differ by design.

## Heart

<img src="images/heart.png" height="400" alt="Heart screen">

**Zones.** They come from your Garmin user profile, the **cycling** heart rate zones (not the running ones). If the
profile has none, the field falls back to 50 / 60 / 70 / 80 / 90 / 100 % of a 185 bpm max.

| Zone | Name | Colour |
|---|---|---|
| Z1 | RECOVERY | grey-blue |
| Z2 | ENDURANCE | cyan |
| Z3 | TEMPO | green |
| Z4 | THRESHOLD | orange |
| Z5 | MAX | red |

A zone's upper bound belongs to that zone. Anything below the Z1 range still counts as Z1.

**Top.** Current bpm, your zone in its colour, and "120 avg · 168 max" (`--` until there is data). The average is
weighted by time, not by sample count.

**The curve** shows the whole ride, coloured by zone, with a white dot for now. The faint lines are the zone borders.
It keeps about 120 points; on a long ride it merges older points into coarser ones, so it never runs out of space.

**TIME IN ZONES.** Five bars, Z5 on top, scaled to your longest zone. The zone you are in right now has a white outline.
A dash means under half a minute. Only riding time is counted.

**SO FAR THIS IS ...** A verdict on the ride type, with one line explaining it. It needs at least **20 minutes of
riding** (and some heart rate data); until then it shows a grey "—" and no explanation. A **hard surge** is 60 seconds
or more in a row in Z4 or Z5. The rules are checked top to bottom, the first match wins:

| Verdict | Explanation shown | Rule |
|---|---|---|
| **Punchy ride** | "5 hard surges" (the actual count) | 5 or more hard surges |
| **Threshold ride** | "long hard efforts" | 20 % or more of the time in Z4 + Z5 |
| **Tempo ride** | "steady, comfortably hard" | 30 % or more of the time in Z3 + Z4 + Z5 |
| **Recovery ride** | "very easy spinning" | 70 % or more of the time in Z1 |
| **Endurance ride** | "easy aerobic riding" | none of the above |

The verdict can change during the ride. One hard climb does not make a threshold ride, but twenty minutes of them will.

## Daylight

<img src="images/daylight.png" height="400" alt="Daylight screen">

**The arc** is the whole day: 00:00 on the left, 12:00 at the top, 24:00 on the right. Colours are the same as the
daylight bar on Route (night, twilight, golden hour, day). The **white tick is now**, the **cyan tick is the estimated
finish**, the same estimate as on Route (see [Estimated finish](#estimated-finish)). Without a route there is no finish.

**The big number** in the middle changes with the time of day:

| When | Label | Number |
|---|---|---|
| Sunrise to sunset | SUN LEFT | time until sunset |
| Sunset to last light | AFTER SUNSET | time since sunset |
| Night, before sunrise | SUNRISE IN | time until sunrise |

**The four times**, in order: FIRST LIGHT, SUNRISE, SUNSET, LAST LIGHT. Past ones are grey, the next one is
highlighted. First and last light are **civil twilight**: the sun is 6 degrees below the horizon. That is roughly the
point where you stop seeing well without lights, so switch yours on before it.

Sun times are calculated on the Edge from your position (GPS, else the last known place, else the weather station's
location), no internet needed. They are accurate to about a minute. Midsummer in the far north, where the sun never sets
or never gets low enough: the times show `--`, and the arc turns grey.

**ESTIMATED FINISH** (needs a route) shows the finish time in cyan, and below it how far from the sun it lands: "1h 46m
before sunset" or, after dark, "14h 24m before sunrise".
