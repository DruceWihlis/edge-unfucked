# Release notes: v0.5.0 (previous: v0.4.0, 2026-12-17)

Everything below the line is the GitHub release text. Not ridden with yet: checked in the simulator, installed on an Edge 1050.

## Unf*cked 0.5.0: climbs, and a screen you can't miss when you're off route

**Climbs** (Route)
- New: every climb of your route, found automatically from the GPX (80 m of gain or more, 500 m or longer, 3 % or steeper on
  average).
- The climb you are on: its profile in grade colours, distance to the top, climbing left, how much of it is done, and the grade
  of the next 2 km. Opens by itself 300 m before the climb and closes 200 m after the top.
- The list: the whole route with every climb on it, and distance to the start, length, gain and average grade for each. Tap one to
  open it, also long before you get there.
- One bar at the top, ROUTE | 10 CLIMBS | #5, in the same place on all three screens, with a tap area big enough for gloves.
  The graphic and its base line stay where they are when you switch.

**Profile colours**
- New limits: 2 / 5 / 8 / 12 / 18 %. Red starts at 12 % and pink at 18 % (it was 8 and 11), so a hard climb and a brutal one no
  longer look the same. A short steep piece keeps its colour on the route profile instead of being averaged away.

**Off route** (all three screens)
- The whole screen turns brown, with a yellow OFF ROUTE label and thin yellow lines. It replaces the small yellow pill. Nothing is
  covered and nothing moves; the lines hide while the ride is paused, when Garmin draws its own frame.

**Getting the route onto the Edge**
- The checklist is three steps now: Phone, Route, Elevation, with plain words for what is missing.
- It no longer jumps back a step, and no longer asks for the QR before it has looked for your route.
- The QR is a fifth bigger, on a white card with round corners.
- The QR screen asks the server at once. It used to show an old error with a 5-minute countdown.
- Uploading the same GPX again replaces all its data on the Edge.
- New in the Route settings: "Reset Unf*cked route data", for when you are stuck with an old route.

**Small things**
- The three screens are called Route, Heart and Daylight, everywhere: on the Edge, in the docs and on the files. (Heart was "Heart
  Rate", Daylight was also called "Day & ride".)
- Your position on the profile is one dashed line that runs through the surface band; the white dot is gone.
- Daylight: the stopped time stands under the grey end of the riding bar.
- The wind arrow keeps its distance from the number.

**License**
- From this version on: PolyForm Noncommercial 1.0.0. Free for riding, hobby projects, clubs and research; commercial use needs a
  separate license. Versions up to 0.4.0 stay under MIT.

**Good to know**
- Routes uploaded before this version may have no climbs, or less precise ones. Upload the GPX again.

Install: copy the three `.prg` files below to `Internal Storage/Garmin/Apps` (sideload). The Connect IQ Store gets this version later.
