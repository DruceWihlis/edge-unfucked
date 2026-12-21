# Release notes: v0.4.0 (previous: v0.3.0, 2026-12-16)

Published on GitHub 2026-12-17 (not in the Connect IQ Store yet). The fast route delivery has not been tried on a real Edge 1050 yet.

## Unf*cked 0.4.0: surface, faster routes, three new screens

**Route**
- New: the surface under your wheels. A colour band under the elevation profile covers the whole route, and a SURFACE
  strip shows the next 20 km (asphalt, cobbles, gravel, trail, unknown) with the length of each part.
  Surface comes from OpenStreetMap through the public FOSSGIS Valhalla service (Overpass as a fallback); the privacy page
  says exactly what is sent.
- Redesigned layout: elevation profile, one line (done %, highest / lowest point, time left), TO GO / TO CLIMB, SURFACE.
- Faster: while the Route page is open, the Edge asks the server every ~10 s, so a route you just uploaded should arrive
  within seconds instead of up to 5 minutes (the 5-minute background check stays as the fallback). Needs API level 6.0.3.
- No half-way state: with a route you get elevation and surface together; without it one line, "Tap to add elevation &
  surface", and the QR opens from there. The "Off route" pill shows on all three screens.
- Removed: the Route settings that hid Riding time / Daylight (those blocks moved to Day & ride).

**Day & ride** (the former Daylight screen)
- Riding time with the share you were moving; speed with AVG / SPEED / MAX and how far you are above or below average.
- Day strip with first light, sunrise, sunset, last light, and the estimated finish with "before sunset".
- Battery: the charge now and the charge expected at the finish (white / yellow when tight); if it won't last, the time
  left in red with "not enough to finish"; CHARGING while charging. Drain measured over the last hour; setting "Show battery".

**Heart**
- Layout aligned with the other screens (equal gaps, one text style).

**Server**
- Surface lookup in the background with retries and fallback; the reply stays under the size budget.
- The route page says the surface is being looked up; privacy text names the public services.

**Under the hood**
- Test suites pruned and faster (server 132 -> 126 tests, 13.6 s -> 2.5 s; Monkey C 95 -> 93 tests, ~26 s -> ~19 s).
- Docs and screenshots refreshed.

Install: the three `.prg` files below (sideload), or the Connect IQ Store once the update is approved.
