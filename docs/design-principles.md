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
1. **Numbers first.** The value fills the tile; the label is small and quiet; the unit is smaller than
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
8a. **One text style on all screens.**
    - A *label* (the name of a value, above it or at the left of its row) is all caps: "TO GO", "RIDING TIME", "HEART
      RATE", "FIRST LIGHT". Zone names ("THRESHOLD"), the codes Z1..Z5 and the setup title are labels too.
    - A *note* (small secondary text, s22) is a number first, then a lowercase word: "23.0 km ridden", "9m stopped", "120
      avg"; parts are joined with " · ". A note without a number is lowercase too ("steady, comfortably hard").
    - Notes are completely grey (`Gfx.SUBTLE`), numbers included. White is for what is happening now; the one exception
      is the finish, which is cyan.
    - avg / max are always lowercase and grey, on every screen. Units are lowercase (km, m, bpm, km/h).
    - Messages, states and buttons are sentence case: "No route", "Tap to add elevation & surface", "Off route", "Skip", "Done".
8b. **The number always comes first, the words after it. No exceptions, in every note, line and message with a number.**
    Wrong: "starts in 38.3 km", "max 11%", "avg 18.5", "in 300 m", "next climb in 8.0 km", "empty in 56 min".
    Right: "38.3 km to start", "11% max", "18.5 avg", "300 m to start", "8.0 km to climb 4", "~56 min left".
    One exception: "of 6.2 km" right under the number it belongs to (TO TOP, GAIN LEFT).
    Before writing any text with a number, read it back: if a word stands before the number, turn it around.
8c. **Pills and buttons look the same everywhere** (the tab bar, ▲ UP / ▼ DOWN): same height (34 px), corner radius and
    inner padding, and the same 24 px gap to the screen edges (rule 11). The tab bar is full width (x 24..456).
8d. **A process ends with an ellipsis.** Text about something that is going on right now and ends by itself gets the single
    character … (U+2026), no space before it: connecting…, loading…, waiting for GPS…, charging…. No ellipsis for a state
    (not connected, no server), for something the rider must do (tap for QR, open the phone app), or when a number already
    shows the progress (~20 min to forecast, ~50 min to full). Applies to the Edge, the phone app and the website.
9. **Icons are filled, not outlined:** flag = pennant (`Gfx.ICON_FLAG`), climb = two solid peaks (`Gfx.ICON_MOUNTAIN`).
10. **Progress as bars.** Thin progress bars for route and climb completion.

## Layout
11. **Garmin overlays eat pixels: design around them, always.** Garmin draws over full-screen fields: the pause frame
    on all edges (red = manual pause, amber = auto-pause) and the page-swipe indicator at the bottom. They appear
    often, so these pixels are unusable on every screen: no text, numbers or markers within `Gfx.SAFE_L` / `Gfx.SAFE_R`
    (24 px) of the sides or below `Gfx.SAFE_BOTTOM` (y 768, bottom 32 px, taken from the device; do not waste more).
    Full-bleed decorative graphics (profile fill) may reach the edges, and so may the rider marker on the elevation
    profile (a dashed line, no dot): it stands exactly on the profile line at x = fraction * 480 and may be cut by the
    screen edge (a clamped marker hangs in the air at the start and freezes at the end). Never re-layout when overlays appear or
    disappear: the layout is static (no jumping UI).
11a. **Equal black gaps on every screen.** The free black space is shared equally between all blocks of a screen,
    including the gap between the last block and the status row (clock + weather): no block may sit tight on the
    status row. Measure from the last ink of one block to the first ink of the next (`tools/ink_rows.py`); gaps inside a
    block stay clearly smaller than the gaps between blocks. The top margin is the minimum on every screen (no extra
    black above the first block: the Edge bezel is black anyway): text from y 24 (pause frame). Exceptions: the
    Route graphic box (rule 20a) leaves room for the tab bar above it; all screens start at y 27
    (`RouteLayout.FIELD_TOP`), under the pause frame; Daylight
    with SPEED or RIDING TIME off counts the top as one of the equal gaps (rule 26a). The layout depends only on the settings (and on
    Daylight on whether the phone is in use, rule 26c), never on the ride state: the riding block keeps the room of the EST. FINISH flag also without a course.
