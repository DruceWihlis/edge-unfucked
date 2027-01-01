# Roadmap

Done so far: climbs on Route (found by the server: list, one screen per climb, opens by itself); Route, Heart and Daylight in the Connect IQ Store; elevation profile through QR
pairing; surface band + SURFACE strip on Route (server: FOSSGIS Valhalla, Overpass fallback); foreground route polling
(route within seconds, to be confirmed on a real Edge); three redesigned screens; wind, rain and temperature on every
screen; rain screen and rain ahead on the route; surface of the whole route; long routes within the field's memory; the phone app with battery, cellular signal and routes without QR; Edge battery at the finish on Daylight (setting "Show battery"); phone battery on Daylight with our Android app; Daylight v3 with a speed bar and one battery bar; Daylight blocks switchable in the settings; off route warning curtain;
[field guide](features.md).

Next:

- A ~400 km route takes ~2.4 KB of the 4500-byte reply, so only 1-2 routes reach the Edge and an older selected
  course may be left out (the app asks which to send, the server site does not). Idea: the field sends the Edge's distance to go and gets the fitting route first.
- **Heart rate from the watch** (branch `research/watch-heart-rate`): a ride with LiveTrack and the inReach before it goes to main, see the
  [open points](research/watch-heart-rate.md#probe-before-building-anything).
- Check on the real Edge: phone signal on all three fields, a route added in the app mid-ride, the app's routes in the background,
  Resume near the start, a long route with the climbs tabs.
- Too many courses on the watch and the Edge: list, swipe to delete, delete all, at most 5, from the Android app ([research](research/course-cleanup.md)).
  Routes come to the phone as GPX, the app hands them to the watch or the Edge. First: probe G1, may a second app use the file service next to Garmin Connect?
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
- Batteries screen: one page with the battery of everything the Edge sees (the Edge, power meter, heart rate strap,
  radar / lights, shifting, tyre pressure; phone, watch, inReach, headphones if reachable). First check what the SDK
  can read: ANT+ sensors give a coarse status (good / low / critical) through the common battery page; phone and
  Bluetooth devices are likely out of reach.
- Other Edge models.
- Last: water, shops and toilets along the route.
