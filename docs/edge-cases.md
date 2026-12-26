# Edge cases

Rare situations, what the screens do in them, and how to see each one without riding it. For riders who wonder "is this right?" and
for testing a new version.

## A route with no climbs

<table>
<tr><th width="50%">Flat all the way</th><th width="50%">The smallest climb that counts</th></tr>
<tr>
<td align="center" valign="top"><img src="images/flat-route.png" width="240" alt="Route screen on a flat route"></td>
<td align="center" valign="top"><img src="images/climb-small.png" width="240" alt="An 80 m climb"></td>
</tr>
<tr>
<td align="center" valign="top">70 km, 40 m between the<br>lowest and highest point</td>
<td align="center" valign="top">80 m of gain, 2.7 km at 3 %</td>
</tr>
</table>

- **A flat route looks flat.** The profile always stands for at least 200 m of height, so 40 m of relief is a low ripple and not a
  mountain range. Routes with 170 m or more between the lowest and the highest point use the full height.
- **No climbs, no tabs.** The bar ROUTE | CLIMBS | # would lead to empty screens, so it is not there.
- **TO CLIMB still counts.** Bridges and ripples add up (97 m here) even when none of them is a climb.
- **What counts as a climb:** at least 80 m of gain, 500 m long, 3 % on average. The smallest one fills its screen like a
  big one does; the light green and the numbers say that it is easy.

## Both batteries die before the finish

<table>
<tr><th width="50%">Four ticks, room for all</th><th width="50%">Four ticks, minutes apart</th></tr>
<tr>
<td align="center" valign="top"><img src="images/daylight-four-ticks.png" width="240" alt="Daylight with four full-height ticks: white, pink, red, cyan"></td>
<td align="center" valign="top"><img src="images/daylight-four-ticks-close.png" width="240" alt="Daylight with four half-height ticks: white and red on top, pink and cyan below"></td>
</tr>
<tr>
<td align="center" valign="top">The phone dies in 38 min,<br>the Edge in 56, the finish<br>is later than both</td>
<td align="center" valign="top">Edge 5 min, phone 8 min,<br>finish 13 min</td>
</tr>
</table>

All four ticks of the day strip at once, each in its own colour:

| Tick | Means | When they get too close |
|---|---|---|
| White | Now | upper half |
| Red | The Edge's battery is empty | upper half |
| Pink | The phone's battery is empty | lower half |
| Cyan | Your finish | lower half |

- **A red or pink tick before the cyan one = that battery dies before the finish.** A battery that lasts has no tick.
- **No tick ever hides another.** Closer than about 20 minutes they share the height. Two in the same half stand side by side.

## All cases

Build one with `make demo-<screen> DEMO=<scenario>`; screenshots and the full list of scenarios: [development.md](development.md).

| Situation | What you should see | Screen | Scenario |
|---|---|---|---|
| Flat route | Low profile, no tab bar | route | `climbs-flat` with `GPX=tools/testdata/flat_70km.gpx` |
| One small climb | "1 CLIMB", light green | route | `climbs-small` |
| Three climbs | The list keeps its row spacing, no UP / DOWN | route | `climbs-list3` |
| More than four climbs | UP / DOWN under the list | route | `climbs-list2` |
| Near the top | The GRADE strip ends with a flag | route | `climbs-top` |
| High mountains (4808 m) | The highest / lowest point fits between UP and DOWN | route | `minmax-big` |
| On the way to the start | "1.1 km to route" | route | `toroute` |
| Off route from the start | Brown, OFF ROUTE | all | `offstart` |
| Course without an uploaded GPX | "Tap to add elevation & surface", the rest works | route | `noprofile` |
| No surface data | No band, no SURFACE block | route | `surface-none` |
| Last 8 km | The SURFACE strip ends at the finish | route | `surface-end` |
| Many short surface pieces | Numbers only where they fit | route | `surface-short` |
| Long weather row | -12°, 45 km/h, 100%: nothing overlaps | all | `wind-long` |
| No wind data / no heading yet | No arrow / a ring | all | `wind-none` / `wind-nohead` |
| Battery dies before the finish | Red "~… left", red hatched bar, red mark on the day strip ([picture](features.md#battery-at-the-finish)) | daylight | `batt:empty-long` |
| Last minutes of a ride, now and finish close together | The ticks on the day strip share the height, none is hidden ([picture](features.md#daylight)) | daylight | `batt:end`, `batt:last` |
| Phone battery not in use | One BATTERY row, space shared equally | daylight | (default) |
| Phone in use, no answer yet | EDGE + "PHONE --, connecting…" from the first frame; no layout switch during a ride | daylight | `batt:ok:phone-connecting` |
| Phone out of reach / app silent for 10 min | Last level in grey, "not connected" / "open the phone app" | daylight | `batt:ok:phone-lost` / `batt:ok:phone-silent` |
| No reading since the field opened | "PHONE --", "not connected" / "open the phone app" | daylight | `batt:ok:phone-away` / `batt:ok:phone-asleep` |
| Both batteries die before the finish | Red and pink rows, four ticks ([picture](#both-batteries-die-before-the-finish)) | daylight | `batt:empty:phone-empty` |
| The same, everything minutes apart | Four ticks, each in its own half | daylight | `batt:last:phone-last` |
