# Routes on the phone

The Android app does what the server does, for its own rider. The server and the QR stay for iPhone and for riders without the app.

```
GPX (Komoot, a file) -> app: profile, climbs, track -> one JSON file per route on the phone
                             surface: OpenStreetMap services, once per route
Edge, Route field -> Garmin Connect -> http://127.0.0.1:27615/v1/routes -> the app
```

## On the phone (`android/`)
| File | Job |
|---|---|
| `Gpx`, `Profile`, `Surface` | the same results as `server/gpxprofile.py` and `server/surface.py`; every build compares them (`android/test/golden.py`) |
| `RouteStore` | the files, and the reply for the Edge: the format of the server, at most 4500 bytes, the newest routes first |
| `Routes` | the one store of the app and the thread that looks up surfaces |
| `BatteryServer` | `GET /battery` and `GET /v1/routes` on 127.0.0.1 |
| `MainActivity`, `Screens`, `ProfileView` | the screens; the profile has the colours of the Edge (`Shape` = `RouteShape` + `ClimbNav`) |

- Changing the maths in Python means changing it in Java too: the build fails until both agree.
- About five routes fit into one reply. The others stay on the phone; **Put it on my Edge** moves one to the front.
- The GPX is not kept. While the surface is missing, the thinned out track is kept to try again.

## On the Edge (`app/pairing/PhoneApp.mc`, `RouteFetcher.mc`)
- The reply of the app has `"app":1` once the rider has added a route to it. From then on the Edge asks only the app. If the app does not
  answer, the Edge keeps the routes it has; it never falls back to the list of the server, which would replace them.
- `"app":0` (the app is there only for the battery) or no answer: the server, as before. The app is looked for only from the foreground,
  three times and then on every 6th fetch, so riders without it lose nothing.
- With the app there is no QR and nothing to tap. The Elevation row says "add it in the app" or "open the phone app".
- Back to the server: **Reset Unf*cked route data** in the settings of the field, and no routes in the app (a new install).

## Not tried yet
1. Everything on a real phone: the screens ran only on a stand-in for Android.
2. The Route field: written without the Connect IQ SDK at hand. Run `make test` and `make route` first.
3. Does the background of the Edge get an answer from 127.0.0.1? Daylight asks from the foreground only.
