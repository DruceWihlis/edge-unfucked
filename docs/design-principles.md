# Design Principles

The look is inspired by Hammerhead Karoo, the benchmark for clean bike-computer UI. Sources: reviews (DC Rainmaker,
CyclistsHub, Cyclingnews, the5krunner), Hammerhead support/community, Garmin forums.

## Background
- Reviewers often call Karoo's UI the best on any bike computer: smartphone-like, cohesive, smooth.
- Garmin's main criticism: feels like 3-4 different UI styles stitched together; lots of clutter.
- Wahoo: simplest out of the box, but button-only and less polished.
- What Karoo users still complain about (the opportunity): numbers use only about a quarter of a tile (labels and
  borders eat space; the "BigNum" extension sizes numbers to fill the tile), dark zone-colour backgrounds with black
  numbers are hard to read, and padding around fields is wasted.

## Look and feel
1. **Numbers first.** The value fills the tile; the label is small, uppercase, low contrast; the unit is smaller than
   the value.
2. **One look everywhere.** Same grid, spacing, fonts and colours on every screen.
3. **Few metrics per screen.** Readability beats density. Full-screen field, 4-6 metrics max.
4. **High contrast, sunlight-readable.** Pure black/white base; colour only as meaning, never decoration.
5. **Colour = meaning.** Gradient colours for climbs (brighter/warmer = steeper), zone colours as thin accents, not
   full backgrounds behind text.
6. **Minimal chrome.** Thin dividers or none; no boxes, no icons unless they replace text.
7. **Max colour.** Use the most saturated, brightest colours of the palette the screen can show (day = light
   cream-yellow `0xfff3b0`, night = clear blue `0x2c4fb8`, not near-black); nothing may blend into the black background.
8. **Two-tone text.** What is happening now (clock, current temperature, live values) is white, main. Secondary info
   (totals, stopped, min-max, sunset line, ridden/climbed) is one darker grey (`0x8c8c8c`). Do not multiply greys or
   colours; colour only with meaning (rain = blue, finish = cyan, grades, zones).
9. **Icons are filled, not outlined:** flag = pennant (`Gfx.ICON_FLAG`), climb = two solid peaks (`Gfx.ICON_MOUNTAIN`).
10. **Glanceable progress.** Thin progress bars for route and climb completion.

## Layout
11. **Garmin overlays eat pixels: design around them, always.** Garmin draws over full-screen fields: the pause frame
    on all edges (red = manual pause, amber = auto-pause) and the page-swipe indicator at the bottom. They appear
    often, so these pixels are unusable on every screen: no text, numbers or markers within `Gfx.SAFE_L` / `Gfx.SAFE_R`
    (24 px) of the sides or below `Gfx.SAFE_BOTTOM` (y 768, bottom 32 px, taken from the device; do not waste more).
    Full-bleed decorative graphics (profile fill) may reach the edges. Never re-layout when overlays appear or
    disappear: the layout is static (no jumping UI).
12. **Clock on every screen, same place:** bottom centre just above the safe line (`Gfx.CLOCK_BASE`), grey `0x9a9a9a`,
    36 px. Screen content ends above y 728.

## Missing and uncertain data
13. **Show "--", not garbage.** Missing data is explicit and calm. Every screen must look right in the "start of ride /
    data not loaded yet / server unreachable" state; check it on every change and new feature (demo scenario +
    screenshot).
14. **Never show a profile that is not this route's.** Better nothing than a lie. A profile (server, setting, baked) is
    used only if its length matches the active course within 5%; no course or no match means no profile ("NO ROUTE" or
    a plain progress bar). No route means no finish estimate either.
15. **One approximation sign: a single tilde "~"** (never the double-tilde sign), always tight. In big values it is
    drawn in the unit font (u44; the sub font was too small to read), top-aligned with the numeral ("~69 km"); in text
    it is plain ("Finish ~15:50").

## Time and estimates
16. **Time formats.** Ride timer always with seconds: `MM:SS` under an hour (`01:22`), then `H:MM:SS` (`1:24:05`)
    (`Fmt.timer`); from 10 h on the numeral steps down n72 -> t60 -> t52 to fit. Clock: `H:MM`.
17. **Day scales cover the full 24 h** (00:00 left / start, 24:00 right / end), so night riding shows its real share.
    The whole scale is drawn at full colour (the past part is not dimmed); only the "now" cursor marks the current time.
18. **Finish estimate = whole-ride average including stops** (not the instant speed, which would jump on climbs and at
    lights). Label "ESTIMATED FINISH", never "at current pace".

## Route screen
19. **Route states.** "NO ROUTE" only when no course is active on the Edge (no distance to go, no off-course distance,
    for 10 s). While a profile may still come (course active, Edge not ready, waiting for data, ambiguous) show a
    spinner + "LOADING ROUTE" in the profile area. On the course for 30 s with tracks stored and no match: "NO PROFILE
    FOR THIS ROUTE" + the plain progress bar. Matched: profile + "NN% DONE", or "<X> KM TO ROUTE" before the rider
    reached it (marker at the start). Off the course the profile stays and the rider marker freezes at the last
    on-course position (OFF ROUTE pill). The position on the profile is the position on the matched route (length -
    distance to go), never the odometer.
20. **Route = five blocks with equal gaps:** profile + done line, to go / to climb, riding time + speed, daylight, clock
    + weather. About 36 px of black between blocks (baseline to the next cap top; the strip counts from the middle of
    its cursor overhang), always clearly more than any gap inside a block (max about 20 px). Check with
    `tools/ink_rows.py shot.png`.