11b. **Label / value / note = one block with equal inner gaps.** In a block made of a label, a big value and a note
    (TO GO, TO CLIMB, ESTIMATED FINISH, BATTERY, HEART RATE, ...) the gap from the label (incl. its icon) to the cap top
    of the value equals the gap from the value's baseline to the top of the note, measured on the ink
    (`tools/ink_rows.py`), about 16 px. Two blocks side by side share all three baselines. If a value has to step down
    to fit its half, both halves step down together, so the blocks stay level and the gaps stay equal. Text length never
    changes the vertical spacing.
12. **Clock on every screen, same place:** bottom centre just above the safe line (`Gfx.CLOCK_BASE`), grey `0x9a9a9a`,
    36 px. Screen content ends above y 728.
12a. **Status row = clock + phone signal + weather + wind, same on all screens:** `14:28  <icon> 12° 8–15°  <arrow>28`, built right to
    left from x 456, no separator dots, gaps of 17 px (8 between temperature and range). Temperature and wind are n36, the
    low-high range is grey n28. The wind block is a filled notched arrow + km/h (rounded, white, no unit). The arrow shows
    where the wind blows TO relative to the rider: up = tailwind, down = headwind, in 10 degree steps. Its colour is the
    component along the ride: tailwind >= 8 km/h green, headwind >= 8 km/h red, else white; a colour once shown stays until
    the component is below 6 (no flicker). Wind known but no heading yet: a small white ring. No wind data: the row without
    the block; no temperature: `--°`. No rain in the row: rain has its own places (12b). If the row would come closer than
    16 px to the clock (measured with "00:00"), low and high become a small column (high above low); data is never dropped
    and nothing overlaps (demo `wind-long`).
12b. **RAIN screen: a tap on the weather in the status row** (y >= 728, x >= 120: everything right of the clock) of Route, Daylight or Heart, or on the RAIN block
    of Daylight, opens it; BACK (the button of the SURFACE screen, rule 21a) closes it; the status row stays under it. Not
    on the setup screen, not in small fields; on Route a climb screen that opens by itself closes it, and it is never open
    together with SURFACE. Little text: no title, no update time, no headline, no unit, no temperature per hour. TODAY and
    TOMORROW, each: the label, 14 px after it the day's temperature range in grey ("7–11°", nothing when unknown), and at
    the right the one fact about that day. Today, over the next 12 h: cyan "~1h 30m to rain" (rule 22c) / "light rain
    now" / "rain now" / "heavy rain now", grey "dry" when the known rest is dry. Tomorrow: cyan "6:00-11:00 rain" (one wet
    run) or "rain 15 of 24 h" (several runs: the wet hours), grey "dry" only when the whole day is known (partly known and dry so far: nothing). Nothing
    known: "no forecast". Two charts of the same scale over the full width (18 px per hour), small ticks at 6, 12, 18 h and
    only "00:00", "12:00", "24:00" under them. The two days are the same shape; the gap above TOMORROW equals the gap above BACK. Levels: light < 2.5 mm/h `0x33ccff`, rain < 7.5 `0x0a5cff`, heavy
    `0xff2d95`; under 0.1 mm is dry (a grey dash). Bar 130 px * sqrt(mm / 10), at least 6, 10 mm and more is full. The peak
    of each wet run is written above it, the highest of the day with its unit ("2.4 mm", the unit in the colour of the number). Hours without data are hatched with "N/A". Without real millimetres (Garmin's
    conditions only, nominal 1 / 4 / 9 mm) there are bars but no numbers.
12c. **Rain ahead on the route** (Route screen only, not on the climbs screens): over the whole graphic box, to the right of
    the rider, diagonals rising to the right mark where the rider will meet rain: the hour of a place = now + its distance
    / the average speed including stops (5 m/s while unknown), the forecast is the one of the rider's place. So the hatched
    part moves as the rider gets faster or slower. Level colours, no outline: light 2 px every 22 px, rain 3 px every 14,
    heavy 4 px every 9; the phase is fixed (no flicker). The rider line and the surface band stay untouched. In the grey
    line under the profile: cyan "~1h 30m to rain" (rule 22c; the time, not the distance), dropped below 12 px to a neighbour, nothing while it
    rains where the rider is. No rain: nothing at all. (`Rain.ahead`)

