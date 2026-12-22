# Roadmap

Done so far: climbs on Route (found by the server: list, one screen per climb, opens by itself); Route, Heart and Daylight in the Connect IQ Store; elevation profile through QR
pairing; surface band + SURFACE strip on Route (server: FOSSGIS Valhalla, Overpass fallback); foreground route polling
(route within seconds, to be confirmed on a real Edge); three redesigned screens; wind, rain and temperature on every
screen; Edge battery at the finish on Daylight (setting "Show battery"); phone battery on Daylight with our Android app; Daylight v3 with a speed bar and one battery bar; Daylight blocks switchable in the settings; off route warning curtain;
[field guide](features.md).

Next:

- README: Garmin vs Unf*cked comparison from a real ride.
- Confirm on a real Edge 1050: the QR is asked only once per route, the off route curtain (draw speed, pause frame), Resume near the start.
- Confirm on a real Edge 1050: the foreground poll (route arrives within ~10-20 s after the upload; log lines `fg-routes code=200`).
- **Everything on the phone, without the QR.** The Android app grows into the full app: share a GPX to it, it works out elevation,
  climbs and surface itself, and the Edge fetches the route from the phone the way it fetches the phone battery. No QR, no pairing, no
  server. The server and the QR stay for iPhone and for riders without the app. First check: does a whole route fit through 127.0.0.1?
- Smoother profile drawing on the 16-bit display.
- Upload by route link instead of a GPX file.
- Batteries screen: one page with the battery of everything the Edge sees (the Edge, power meter, heart rate strap,
  radar / lights, shifting, tyre pressure; phone, watch, inReach, headphones if reachable). First check what the SDK
  can read: ANT+ sensors give a coarse status (good / low / critical) through the common battery page; phone and
  Bluetooth devices are likely out of reach.
- Later: water and shops along the route; wind along the rest of the route.
- Postponed until a power meter: stamina screen ("will I make it to the end?", ENOUGH / TIGHT / EASE OFF; heart rate
  alone is likely too weak) and a power screen.
- Other Edge models.
