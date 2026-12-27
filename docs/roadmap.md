# Roadmap

Done so far: climbs on Route (found by the server: list, one screen per climb, opens by itself); Route, Heart and Daylight in the Connect IQ Store; elevation profile through QR
pairing; surface band + SURFACE strip on Route (server: FOSSGIS Valhalla, Overpass fallback); foreground route polling
(route within seconds, to be confirmed on a real Edge); three redesigned screens; wind, rain and temperature on every
screen; rain screen and rain ahead on the route; surface of the whole route; the phone app with battery, cellular signal and routes without QR; Edge battery at the finish on Daylight (setting "Show battery"); phone battery on Daylight with our Android app; Daylight v3 with a speed bar and one battery bar; Daylight blocks switchable in the settings; off route warning curtain;
[field guide](features.md).

Next:

- **Release blocker: Route is almost out of memory.** A normal build uses 114 KB of 127 KB before a route is loaded (0.8.0: 91 KB),
  measured in the simulator. The demo build crashes (Out Of Memory) on `climbs-flat` with `GPX=tools/testdata/flat_70km.gpx`.
  On the Edge a route or a reply with routes comes on top.
- **Release 0.9.0**: the rider's last look at the screens, then GitHub release, route server deploy (new surface matching) and the
  Connect IQ Store ([notes](release-notes/0.9.0.md)). After installing, share a route again to get the fixed surface.
- Check on the real Edge: phone signal on all three fields, a route added in the app mid-ride, the app's routes in the background,
  Resume near the start, free memory of Route.
- README: pictures of a real ride, Garmin's own screens next to ours (taken on 26 Dec 2026, same piece of road).
- Smoother profile drawing on the 16-bit display.
- Upload by route link instead of a GPX file.
- **One effort screen: heart rate, power and stamina** (the power meter is on its way). Heart grows into it, so the number of
  screens stays at three: Route, effort, Daylight.
  - Power: the numbers of the power meter.
  - Stamina, long and short: long = "will I make it to the end?" (ENOUGH / TIGHT / EASE OFF), short = what is left for a hard
    effort right now.
  - Blocks switchable in the settings, as on Daylight. Without a power meter it stays the Heart screen of today.
  - First step: work out the structure (what fits on one page). Two or three screens only if one gets too crowded.
- **Varia light screen: only if it can switch the light.** Mode (Solid, Peloton, Night Flash, Day Flash, Off) and battery on one
  clear page. First ride with the [test field](varia-test.md): does the RearVue 820 answer and obey? If it does not switch, the
  screen is dropped. The radar stays Garmin's: its side bar cannot be changed, and with secure Bluetooth a field gets no cars.
- **RAIN on a real Edge** (the screen behind the status row, data from Open-Meteo): does the request get through, is the forecast right,
  does the Edge pass on a tap this low, is the memory of Route enough (findings.md)?
- **The rain you will meet**: the forecast for each part of the route at the time the rider gets there, as a band under the surface band
  on Route; the rain of the day next to the finish on Daylight. Mockups under way. Mind the memory of Route.
- Batteries screen: one page with the battery of everything the Edge sees (the Edge, power meter, heart rate strap,
  radar / lights, shifting, tyre pressure; phone, watch, inReach, headphones if reachable). First check what the SDK
  can read: ANT+ sensors give a coarse status (good / low / critical) through the common battery page; phone and
  Bluetooth devices are likely out of reach.
- Other Edge models.
- Last: water, shops and toilets along the route.