## Missing and uncertain data
    **The phone's signal** stands 18 px right of the clock: four filled stairs and the network in the clock's font ("5G",
    "4G"). White; yellow when weak (3G or 2G at any strength, or one stair); no signal = four dark red stairs, no words.
    It needs the Android app: asked every 10 s while the field is on screen and at once on return, never a pause over 30 s; shown only when the answer is under
    60 s old
    (`PhoneSignal`), else nothing. No room for the network: stairs alone.
    **Below zero** the day's low and high are always the small column, the warmer on top: a dash next to a minus is
    unreadable. The RAIN screen writes "-15° -10°" then.

13. **Show "--", not garbage.** Missing data is explicit and calm. Every screen must look right in the "start of ride /
    data not loaded yet / server unreachable" state; check it on every change and new feature (demo scenario +
    screenshot).
14. **Never show a profile that is not this route's.** Better nothing than a lie. A profile (server, setting, baked) is
    used only if its length matches the active course within 5%; no course or no match means no profile ("No route" or
    a plain progress bar). No route means no finish estimate either.
15. **One approximation sign: a single tilde "~"** (never the double-tilde sign), always tight. In big values it is
    drawn in the unit font (u44; the sub font was too small to read), top-aligned with the numeral ("~69 km"); in text
    it is plain ("~15:50 finish").

## Time and estimates
16. **Time formats.** Ride timer always with seconds: `MM:SS` under an hour (`01:22`), then `H:MM:SS` (`1:24:05`)
    (`Fmt.timer`); from 10 h on the numeral steps down n72 -> t60 -> t52 to fit. Clock: `H:MM`.
17. **Day scales cover the full 24 h** (00:00 left / start, 24:00 right / end), so night riding shows its real share.
    The whole scale is drawn at full colour (the past part is not dimmed); only the "now" cursor marks the current time.
18. **Finish estimate = whole-ride average including stops** (not the instant speed, which would jump on climbs and at
    lights). Label "Estimated finish", never "at current pace".

## Route screen
19. **Route states.** Without a matched route the profile area shows exactly one of: the checklist of rule 29 (never an
    anonymous spinner), or one grey line "Tap to add elevation & surface" (tappable, course or not, paired or not), or
    nothing (build without a server URL). No "No route" / "No elevation for this route" texts. Matched: profile + "NN% done", or "<X> km to route" before the rider
    reached it (marker at the start). **A course without server data shows no progress bar and no "% done"**: only one grey
    hint line. Two states only: a route with server data (profile + surface) or the hint. Off the course the profile stays and the rider marker freezes at the last
    on-course position (the Off route look, rule 25). The position on the profile is the position on the matched route (length -
    distance to go), never the odometer. The marker is the point of the profile line at that fraction (y interpolated
    between the two neighbouring samples) and the ridden grey part ends exactly under it (`RouteShape.pointAt`).
    One exception to "length - distance to go": on a road the route uses twice (out and home) the Edge may take the other pass when
    the rider is a few metres beside it. A jump that cannot have been ridden is ignored while the rider still is where he was
    (`RouteMatch.keepPlace`); the place then goes on with the odometer.
20. **Route = three blocks with equal gaps:** profile (with the surface band) + done line, to go / to climb, SURFACE,
    then the status row (rule 11a). The riding time + speed block and the daylight strip live on Daylight. Without
    surface data (no `s` for the matched route, no match) there is no SURFACE block; the profile keeps its place and the two
    remaining blocks share the space. Check with `tools/ink_rows.py shot.png`.
20a. **No jump between ROUTE | n CLIMBS | #k.** All three screens draw the same full-width tab bar (x 24..456, y 26..60, three
    segments of 144 px; the screen you are on is filled; tap zone = the strip above the graphic, split at x 168 / 312). The graphic of all three screens (route profile, climb wedges, one climb)
    stands in one box, y 79..321 (`RouteLayout.PROFILE_TOP` / `PROFILE_H`), with the same base line; the route profile and
    the wedges also share the x axis (0..480), so the rider line stays put. Only what is under the box changes.
    The route profile stands for at least 200 m of height (`RouteShape.MIN_SPAN`): a flat route must look flat. Rare situations: [edge-cases.md](edge-cases.md).
