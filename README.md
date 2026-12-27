# Edge Unfucked

[![tests](https://github.com/DruceWihlis/edge-unfucked/actions/workflows/tests.yml/badge.svg)](https://github.com/DruceWihlis/edge-unfucked/actions/workflows/tests.yml)

**Your $800 bike computer has the UI of a 2014 printer menu.** 🖨️

> [!TIP]
> **TL;DR** 🚴
>
> 1. **Get the 3 screens** for your Edge 1050 from the [Garmin store](#install) (or [straight from here](https://github.com/DruceWihlis/edge-unfucked/releases/latest)).
> 2. **Get the [Android app](https://github.com/DruceWihlis/edge-unfucked/releases/latest)** (don't want it, or on an iPhone?
>    [Scan a QR code](#without-the-app-qr-code) and our server does the job).
> 3. **Go ride.** Climbs, surface, rain ahead, daylight left: useful, beautiful, and nobody else puts it on your Edge like this.
>
> Love riding, hate setting up screens? Same. Everything is ready out of the box 📦

Nine numbers, all shouting at the same volume. Garmin builds great hardware and then ships *that* on it, year after year.
We got tired of waiting, so we fixed it.

Real screenshots from an Edge 1050 on a ride, and ours below them.

<table>
<tr>
<th>Route</th>
<th>Heart</th>
<th>Daylight</th>
</tr>
<tr>
<td align="center" colspan="3"><b>What Garmin ships</b></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/compare/garmin-route.png" width="240" alt="Garmin route screen"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/compare/garmin-heart.png" width="240" alt="Garmin heart screen"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/compare/garmin-daylight.png" width="240" alt="Garmin daylight screen"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%">10 numbers. What matters<br>here? Good luck.</td>
<td align="center" valign="top" width="33%">A gauge, a graph and six<br>more numbers</td>
<td align="center" valign="top" width="33%">No daylight screen: four<br>clocks, to the second</td>
</tr>
<tr>
<td align="center" colspan="3"><b>What you get</b></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/route.png" width="240" alt="Unf*cked route screen"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/heart.png" width="240" alt="Unf*cked heart screen"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/daylight.png" width="240" alt="Unf*cked daylight screen"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%">Elevation, surface,<br>distance and climbing to<br>go, every climb ahead</td>
<td align="center" valign="top" width="33%">Heart rate, time in zones<br>and what kind of ride this<br>is so far</td>
<td align="center" valign="top" width="33%">Sunset, twilight and your<br>finish, plus riding time,<br>speed and battery</td>
</tr>
</table>

[Garmin vs Unf\*cked on the same ride, screen by screen](docs/compare.md)

Big numbers. Black background. Colour only when it means something. Readable at 40 km/h with sweat in your eyes.

## Get the Android app

**The screens work without it, but this is the way to get everything.** Share a GPX from Komoot, Strava or a file to the app
and the Edge picks it up. No QR code, no account, no server of ours. After the setup the phone stays in your pocket.

<img src="docs/images/phone-app.png" width="720" alt="The app: first start with one button, the list of routes, a problem with the button that fixes it">

| On the Edge | With the Android app | With the QR code and our server |
|---|:---:|:---:|
| Elevation, surface, climbs, rain on the road ahead | ✅ | ✅ |
| Routes without scanning or uploading to a website | ✅ | ❌ |
| Phone signal: 5G, 4G, nothing 🏔️ | ✅ | ❌ |
| Phone battery, with the forecast for the finish 🪫 | ✅ | ❌ |

**[Download the APK](https://github.com/DruceWihlis/edge-unfucked/releases/latest)** (`Unfucked.apk`, Android 12 or newer) ·
[How to set it up](android/README.md#set-up-once)

Android only for now. iOS, Google Play and the App Store will come if enough of you want them:
star the repo or [open an issue](https://github.com/DruceWihlis/edge-unfucked/issues). On an iPhone, use the [QR code](#without-the-app-qr-code).

## What you get on the road

**☔ Rain, before it gets you**

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/rain-ahead.png" width="240" alt="Rain ahead on the route profile"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/rain.png" width="240" alt="Today and tomorrow hour by hour"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/surface.png" width="240" alt="Surface of the whole route"></td>
</tr>
<tr>
<td align="center" valign="top">Where on your road you<br>will meet it</td>
<td align="center" valign="top">Today and tomorrow, one tap<br>on the weather</td>
<td align="center" valign="top">And what you will ride on,<br>one tap on SURFACE</td>
</tr>
</table>

The forecast needs no extra app, only Garmin Connect. Rain on the road ahead and the surface need your route: from the
[Android app](#get-the-android-app) or by [QR code](#without-the-app-qr-code).

**🥵 Every climb, one tap away**

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/climb.png" width="240" alt="The climb you are on"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/climb-ahead.png" width="240" alt="A climb ahead"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/climbs-list.png" width="240" alt="The list of climbs"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><b>The climb you are on</b></td>
<td align="center" valign="top" width="33%"><b>A climb ahead</b></td>
<td align="center" valign="top" width="33%"><b>All climbs</b></td>
</tr>
<tr>
<td align="center" valign="top" width="33%">What is left and how steep<br>the next 2 km get. Opens by<br>itself 300 m before the<br>start</td>
<td align="center" valign="top" width="33%">How far it is, how long,<br>how high and how steep</td>
<td align="center" valign="top" width="33%">Every climb of the route.<br>Tap one to open it</td>
</tr>
</table>

**🙈 Wrong turn? You will notice**

<img src="docs/images/off-route.png" width="240" alt="Route screen off route">

Off the route every screen gets yellow warning stripes. No beeping, nothing covered, nothing moves.

What every number, colour and arrow means: [field guide](docs/features.md).

## Install

**From the Connect IQ Store** (easiest). In Garmin Connect on your phone, or on the store page, install:

- [Unf\*cked: Route](https://apps.garmin.com/apps/16bdeeba-bf33-4141-b2a5-65491f2e0854)
- [Unf\*cked: Heart](https://apps.garmin.com/apps/542e42a0-3a23-41a3-8bb7-c3b400a5addd)
- [Unf\*cked: Daylight](https://apps.garmin.com/apps/afefd98a-88be-499f-9e36-601766b81c86)

Then, on the Edge, add a data page with **one field** and pick **Unf\*cked: Route**, **Heart** or **Daylight**
from the Connect IQ fields.

**Or sideload:** download the three `.prg` files from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases/latest),
copy them by USB to `Internal Storage/Garmin/Apps` and add the data pages the same way. New versions land here before the store.

**On Android, add the [app](#get-the-android-app).**

## How to use it

Heart and Daylight just work. Route needs the GPX of your route once, for the elevation, the climbs and the surface. Start the
route on the Edge as usual, then:

### With the Android app

Share the GPX to the app. That's it. Your routes stay on your phone until you delete them.

### Without the app: QR code

1. Open the Route page and scan the QR code. The first time it also pairs your phone. No account, no password.
2. Add the GPX of the same route and tap **Done** on the Edge. Keep the Route page open and the phone nearby: the profile
   should show up within seconds, at worst in about 5 minutes. After that the route is stored on the Edge.

For the next route, tap the checklist on the Route page to see the QR code again.
[What the checklist says](docs/features.md#the-checklist).

| Checklist | QR code | On your phone |
|:---:|:---:|:---:|
| <img src="docs/images/checklist.png" width="220" alt="Checklist on the Edge"> | <img src="docs/images/setup.png" width="220" alt="QR code on the Edge"> | <img src="docs/images/site.png" width="220" alt="Pairing page"> |

Don't care? Tap **Skip**: you still get distance and climbing to go.

**Stuck with an old route, or the QR is gone?** On the Edge open Connect IQ Data Fields > Unf\*cked: Route > **Settings** >
**Reset Unf\*cked route data**.

## Where your data goes

Garmin doesn't let apps read the elevation or the surface of a route, so we work them out from your GPX: the Android app does it
on the phone, for everyone else a [small server](server/README.md) does.

- **The server** never stores the GPX file. It keeps the route name, a compact profile, the climbs, a surface summary and a
  rough 49-point outline, and deletes them after 30 days or when you press the button. Every Edge sees only its own routes.
- **Surface:** the app or the server sends the line of your route (no name, no account, no device id) to public OpenStreetMap
  services: [FOSSGIS Valhalla](https://valhalla.openstreetmap.de/) and, as a fallback, [Overpass](https://overpass-api.de/).
- **Rain:** the Edge sends its approximate position (about 1 km) through your phone to Open-Meteo.
  Weather data by [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0).

## Supported devices

Garmin Edge 1050. Other models: not yet, but the code is ready for it: logic is shared, every model gets its own folder with screens and layout.

```
app/core/              shared logic
app/pairing/           QR pairing
app/daylight/          Daylight's own logic
app/devices/edge1050/  screens, fonts, layout
server/                route server
android/               the phone app
```

Want it on your 840? Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Docs

[Field guide](docs/features.md) · [Settings](docs/settings.md) · [Edge cases](docs/edge-cases.md) · [Development](docs/development.md) · [Design principles](docs/design-principles.md) ·
[Garmin platform notes](docs/platform-notes.md) · [Server](server/README.md) · [Garmin vs Unf\*cked](docs/compare.md) · [Release notes](docs/release-notes/) · [Roadmap](docs/roadmap.md)

## License

[PolyForm Noncommercial 1.0.0](LICENSE): free to use, study, change and share for any noncommercial purpose
(personal riding, hobby projects, research, clubs, charities, schools). **Commercial use** (selling it, building it into a
paid product or service, using it in a company's business) **needs a separate license:** write to [drucewihlis@gmail.com](mailto:drucewihlis@gmail.com) or ask in
[Issues](https://github.com/DruceWihlis/edge-unfucked/issues).

Contributions are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md).
