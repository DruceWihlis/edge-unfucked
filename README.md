# Edge Unfucked

[![tests](https://github.com/DruceWihlis/edge-unfucked/actions/workflows/tests.yml/badge.svg)](https://github.com/DruceWihlis/edge-unfucked/actions/workflows/tests.yml)

**Your $800 bike computer has the UI of a 2014 printer menu.**

Nine numbers, all shouting at the same volume. Red grid lines. A map, a climb, a power plan and a heart rate fighting for
one screen. Garmin builds great hardware and then ships *that* on it, year after year. We got tired of waiting, so we
fixed it.

**Same ride, same minute**

Real screenshots from one Edge 1050 on 26 December, seconds apart. First the best Garmin can do with its own data fields:

<table>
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
</table>

**What you get**

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/compare/ours-route.png" width="240" alt="Unf*cked route screen"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/compare/ours-heart.png" width="240" alt="Unf*cked heart screen"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/compare/ours-daylight.png" width="240" alt="Unf*cked daylight screen"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><b>Route</b></td>
<td align="center" valign="top" width="33%"><b>Heart</b></td>
<td align="center" valign="top" width="33%"><b>Daylight</b></td>
</tr>
<tr>
<td align="center" valign="top" width="33%">Elevation, surface,<br>distance and climbing to<br>go, every climb ahead</td>
<td align="center" valign="top" width="33%">Heart rate, time in zones<br>and what kind of ride this<br>is so far</td>
<td align="center" valign="top" width="33%">Sunset, twilight and your<br>finish, plus riding time,<br>speed and battery</td>
</tr>
</table>

[Full comparison, screen by screen](docs/compare.md)

Big numbers. Black background. Colour only when it means something. Readable at 40 km/h with sweat in your eyes.

**Every climb, one tap away**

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

**Wrong turn? You will notice**

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/off-route.png" width="240" alt="Route screen off route"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/off-heart.png" width="240" alt="Heart screen off route"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/off-daylight.png" width="240" alt="Daylight screen off route"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><b>Route</b></td>
<td align="center" valign="top" width="33%"><b>Heart</b></td>
<td align="center" valign="top" width="33%"><b>Daylight</b></td>
</tr>
</table>

Off the route every screen gets yellow warning stripes. No beeping, nothing covered, nothing moves.

What every number, colour and arrow means: [field guide](docs/features.md).

**Rain, before it gets you**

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

**Leave the phone in your pocket.** With our small Android app the Edge shows its signal (5G, 4G, nothing) and its battery, with the
forecast for the finish, and takes routes straight from the phone, no QR code, and you pick which ones go to the Edge. A test version,
only as an APK for now: [how it works and how to get it](docs/features.md#the-phone-app). Google Play costs money, so the app goes
there once enough of you want it: star the repo or [open an issue](https://github.com/DruceWihlis/edge-unfucked/issues).

## Install

**From the Connect IQ Store** (easiest). In Garmin Connect on your phone, or on the store page, install:

- [Unf\*cked: Route](https://apps.garmin.com/apps/16bdeeba-bf33-4141-b2a5-65491f2e0854)
- [Unf\*cked: Heart](https://apps.garmin.com/apps/542e42a0-3a23-41a3-8bb7-c3b400a5addd)
- [Unf\*cked: Daylight](https://apps.garmin.com/apps/afefd98a-88be-499f-9e36-601766b81c86)

Then, on the Edge, add a data page with **one field** and pick **Unf\*cked: Route**, **Heart** or **Daylight**
from the Connect IQ fields.

**Or sideload** the files yourself:

1. Download the three `.prg` files from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases).
2. Connect your Edge 1050 to a computer by USB and copy them to `Internal Storage/Garmin/Apps`.
3. Unplug it. On the Edge, add a data page with **one field** and pick **Unf\*cked: Route**, **Heart** or
   **Daylight** from the Connect IQ fields.

In the store it's *Unf\*cked*. App stores have feelings. They are also slow: a new version lands in the
[releases](https://github.com/DruceWihlis/edge-unfucked/releases) first.

## How to use it

Each screen is a full-page data field. Heart and Daylight just work. Route works too, but needs one extra step if you
want the elevation profile and the surface under your wheels:

1. Start your route on the Edge and open the Route page.
2. Scan the QR code. The first time it also pairs your phone. No account, no password.
3. Add the GPX of the same route and tap **Done** on the Edge. While the Route page is open and your phone is nearby, the
   Edge asks the server every ~10 seconds, so the profile should show up within seconds. (Not yet verified on a real Edge:
   the fallback is Garmin's background check, which runs only once every 5 minutes.)

Every new route needs its GPX once. The QR code opens by itself only the first time; after that, tap the checklist in the
upper half of the page to see it. Once the profile is on the Edge, the phone can go: the route, the climbs and the surface
are stored on the Edge.

The checklist has three steps: **Phone**, **Route**, **Elevation**. A cyan <img src="docs/images/swatches/cyan.png" width="24" height="10" alt=""> dot means done, the white one is what
the Edge is waiting for, and the grey text next to it says why. [What each text means](docs/features.md#the-checklist).

**Stuck with an old route, or the QR is gone?** On the Edge open Connect IQ Data Fields > Unf\*cked: Route > **Settings**:
**Reset Unf\*cked route data** wipes the route data on the Edge and fetches it fresh.

Don't care? Tap **Skip**. Everything else works without it. The Route page then shows one grey line, **Tap to add
elevation & surface**: tap it whenever you change your mind. It is all or nothing: with the route you get elevation and
surface together, without it just distance and climbing to go.

| Checklist | QR code | On your phone |
|:---:|:---:|:---:|
| <img src="docs/images/checklist.png" width="220" alt="Checklist on the Edge"> | <img src="docs/images/setup.png" width="220" alt="QR code on the Edge"> | <img src="docs/images/site.png" width="220" alt="Pairing page"> |

## Why is there a server?

Your Edge knows the route, but Garmin doesn't let apps read its elevation or the surface. So we calculate them ourselves:

```mermaid
flowchart LR
  GPX[Your GPX] -->|upload| S[Route server]
  S -->|profile| P[Phone: Garmin Connect]
  P -->|Bluetooth| E[Edge]
```

The server never stores the GPX file. It keeps the route name, a compact profile, the climbs, a surface summary and a rough
49-point outline, so the Edge can recognise the route, and deletes them after 30 days or when you press the button. Every Edge sees
only its own routes.

**Surface privacy:** to find out whether a road is asphalt, gravel or trail, the server sends a thinned-out line of your
route (no name, no account, no device id) to the public [FOSSGIS Valhalla](https://valhalla.openstreetmap.de/) service and,
as a fallback, to [Overpass](https://overpass-api.de/) (OpenStreetMap data). The page on the site says so too.

**Rain forecast:** the Edge sends its approximate position (about 1 km) through your phone to Open-Meteo.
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