21. **Surface = colour + hatching, never grey on grey.** asphalt ultramarine `0x3d5cff`, cobbles orchid `0xb47cff`,
    gravel peach `0xe8a58a`, trail rust `0xc0612b`, unknown hatched grey. A band 10 px high under the profile (same x axis
    as the profile, 8 px black above it) shows the whole route; the same band stands under the climb wedges (the whole route) and
    under one climb (only that climb, stretched over its width), and the rider line runs on through it. The SURFACE strip (30 px, always a 20 km scale from the
    rider, 2 px black between pieces, short pieces keep their true width, at least 4 px) shows the next 20 km. The km
    inside a piece only if it fits (text + 10 px): the rest of the current piece, the full length of the others. The
    category name (s22 grey, left edge of the piece) under a piece only if it fits (name <= piece + 6 px), never
    overflowing. Where the road goes on, the last 56 px fade to black (slices, no alpha on the Edge); where the route
    ends inside the window the strip stops there and a cyan finish flag follows. Names in text: asphalt, cobbles,
    gravel, trail, unknown.
20b. **The colour of a whole climb** (bar in the list, wedge in the strip; not the pieces inside a climb) is the harder of
    two: its average grade (the colours of the profile: from 2 / 5 / 8 / 12 / 18 % lime, yellow, orange, red, pink) and its
    size, length x average grade (the score of Garmin ClimbPro and Strava = gain in m x 100: above 8000 lime, 16000 yellow,
    32000 orange, 64000 red, 80000 pink, else green). So a long climb is not green just because it is gentle
    (`ClimbNav.climbIdx`).

    | Climb | Gain | Colour |
    |---|---|---|
    | 0.6 km at 19 % | 114 m | pink (a steep wall) |
    | 1.1 km at 11 % | 120 m | orange |
    | 2.7 km at 3 % | 80 m | lime |
    | 3.0 km at 6 % | 180 m | yellow |
    | 6.2 km at 6 % | 374 m | orange |
    | 9.0 km at 7.4 % | 666 m | red |
    | 20 km at 4 % | 800 m | red |
    | 13.8 km at 8.1 % | 1120 m | pink |

20c. **One climb screen, two looks.** *Being ridden* (from 300 m before the start to the top): the ridden part grey, the
    rider line, "21% climbed" / "200 m to start" top left inside the graphic (a climb is low there; the text stands on black,
    so a steep start only loses its corner and the rider line begins under it), TO TOP (with the white flag: something on the way; cyan is the end of the
    route) and GAIN LEFT, GRADE % = the next 2 km and, as the second row of the same block (rows 72 px apart), SURFACE KM
    of the same 2 km on the same scale, its names under the pieces as on Route. Where the top is inside the 2 km both strips end
    there, each with its own white flag; the km in the pieces count only to the top. The 10 px band of the whole climb stays under the profile.
    *Any other climb*, ahead or done alike: full grade colours, no rider line, two pairs of numbers: LENGTH / GAIN and
    AVG GRADE / MAX GRADE (same size, no notes); top
    left "2.5 km to start", or once done a green tick and "climbed". Grey for a done climb is for the list and its strip only.
    **Reaching the top ends the live screen**: back to the route, also when it was opened by hand; no screen of zeros.
    The position is held against GPS noise (50 m back changes nothing). The next climb's screen opens as usual.
21a. **The surface of the whole route is one tap away.** The SURFACE KM block says what most of the route is ("99% asphalt", grey, right)
    and a tap opens the SURFACE screen: the route length, one strip of the road from start to finish (in route order, the dashed rider
    line on it), a row per category, always in the same order, headed SMOOTH TO ROUGH (asphalt, cobbles, gravel, trail, unknown; never sorted by
    size; only the strip follows the road) (all five stay, so the screen is also the legend of the colours; absent ones grey), and BACK. A piece of a band or of this strip narrower than 4 px is not drawn (it reads as dirt), its
    neighbour goes on over it (`Surface.pieces`); the rows still count it. Under the surface band of the
    climbs screens the names stand by the rule of SURFACE (where they fit).
