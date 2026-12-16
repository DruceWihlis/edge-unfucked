# Roadmap

Done so far: Route, Heart Rate and Daylight (now "Day & ride") in the Connect IQ Store; elevation profile through QR
pairing; surface band + SURFACE strip on Route (server: FOSSGIS Valhalla, Overpass fallback); foreground route polling
(route within seconds, to be confirmed on a real Edge); three redesigned screens; wind, rain and temperature on every
screen; Edge battery at the finish on Day & ride (setting "Show battery"); [field guide](features.md).

Next:

- README: Garmin vs Unf*cked comparison from a real ride.
- Confirm on a real Edge 1050: the QR is asked only once per route, the "Off route" label, Resume near the start.
- Confirm on a real Edge 1050: the foreground poll (route arrives within ~10-20 s after the upload; log lines `fg-routes code=200`).
- Pairing without the QR.
- Smoother profile drawing on the 16-bit display.
- Upload by route link instead of a GPX file.
- New data, in this order:
  1. Own ClimbPro: climbs found on the server, current climb on the Edge (Climbfinder / Karoo style).
- Batteries screen: one page with the battery of everything the Edge sees (the Edge, power meter, heart rate strap,
  radar / lights, shifting, tyre pressure; phone, watch, inReach, headphones if reachable). First check what the SDK
  can read: ANT+ sensors give a coarse status (good / low / critical) through the common battery page; phone and
  Bluetooth devices are likely out of reach.
- Later: water and shops along the route; wind along the rest of the route.
- Postponed until a power meter: stamina screen ("will I make it to the end?", ENOUGH / TIGHT / EASE OFF; heart rate
  alone is likely too weak) and a power screen.
- Other Edge models.
- Rename "Daylight" to "Day & ride" in the Connect IQ Store (the app id and file names stay).
