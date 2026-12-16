# Edge Unfucked

**Your $800 bike computer has the UI of a 2014 printer menu.**

Nine numbers, all shouting at the same volume. Red grid lines. A map, a climb, a power plan and a heart rate fighting for
one screen. Garmin builds great hardware and then ships *that* on it, year after year. We got tired of waiting, so we
fixed it.

**What Garmin ships**

| <img src="docs/images/garmin-data.png" height="400" alt="Garmin data page"> | <img src="docs/images/garmin-climb.png" height="400" alt="Garmin map with ClimbPro"> |
|:---:|:---:|
| What matters here? Good luck. | Everything, everywhere, all at once. |

<sub>Edge 1050 screenshots: [road.cc review](https://road.cc/content/review/garmin-edge-1050-310155), cropped. © road.cc,
not covered by this project's license.</sub>

**What you get**

| <img src="docs/images/route.png" height="400" alt="Route"> | <img src="docs/images/heart.png" height="400" alt="Heart"> | <img src="docs/images/daylight.png" height="400" alt="Daylight"> |
|:---:|:---:|:---:|
| **Route:** distance, climbing and time left | **Heart:** zones and effort | **Daylight:** will you make it before dark? |

<sub>Simulator screenshots, synthetic ride.</sub>

Big numbers. Black background. Colour only when it means something. Readable at 40 km/h with sweat in your eyes.

What every number, colour and arrow means: [field guide](docs/features.md).

> **0.2.3, Garmin Edge 1050 only.**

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

In the store it's *Unf\*cked*. App stores have feelings.

## How to use it

Each screen is a full-page data field. Heart and Daylight just work. Route works too, but needs one extra step if you
want the elevation profile:

1. Start your route on the Edge and open the Route page.
2. Scan the QR code. The first time it also pairs your phone. No account, no password.
3. Add the GPX of the same route and tap **Done** on the Edge. The elevation usually shows up within 5 minutes, with your
   phone nearby. (Garmin lets apps check for new data only once every 5 minutes. We would love it to be instant too.)

Every new route needs its GPX once. The QR code opens by itself only the first time; after that, tap the checklist at the
top of the page to see it.

The checklist has four steps: Phone, Pairing, Elevation, Route. A cyan dot means done. The white one is what the Edge is
waiting for, and the grey text next to it says why.

Don't care? Tap **Skip**. Everything else works without it, and you can tap the same area later if you change your mind.

| Checklist | QR code | On your phone |
|:---:|:---:|:---:|
| <img src="docs/images/checklist.png" width="220" alt="Checklist on the Edge"> | <img src="docs/images/setup.png" width="220" alt="QR code on the Edge"> | <img src="docs/images/site.png" width="220" alt="Pairing page"> |

## Why is there a server?

Your Edge knows the elevation profile of your route. Garmin just doesn't let apps read it. So we calculate it ourselves:

```mermaid
flowchart LR
  GPX[Your GPX] -->|upload| S[Route server]
  S -->|profile| P[Phone: Garmin Connect]
  P -->|Bluetooth| E[Edge]
```

The server never stores the GPX file. It keeps the route name, a compact profile and a rough 49-point outline, so the Edge
can recognise the route, and deletes them after 30 days or when you press the button. Every Edge sees only its own routes.

## Other Edge models

Not yet, but the code is ready for it: logic is shared, every model gets its own folder with screens and layout.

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

Code: [MIT](LICENSE), except the Garmin screenshots by road.cc. Fonts: Barlow, [SIL OFL](app/fonts-src/OFL.txt).

Not affiliated with or endorsed by Garmin. Garmin and Edge are trademarks of Garmin Ltd. or its subsidiaries.