22. **Time left:** grey "~1h 26m left" right-aligned in the "49% done" line = shown finish minus shown clock (including
    stops). Hidden while the finish is unknown. Between the two stands only the way to the rain (12c).
22a. **A page opens in its default state.** What was opened with a tap and has BACK (RAIN, SURFACE, the day arc) closes as
    soon as the rider leaves the data page: coming back shows the screen under it (on Route the tab that was open, on
    Daylight the blocks). The Edge does not say so reliably: one missed draw counts as leaving (`EpField`).
22b. **One dashed line for "here / now"** on every screen (rider on a profile, on a surface strip, now on the rain chart):
    3 px, 8 on / 6 off, whole dashes only (`Gfx.dashes`), and it sticks out of its strip by the same above and below.
22c. **Time to rain is rough, rounded down, the same everywhere:** "<5 min", "~45 min" (steps of 5), "~1h 30m" (steps of 10,
    up to 3 h), "~4 h".
23. **Finish on the 24 h scales = a plain cursor** in the finish colour (always cyan, never red; a finish after midnight
    wraps to the left part of the scale), exactly the size and shape of the white "now" cursor (the Daylight strip). No flag, no label. The "Estimated finish" block is the right half of the riding row on Daylight (label EST. FINISH with the flag on its left,
    and the time, both cyan; "--" while unknown); only its notes are grey.
24. **Values fit their column.** Each value group (tilde + number + unit) must fit its column box ("TO GO": `SAFE_L`..232,
    "TO CLIMB": 244..`SAFE_R`); it is centred on the label and shifted into the box, and if still too wide the numeral
    steps down n108 -> n84 -> n72 (`Gfx.valueFit`). Check worst cases with demo `wide:1` ("~69 km" + "~2440 m") and
    `wide:2` ("123 km" + "3450 m").
    The climb screen (TO TOP / GAIN LEFT, LENGTH / GAIN) is never bigger than TO GO / TO CLIMB at that moment
    (`RouteView.togoK`), so the numbers do not jump when the tabs switch.
25. **Off route = warning curtain + badge** (`Gfx.offCurtain`, `Gfx.offBadge`). On all three full-size screens under the same
    condition (`RideModel.offRoute()`, not on the setup screen or small fields). The background stays black. 45 deg yellow
    stripes (rising to the right, 6 px pen, lines `x + y = k * 22`: 11 px yellow, 11 px black along a row) are drawn under all content: at the top they are full
    yellow for y 0..18 and fade out by y 132 in 6 px bands, at the bottom full for y 794..800 and fade out by y 766 in 2 px
    bands (decoration only, so allowed in the page-dot zone). Fade: `(1 - (d - P) / (L - P)) ^ 1.6`, d = distance from the
    edge. The full-bright plateau keeps the stripe tips cut by the screen edge (a fade from the very edge looks rounded).
    **Text in the stripes always stands on black.** Every label, note and small number that lies in the upper stripes
    (baseline above y 132, in practice the first line of a screen) gets a black backing (`Gfx.plate` / `Gfx.labelPlate`,
    radius 5), only while off route. This holds for every screen: the three main ones (Route, Heart, Daylight) and the ones
    with BACK (RAIN, SURFACE, the day arc), and for every new screen. The big numbers need none. Now: "HEART RATE";
    "SPEED KM/H" and the difference to the average (RIDING TIME / EST. FINISH when they are the top block); SURFACE and the route length; TODAY + range, the fact
    and today's peak numbers on RAIN; the numbers over the highest climbs of the list. Check every change with an off route shot.
    **"OFF ROUTE" never stands in the stripes: it takes a place that is there anyway** (`Gfx.offBadge`: yellow, 138 x 27, radius 5,
    black l23, the size of a filled tab). Route: the ROUTE tab becomes OFF ROUTE, filled yellow, or yellow letters while another
    tab is open; a route without climbs has no tabs, there the badge stands where that tab would be. Heart and Daylight: at the
    right end of the first label line; Daylight without SPEED and on the day arc: the same place at the top (in the middle of the gap above the first block
    only where that block starts too high). Not on the screens
    opened by a tap (RAIN, SURFACE). All screens start 14 px under Garmin's pause frame (y 2..13): `FIELD_TOP` 27. The curtain stays while the
    timer is paused. Nothing moves when the state changes. The Route screen may also say
    "<X> km to route" while the rider rides to the start.

