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

Off the course, also on the way to its start, all three screens get a **warning curtain**: fading yellow <img src="images/swatches/yellow.png" width="24" height="10" alt=""> diagonal stripes at
the top and a short band of them at the bottom, with an **OFF ROUTE** label at the top. Nothing is covered and nothing
moves. Back on the course the stripes are gone.

- On Route the profile stays and your position freezes where you left. TO GO and TO CLIMB turn grey with a `~`: estimates.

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
| | waiting for GPS… | Go outside |
| | loading… | Wait, the Edge is loading the course |
| **Elevation** | loading… | Wait, the Edge is asking the server |
| | tap for QR | Tap, scan the QR and add the GPX of this route |
| | waiting for GPX… | You tapped **Done**; the Edge is waiting for the file |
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

Four blocks, top to bottom (all but DAYLIGHT [can be switched off](#switching-blocks-off)).

1. **SPEED KM/H**: the current speed, and on the right how far you are above (<img src="images/swatches/green.png" width="24" height="10" alt=""> green) or below (<img src="images/swatches/red.png" width="24" height="10" alt=""> red) your average. Nothing while stopped. The bar under it runs from 0 to 60 km/h (longer if your top speed is higher) and is filled up to the current speed. Two marks on it: your average <img src="images/swatches/cyan.png" width="24" height="10" alt=""> (cyan, "18.5 avg", moving speed only) and your top speed (orange, "52.4 max").
2. **RIDING TIME**: the timer, with the share of the elapsed time you were moving. With a route, **EST. FINISH** (flag and time, cyan) stands on the right: the [estimated finish](#estimated-finish).
3. **DAYLIGHT**: the whole day, midnight to midnight (colours below), and under it the four sun times in a row: **first light, sunrise, sunset, last light** (past ones grey <img src="images/swatches/grey.png" width="24" height="10" alt="">). First / last light = civil twilight, sun 6° below the horizon: lights on before it. Sun times are calculated on the Edge from your position, no internet needed. With a route, the cyan line next to the label says how far from sunset you land: "1h 27m before sunset".
4. **BATTERY**: the charge now, one bar and, on the right, what the forecast says (below).

| <img src="images/swatches/day-night.png" width="48" height="20" alt=""><br>Night | <img src="images/swatches/day-twilight.png" width="48" height="20" alt=""><br>Twilight | <img src="images/swatches/day-golden.png" width="48" height="20" alt=""><br>First / last hour of sun | <img src="images/swatches/day-day.png" width="48" height="20" alt=""><br>Day | <img src="images/swatches/white.png" width="48" height="20" alt=""><br>Tick: now | <img src="images/swatches/cyan.png" width="48" height="20" alt=""><br>Tick: [finish](#estimated-finish) | <img src="images/swatches/red.png" width="48" height="20" alt=""><br>Tick: battery runs out |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|

When two ticks come closer than about 20 minutes they share the height, so none hides another: **now** and the **battery** tick keep the upper
half, the **finish** the lower one. You see it at the end of every ride.

<img src="images/daylight-end.png" height="400" alt="Daylight 12 minutes before the finish: the now tick above the finish tick">

### Battery at the finish

The label always says the charge now: **BATTERY 71%**. The bar shows it: the hatched part is the charge you will use up on the way to the finish (grey, red if it is not enough), the solid part is what is left at the finish. The text on the right is the forecast; the drain rate is measured over the last hour (ready after 20 min and a 2 % drop).

| Text on the right | Bar | Means |
|---|---|---|
| <img src="images/swatches/grey.png" width="48" height="20" alt=""> **~34% at finish** | grey hatched, white | Enough: 20 % or more left at the finish. |
| <img src="images/swatches/yellow.png" width="48" height="20" alt=""> **~12% at finish** | grey hatched, yellow | Tight: under 20 % at the finish. |
| <img src="images/swatches/red.png" width="48" height="20" alt=""> **~56 min left** / **~1h 10m left** | red hatched | The battery dies before the finish; the text is the time it lasts. A red tick on the day strip shows the clock time when it runs out. |
| <img src="images/swatches/green.png" width="48" height="20" alt=""> **~10 min to full** / **charging…** / **full** | green | Charging, with a bolt before the text (the part above 80 % counts at half speed). "charging…" until the charging rate is known. |
| **~20 min to forecast** | white | Still measuring (first 20 min, or after unplugging). |
| (no text) | white | No route loaded, or not on it: only the charge now. |

<img src="images/daylight-battery-empty.png" height="400" alt="Daylight screen when the battery will not last to the finish">

When the battery will not last to the finish, the text on the right of the battery bar turns red and shows the time left
("~56 min left"), and the bar is hatched red. A red mark on the day strip shows the clock time when it runs out.

The measurement survives a restart of the field (course selected, Resume).

### Phone battery

With our small Android app **Unf\*cked: Battery** ([below](#the-phone-app)) on your phone, the block shows two batteries: **EDGE** and, under it, **PHONE**,
with the same bar and the same forecast. If the phone dies before the finish, its row turns pink and a pink tick on the day strip shows when.

<img src="images/daylight-phone.png" height="400" alt="Daylight with the phone battery: the phone will not last to the finish">

- Without the app you see one BATTERY row, as before. There is nothing to set up or switch off.
- The PHONE row appears by itself once the app has answered (during a ride: after you save or discard it). It never comes or
  goes during a ride; while it is there, it is there from the first moment the field opens.
- Without a fresh number the row says why, in grey:

  | The row says | Means |
  |---|---|
  | **PHONE --**, connecting… | Waiting for the first answer, up to 1.5 min. |
  | **PHONE 64%**, not connected | No Bluetooth for 10 min: the last known level, in grey. |
  | **PHONE 64%**, open the phone app | Bluetooth is there, the app has not answered for 10 min. |
  | **PHONE --**, not connected | No number yet and no phone connected. |
  | **PHONE --**, open the phone app | No number yet, the phone is connected but the app does not answer. |

- Five rides in a row without an answer (app removed): the row is gone once the fifth is saved or discarded, or at the next
  opening of the field, and the other blocks share the space again.
- The phone needs no internet for it. Android only.

#### The phone app

<img src="images/phone-app.png" height="400" alt="Three screens of the app: the first start with one button, the everyday screen without buttons, a problem with the button that fixes it">

**Unf\*cked: Battery** tells the Edge how full the phone is. That is all it does, so there is next to nothing in it:

- **Setup is one button.** Tap **Connect Edge** and say yes to Android's questions. The Edge must be paired in Garmin Connect already.
- **After that you never open it.** Android starts it when the Edge connects. About 6 minutes after the Edge is gone it stops by itself.
- **If something is wrong** it says what, with one button that fixes it: Bluetooth is off, Android may stop it mid ride, no paired Edge.
- **Private.** No internet, no account. The Edge asks through Garmin Connect, the answer never leaves your phone and your Edge.
- **Hidden diary.** Long press the headline: when the Edge connected, when it asked, and **Choose another Edge**.
- After a **Force stop** in Android's settings, open it once.

**Get it:** a test version for Android 12 and newer. Download `Unfucked-Battery.apk` from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases)
and open it on the phone.

**Why not Google Play?** For now there is only the APK. Google Play costs money and takes a round of testers first, so I will put the
app there once enough people want it. Want it? [Star the repo](https://github.com/DruceWihlis/edge-unfucked) or [open an issue](https://github.com/DruceWihlis/edge-unfucked/issues).

### Switching blocks off

**Speed**, **riding time** and **battery** can each be switched off in the [settings](settings.md#unfcked-daylight). The
other blocks stay as they are, in the same order, and share the screen.

With all three off, DAYLIGHT takes the whole screen: the day as an arc with a tick for now (white) and for the finish
(cyan), **SUN LEFT** in big digits (after sunset "AFTER SUNSET", at night "SUNRISE IN"), the four sun times as a list
with the next one highlighted. No ESTIMATED FINISH there: switch riding time on to see it.

<img src="images/daylight-full.png" height="400" alt="Daylight full screen">