21. **Speed block:** current speed big and white ("NOW KM/H"); left of it a small table AVG / MAX, all in the one grey,
    as tall as the big digits, fixed in place. Captions in c23 (l23 with tight letters). The riding line keeps all
    three: share, stopped, total.
22. **Time left:** grey "~1h 26m left" right-aligned in the "49% done" line = shown finish minus shown clock (including
    stops). Hidden while the finish is unknown.
23. **Finish on the 24 h scales = a plain cursor** in the finish colour (always cyan, never red; a finish after midnight
    wraps to the left part of the scale), exactly the size and shape of the white "now" cursor (Route strip and
    Daylight arc). No flag, no label. The "ESTIMATED FINISH" block (label, time, "--") is all in the finish colour; only
    its sub line is grey.
24. **Values fit their column.** Each value group (tilde + number + unit) must fit its column box (TO GO: `SAFE_L`..232,
    TO CLIMB: 244..`SAFE_R`); it is centred on the label and shifted into the box, and if still too wide the numeral
    steps down n108 -> n84 -> n72 (`Gfx.valueFit`). Check worst cases with demo `wide:1` ("~69 km" + "~2440 m") and
    `wide:2` ("123 km" + "3450 m").
25. **OFF ROUTE pill** sits 24 px from the top and the right edge (same gap as `SAFE_R`; the pause frame is within
    that 24 px safe margin) and may overlap the profile.

## Setup screen (before the ride)
29. **Ask once, then stay quiet.** The setup screen opens by itself only until the rider has seen it: a code on
    screen for 5 s, or a tap on SKIP or DONE, counts as seen and is stored. After that it never opens by itself again:
    not when the field is reopened, not when a course is selected (that re-creates the field), not after a restart or a
    401 re-registration, and never once the timer has run. From then on only a quiet status line in the profile area
    (grey, at most two lines, same place as before) says what is going on, and a tap on it opens the screen again
    (which restarts the 1 h window). A matched profile always wins over every status line. Status table (not paired
    unless noted): after DONE or only seen, inside the 1 h window = "WAITING FOR YOUR ROUTE" / "Next check in 2:10 ·
    tap for QR" (the countdown only while a fetch is really scheduled; no phone = "Connect your phone · tap for QR");
    skipped, or the window is over = "TAP TO ADD PROFILE"; paired with an active course and no matching route =
    "Upload it at <site>" / "Next check in 2:10" (text only); paired without a course = nothing. SKIP and DONE never
    claim success: DONE only means "I scanned it, continue in the background" and fetching goes on every 5 min for 1 h.
    The rules are pure functions in `app/pairing/SetupLogic.mc`, unit tested row by row.
30. **Looks like the product.** Black, Barlow, the accent cyan for the caption, white main text, one grey for the rest;
    everything inside the safe area (rule 11). Order: caption, one line why, QR, code in big digits, site address, button.
31. **QR for scanning, code as a backup.** Black modules on a white square with a quiet zone of 4 modules and an integer
    pixel size per module, as large as fits. Before a code exists the same layout shows one of three states (rows at
    y 414 / 448 / 482, same fonts): phone not connected = still ring, "Connect your phone" + "Bluetooth on, Garmin
    Connect open"; connected and waiting = spinner + "Getting your code"; failed = still ring, "Couldn't reach the
    server", "Next try in 4:32" (live countdown to the next allowed fetch) and a small grey "Error -104" with the real
    code. With a code on screen the bottom row has two buttons of the same height with a 24 px gap that belongs to
    neither tap area: SKIP (grey, left) and DONE (accent 0x33ccff, black text, right), and under them the grey line
    "Scanned it? Tap Done". Before a code exists only a full-width SKIP. SKIP works in every state.
32. **Only our own taps.** Handle only taps on the Skip button and on the hint (return true); everything else returns
    false so Garmin's page controls keep working.
33. **Never log secrets or places.** No device token, pairing code, position or course name in any log line of a normal
    build. Normal builds print one line per state change and per fetch result: `EU t=<epoch> <event> code=<HTTP/CIQ
    code or -> phone=<0|1>`.

## Daylight screen
26. **Chronological timeline.** Arc at the top (centre 240,250, outer R 198, 24 px), countdown inside, then four rows in
    time order (FIRST LIGHT, SUNRISE, SUNSET, LAST LIGHT; 55 px pitch from y=288) with a colour chip of the arc
    segment. Past events grey, the next one on a 0x222222 rounded highlight. Finish block below (n96 value).
27. **Finish sub line only looks ahead:** "Xh Ym before sunset" when the finish is in daylight, otherwise "Xh Ym before
    sunrise" (time left to eat, dry, sleep). Never "after ...", always grey (`SunTimes.beforeText`).
28. **Night texts must mean something:** at night show the next sunrise ("Sunrise 8:28 · in 10h"), not "After dark".

## Typography
- Condensed, tabular-figure sans font for numbers (Barlow Condensed, OFL), pre-rendered as bitmap fonts for Connect IQ.

## Climb display (future screen, replaces ClimbPro)
- Karoo "Climber" splits the climb into about 100 m segments, each coloured by average gradient, with distance and
  elevation to the top. Known weakness: gradient accuracy is noisy at 100 m resolution, so smooth the data.
- Target: a minimal profile of the current climb, coloured segments, two big numbers (to top: distance, elevation).