## Setup screen (before the ride)
29. **Ask once, then stay quiet.** The setup screen opens by itself only until the rider has seen it: a code on
    screen for 5 s, or a tap on Skip or Done, counts as seen and is stored. After that it never opens by itself again:
    not when the field is reopened, not when a course is selected (that re-creates the field), not after a restart or a
    401 re-registration, and never once the timer has run. From then on the profile area (from the top down to the TO GO block) says what is going on and a tap on it opens the screen
    again (while the Edge is not paired this restarts the 1 h window; a paired rider's tap writes nothing, see 32). A matched profile always wins. While no route
    is matched it shows one of these (pure function `Steps.view`, unit tested as a table): the setup screen if open; without
    a server URL nothing (`VIEW_NONE`, not tappable); the one grey line "Tap to add elevation & surface" (`VIEW_ADD`,
    tappable) when on the course for 30 s with tracks stored and no match, when not paired and skipped or the 1 h window is
    over, after a paired rider's Skip, and when paired without a course; otherwise (a course is active, or not paired with
    the window open) the **checklist**. Paired always wins over an earlier Skip. A paired
    rider's Skip (`SetupModel.courseSkip`, memory only, nothing stored, fetching goes on) comes before all of these; it is
    cleared by a tap on the area, Done, a matched route and the end of the course (`RouteView.endCourse`).
    The checklist has three fixed rows (44 px pitch, l23, x 24..456, centred in the area) with fixed left words in every
    state: Phone, Route, Elevation (our data is "elevation"; "route" is Garmin's course; the same QR pairs the Edge and adds
    the GPX, so there is no Pairing row). A filled cyan dot alone means OK (no "OK" text). The first thing missing is
    current (blinking dot, white text), pure `Steps.currentFor`: no phone = Phone (a stored route still matches without it);
    else Route until the Edge knows the course and where we are (`RouteView._edge`: course active, position known, a
    distance reported; latched, it stays when the values flicker); then Elevation. With the phone there the step never goes
    back. A phone that was there counts as gone only after 5 s away in a row (`Steps.listPhone`; the QR screen and the
    fetching use the real value). The grey text at the right end (SAFE_R) shows only on the current row, seven texts in all:
    Phone "not connected"; Route "not selected" (no course), "waiting for GPS…", "loading…"; Elevation "no server" after a
    failed fetch, "waiting for GPX…" within 10 min of Done, then not paired: "tap for QR" with a fresh code else "loading…";
    paired: "loading…" until the server has answered since the Edge became ready (`_asked`, and the new routes matched),
    else "tap for QR". A tap opens the QR screen whatever the right text says (`Steps.tappable`, also when paired).
    While the field waits for the server (pairing, a route, the Edge ready but the server not asked yet, or the QR screen
    open without a code) it asks by itself every 10 s (30 s after a failure) from the foreground
    (`app/pairing/FgPoll.mc`, `RouteFetcher.mc`); a tap that opens the QR asks at once (`RouteApp.pollNow`). The QR screen
    never shows a failure older than the field's start or its last reopen. Skip and
    Done never claim success: Done only means "I scanned it, continue in the background" and fetching goes on for 1 h. The pairing rules are pure functions in `app/pairing/SetupLogic.mc`, the checklist in
    `app/pairing/Steps.mc`, both unit tested.
30. **Looks like the product.** Black, Barlow, the accent cyan for the caption, white main text, one grey for the rest;
    everything inside the safe area (rule 11). Order: caption, one line why, QR, code in big digits, site address, button.
