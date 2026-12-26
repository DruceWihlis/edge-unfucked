# Roadmap

Done so far: climbs on Route (found by the server: list, one screen per climb, opens by itself); Route, Heart and Daylight in the Connect IQ Store; elevation profile through QR
pairing; surface band + SURFACE strip on Route (server: FOSSGIS Valhalla, Overpass fallback); foreground route polling
(route within seconds, to be confirmed on a real Edge); three redesigned screens; wind, rain and temperature on every
screen; Edge battery at the finish on Daylight (setting "Show battery"); phone battery on Daylight with our Android app; Daylight v3 with a speed bar and one battery bar; Daylight blocks switchable in the settings; off route warning curtain;
[field guide](features.md).

Start here for the next session: [handoff.md](handoff.md).

Next:

- **Bug: gravel shown as asphalt** (ride of 26 Dec 2026, over 1 km on the descent after the climb; the route says 99 % asphalt). Likely:
  the road has no `surface` tag in OpenStreetMap, then Valhalla assumes paved and we show it as a fact. First step, with the GPX of
  the ride: `python3 server/tools/surface_probe.py ride.gpx <from km> <to km>` prints what is known about each road and what is only
  assumed. Then: ask for the raw tags of the roads as well, and never show an assumed surface of a small road as asphalt. The same
  in the Android app (`Surface.java`).
- **Phone signal next to the phone battery** on Daylight: network (5G, 4G, H, none) and strength, from the Android app.
- **The Edge restarted by itself** on the ride of 26 Dec 2026. Look at `GARMIN/Apps/LOGS/CIQ_LOG.YML`: was it one of our fields?
- README: pictures of a real ride, Garmin's own screens next to ours. Taken by the rider on 26 Dec 2026, on the same piece of road.
- Ride with 0.8.0 on a real Edge 1050: the phone battery on Daylight and the Android app.
- README: Garmin vs Unf*cked comparison from a real ride.
- Confirm on a real Edge 1050: the QR is asked only once per route, the off route curtain (draw speed, pause frame), Resume near the start.
- Confirm on a real Edge 1050: the foreground poll (route arrives within ~10-20 s after the upload; log lines `fg-routes code=200`).
- **Everything on the phone, without the QR** (branch `feature/phone-app`, [how it works](phone-app.md)). Written, not tried on a real
  phone and Edge. First check: does the Route field get the routes through 127.0.0.1, in the foreground and in the background?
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
