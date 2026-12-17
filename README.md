# Edge Unfucked

**Your $800 bike computer has the UI of a 2014 printer menu.**

Nine numbers, all shouting at the same volume. Red grid lines. A map, a climb, a power plan and a heart rate fighting for
one screen. Garmin builds great hardware and then ships *that* on it, year after year. We got tired of waiting, so we
fixed it.

**What Garmin ships**

<img src="docs/images/readme-garmin.png" width="504" alt="Garmin data page and Garmin map with ClimbPro">

Left: what matters here? Good luck. Right: everything, everywhere, all at once.

<sub>© [road.cc](https://road.cc/content/review/garmin-edge-1050-310155)</sub>

**What you get**

<img src="docs/images/readme-screens.png" width="768" alt="Route, Heart and Day & ride screens">

- **Route:** elevation, surface, distance and climbing to go, a list of every climb ahead and a screen for each one
- **Heart:** zones and effort
- **Day & ride:** riding time, speed, daylight, finish and battery

Big numbers. Black background. Colour only when it means something. Readable at 40 km/h with sweat in your eyes.

**Every climb, one tap away**

<img src="docs/images/readme-climbs.png" width="768" alt="The climb you are on, a climb ahead, the list of climbs">

Left: the climb you are on, what is left and how steep the next 2 km get. Middle: a climb that is still ahead. Right: all of
them. The climb screen comes up by itself 300 m before the start.

**Wrong turn? You will notice**

<img src="docs/images/readme-off-route.png" width="768" alt="All three screens off route: brown with a yellow OFF ROUTE label">

Off the route every screen turns brown. No beeping, nothing covered, nothing moves.

What every number, colour and arrow means: [field guide](docs/features.md).

## Install

**From the Connect IQ Store** (easiest). In Garmin Connect on your phone, or on the store page, install:

- [Unf\*cked: Route](https://apps.garmin.com/apps/16bdeeba-bf33-4141-b2a5-65491f2e0854)
- [Unf\*cked: Heart Rate](https://apps.garmin.com/apps/542e42a0-3a23-41a3-8bb7-c3b400a5addd)
- [Unf\*cked: Daylight](https://apps.garmin.com/apps/afefd98a-88be-499f-9e36-601766b81c86)

Then, on the Edge, add a data page with **one field** and pick **Unf\*cked: Route**, **Heart Rate** or **Daylight**
from the Connect IQ fields.

**Or sideload** the files yourself:

1. Download the three `.prg` files from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases).
2. Connect your Edge 1050 to a computer by USB and copy them to `Internal Storage/Garmin/Apps`.
3. Unplug it. On the Edge, add a data page with **one field** and pick **Unf\*cked: Route**, **Heart Rate** or
   **Daylight** from the Connect IQ fields.

In the store it's *Unf\*cked*. App stores have feelings. They are also slow: a new version lands in the
[releases](https://github.com/DruceWihlis/edge-unfucked/releases) first.

## How to use it

Each screen is a full-page data field. Heart and Day & ride just work. Route works too, but needs one extra step if you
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

## Supported devices

Garmin Edge 1050. Other models: not yet, but the code is ready for it: logic is shared, every model gets its own folder with screens and layout.

```
app/core/              shared logic
app/pairing/           QR pairing
app/devices/edge1050/  screens, fonts, layout
server/                route server
```

Want it on your 840? Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Docs

[Field guide](docs/features.md) · [Development](docs/development.md) · [Design principles](docs/design-principles.md) ·
[Garmin platform notes](docs/platform-notes.md) · [Server](server/README.md) · [Roadmap](docs/roadmap.md)

## License

[PolyForm Noncommercial 1.0.0](LICENSE): free to use, study, change and share for any noncommercial purpose
(personal riding, hobby projects, research, clubs, charities, schools). **Commercial use** (selling it, building it into a
paid product or service, using it in a company's business) **needs a separate license:** write to [drucewihlis@gmail.com](mailto:drucewihlis@gmail.com) or ask in
[Issues](https://github.com/DruceWihlis/edge-unfucked/issues).

Releases up to v0.4.0 were published under MIT and stay under MIT for the copies people already got.

Contributions are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md).