30a. **Never offer a dead code.** The Edge stores the time of the last successful reply with the pairing info (`su` "at").
    A cached code and QR are shown only while that reply is at most 360 s old (`SetupLogic.codeFresh`), or a reply came in
    this run and fetches go on; an old entry without the time or a clock set backwards counts as stale. Otherwise the code
    is unknown: the existing waiting states show, the Elevation row says "loading…", and Skip is full width. A code on
    screen that goes stale disappears the same way; only a fresh code counts as seen. `paired` from the cache stays trusted.
    The server sends the QR (and the current unused code) also to a paired Edge; the same rule applies to it.
31. **QR for scanning, code as a backup.** Black modules on a white card with round corners, a quiet zone of 4 modules and an integer
    pixel size per module, as large as fits. Before a code exists the same layout shows one of three states (rows at
    y 414 / 448 / 482, same fonts): phone not connected = still ring, "Connect your phone" + "Bluetooth on, Garmin
    Connect open"; connected and waiting = spinner + "Getting your code…"; failed = still ring, "Couldn't reach the
    server", "4:32 to next try" (live countdown to the next allowed fetch) and a small grey "-104 error" with the real
    code. With a code on screen the bottom row has two buttons of the same height with a 24 px gap that belongs to
    neither tap area: Skip (grey, left) and Done (accent 0x33ccff, black text, right), and under them the grey line
    "Added the GPX? Tap Done" (without a code "Everything else works without it"). Before a code exists only a
    full-width Skip. Skip works in every state.
    No caption (the GPX brings elevation, climbs and surface); the title (b32) says "Scan and add your GPX" (code without a QR: "Enter this code on the site"),
    paired or not. A paired rider opens the same screen with a tap on the checklist, same buttons. Skip
    there is in memory only (see rule 29). It stays open across the 5 min fetch replies, closes with Done or when
    a route gets matched (a matched profile is never hidden) and never opens by itself. For a paired rider opening and
    Done write no skip / done / seen acknowledgement (those belong to pairing) and fetching never stops; it closes by
    itself only at the moment the state changes from unpaired to paired.
32. **Only our own taps.** Handle only taps on the DAYLIGHT and RAIN blocks and BACK of the arc screen (Daylight), the Skip / Done buttons  and on the profile area while it is tappable (not a matched profile), the
    tab bar, rows and pager of the climbs, the SURFACE block and BACK of its screen, the status row and BACK of
    the RAIN screen (rule 12b; while it is open nothing under it reacts)
    (return true); everything else returns
    false so Garmin's page controls keep working.
33. **Never log secrets or places.** No device token, pairing code, position or course name in any log line of a normal
    build. Normal builds print one line per state change and per fetch result: `EU t=<epoch> <event> code=<HTTP/CIQ
    code or -> phone=<0|1>`, `start` at launch and `step-<phone|match|routes>` for each change of the current
    checklist step.

## Daylight screen
26. **Four blocks**, order fixed (switching them off: rule 26a): SPEED KM/H (label, the speed in t60, a 0-60 km/h bar with the avg mark grey (cyan is the finish) and the max mark
    orange, "18.5 avg" / "52.4 max" under their marks; the difference to the average right of the numeral, centred on its cap height,
    `▲ 5.8 above avg` green, `▼ 4.3 below avg` red, `at avg` grey, nothing while stopped); RIDING TIME | EST. FINISH (same skeleton:
    timer, riding bar, "89% riding · 1h 24m total" / "9m stopped"; with a course the finish time in cyan on the right, the flag left of
    its label); DAYLIGHT (the 00:00-24:00 strip with the now cursor white, the cyan finish cursor and, when the
    battery dies before the finish, a red cursor at that time); BATTERY (label "BATTERY 71%" always, right a lowercase
    forecast `~34% at finish` / `~56 min left` / `~10 min to full` with a green bolt; one 18 px bar, hatched = used on the
    way; white ok, yellow tight, red hatched when empty, green charging). Between DAYLIGHT and BATTERY, as the second row of the DAYLIGHT block (60 px apart, like
    the two batteries), stands **RAIN**, only
    once there is rain data for today (then it stays for the ride): label, at the right cyan "~1h 30m to rain" / "rain now"
    or grey "dry" (next 12 h), and a bar of exactly the size of the day strip: wet hours in their level colours, hours
    without data hatched, the same now and finish cursors at the same x (no battery cursors). A tap on DAYLIGHT opens the
    arc screen (26a), a tap on RAIN the RAIN screen (12b).
