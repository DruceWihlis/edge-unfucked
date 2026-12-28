# Where your data goes

Garmin doesn't let apps read the elevation or the surface of a route, so we work them out from your GPX: the Android app does it
on the phone, for everyone else a [small server](../server/README.md) does.

- **The server** never stores the GPX file. It keeps the route name, a compact profile, the climbs, a surface summary and a
  rough 49-point outline, and deletes them after 30 days or when you press the button. Every Edge sees only its own routes.
- **Surface:** the app or the server sends the line of your route (no name, no account, no device id) to public OpenStreetMap
  services: [FOSSGIS Valhalla](https://valhalla.openstreetmap.de/) and, as a fallback, [Overpass](https://overpass-api.de/).
- **Rain:** the Edge sends its approximate position (about 1 km) through your phone to Open-Meteo.
  Weather data by [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0).
- **Phone signal and battery** never leave your phone and your Edge.
- **Heart rate from the watch** (off until you switch it on) goes from the watch through your phone to your Edge, over Bluetooth. The app does not
  store it; your Edge records it in the ride as from any heart rate sensor. While it is on, the phone is visible nearby as a heart rate sensor.
