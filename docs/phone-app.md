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
| `BatteryServer` | `GET /battery` and `GET /v1/routes` on 127.0.0.1; for the watch `GET /v1/courses` and `GET /v1/course/<key>.fit` |
| `WatchCourses`, `Course` | the newest 5 routes as FIT courses for the watch app (`app/watch`), one file each ([research](research/course-cleanup.md#next)) |
| `MainActivity`, `Screens`, `ProfileView` | the screens; the profile has the colours of the Edge (`Shape` = `RouteShape` + `ClimbNav`) |

- Changing the maths in Python means changing it in Java too: the build fails until both agree.
- Only a few routes fit complete into one reply. The rider ticks which ones; the others stay on the phone (**Put it on my Unf\*cked screen**).
- The GPX is not kept, only the FIT course made from it. While the surface is missing, the thinned out track is kept to try again.

## On the Edge (`app/pairing/PhoneApp.mc`, `RouteFetcher.mc`)
- The reply of the app has `"app":1` once the rider has added a route to it. From then on the Edge asks only the app. If the app does not
  answer, the Edge keeps the routes it has; it never falls back to the list of the server, which would replace them.
- `"app":0` (the app is there only for the battery) or no answer: the server, as before. The app is looked for only from the foreground.
- `GET /battery` carries `rv`, the version of the list the Edge would get (only with routes kept in the app). Route asks it every 10 s
  while on screen and fetches the list when `rv` differs from the stored one, so a route added mid-ride arrives in seconds.
- With the app there is no QR and nothing to tap. The Elevation row says "add it in the app" or "open the phone app".
- Back to the server: **Reset Unf*cked route data** in the settings of the field, and no routes in the app (a new install).

## Not confirmed on the road yet
1. A route added mid-ride, on a real Edge.
2. Does the background of the Edge get an answer from 127.0.0.1?