26a. **Daylight blocks are switchable.** SPEED, RIDING TIME and BATTERY each have a setting (default on); DAYLIGHT is
    always shown, RAIN with its data. The order never changes; hidden blocks disappear, the others are drawn exactly as
    before and share the space: N blocks get N+1 equal gaps, from the screen top (y 0) to the status row, so the top gap is
    one of them; with SPEED and RIDING TIME on, the first block starts at FIELD_TOP like every other screen and
    the rest is shared (`RouteLayout.daylightTops`). **The arc screen** (`DaylightFull`): half-circle day arc
    with now / finish ticks and the big "SUN LEFT", right under it grey "9h 16m of sun today" and cyan "1h 27m before
    sunset", then the four sun times in one row (colour chip, label in caps, time; past ones grey). Opened by a tap it has
    BACK; with the three settings off it is the screen itself, without BACK. No ESTIMATED FINISH block: the finish time
    belongs to RIDING TIME; only the cyan tick stays on the arc.
26aa. **DAYLIGHT, RAIN, EDGE and PHONE are the same row:** label, 13 px, an 18 px bar; the triangles of 26b reach 5 px
    over it. The level at the finish on a battery bar has the same cyan triangle from below, without a label (the number is in
    "~34% at finish"); no forecast, or empty before the finish: none.
26b. **Triangles on the day strip and the rain bar** (15 x 10 px, half inside the bar, 2 px of black around): each has its side for good:
    now (white) and Edge empty (red) above, the finish (cyan) and phone empty (pink) below. So now and the finish never meet, and
    nothing changes sides when a warning comes. Two on the same side may overlap down to 11 px between the tips
    (`DayMarks.NEAR`), then the later one moves right; the earlier one is drawn whole. The arc of
    `DaylightFull` keeps radial ticks: now outside, finish inside. (`DayMarks`, arc: `DayTicks`)
26c. **Two batteries are one block, two layout modes.** *Phone not in use* (the app has never answered, five rides in a row
    without an answer, or a setting is off): one `BATTERY 71%` row, the free space shared equally. *Phone in use*: two
    identical rows, 60 px apart, `EDGE 71%` always on top and `PHONE 64%` under it, from the first frame and whatever the
    connection does. "Dies before the finish" is red for the Edge and pink
    (`GRADE[5]`) for the phone, bar, text and tick alike. The mode never switches while the timer runs or when it starts:
    the app is given up only after a ride's reset or when the field is opened again; the one live switch is one row -> two
    on the very first answer with no ride running.
    The PHONE row always says why there is no number. A reading younger than 10 min looks like the Edge row. Otherwise a
    grey note instead of the forecast, no tick on the day strip:

    | State | Label and bar | Note |
    |---|---|---|
    | No reading yet, first 90 s after opening (or after the connection came back, until the request is answered or fails, at most 90 s) | `PHONE --`, empty | connecting… |
    | Old reading, no phone connection | grey `PHONE 64%`, grey bar to 64 | not connected |
    | Old reading, connected | the same | open the phone app |
    | No reading, no phone connection | `PHONE --`, empty | not connected |
    | No reading, connected | `PHONE --`, empty | open the phone app |

    The connection must stay changed for 10 s before "not connected" and "open the phone app" swap. No forecast is made
    across a hole of 10 min or more in the readings. (`PhoneLink.state`)
27. **Finish sun line only looks ahead:** "Xh Ym before sunset" when the finish is in daylight, otherwise "Xh Ym before
    sunrise" (time left to eat, dry, sleep). Never "after ...". It stands right of the DAYLIGHT label, in cyan (the finish colour)
    (`SunTimes.beforeText`).

## Typography
- Condensed, tabular-figure sans font for numbers (Barlow Condensed, OFL), pre-rendered as bitmap fonts for Connect IQ.

## Climb display
- Built: the Climbs screens inside Route. Server rule and format: `server/README.md` (Climbs); guide `docs/features.md` (Climbs).
