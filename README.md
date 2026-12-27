### Edge Unfucked

[![tests](https://github.com/DruceWihlis/edge-unfucked/actions/workflows/tests.yml/badge.svg)](https://github.com/DruceWihlis/edge-unfucked/actions/workflows/tests.yml)

### Your $800 bike computer has the UI of a 2014 printer menu.

> [!TIP]
> **TL;DR** 🚴
>
> 1. **Get the 3 screens** for your Edge 1050 from the [Garmin store](#install) (or [straight from here](https://github.com/DruceWihlis/edge-unfucked/releases/latest)).
> 2. **Get the [Android app](https://github.com/DruceWihlis/edge-unfucked/releases/latest)** (don't want it, or on an iPhone?
>    [Scan a QR code](docs/qr-code.md) and our server does the job).
> 3. **Go ride.** Climbs, surface, rain ahead, daylight left: useful, beautiful, and nobody else puts it on your Edge like this.
>
> Love riding, hate setting up screens? Same. Everything is ready out of the box.

### Same Edge, same ride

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

[Compare them screen by screen](docs/compare.md)

### On the road

<table>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/rain-ahead.png" width="240" alt="Rain ahead on the route profile"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/climb.png" width="240" alt="The climb you are on"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/off-route.png" width="240" alt="Route screen off route"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><b>☔ Rain on your road</b><br>Where you will meet it<br>and how soon</td>
<td align="center" valign="top" width="33%"><b>🥵 The climb you are on</b><br>What is left and how steep<br>it gets. Opens by itself</td>
<td align="center" valign="top" width="33%"><b>🙈 Wrong turn?</b><br>Yellow stripes on every<br>screen. No beeping</td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><img src="docs/images/rain.png" width="240" alt="Today and tomorrow hour by hour"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/climbs-list.png" width="240" alt="The list of climbs"></td>
<td align="center" valign="top" width="33%"><img src="docs/images/surface.png" width="240" alt="Surface of the whole route"></td>
</tr>
<tr>
<td align="center" valign="top" width="33%"><b>Rain, hour by hour</b><br>Today and tomorrow</td>
<td align="center" valign="top" width="33%"><b>All climbs</b><br>How far, how long, how steep</td>
<td align="center" valign="top" width="33%"><b>Surface</b><br>Asphalt, gravel or trail,<br>for the whole route</td>
</tr>
</table>

What every number, colour and arrow means: [field guide](docs/features.md).

### Install

| | | What it shows | Get it |
|:---:|---|---|---|
| <img src="app/icons/route.svg" width="64" alt=""> | **Route** | Elevation, surface, climbs, rain ahead | [Garmin store](https://apps.garmin.com/apps/16bdeeba-bf33-4141-b2a5-65491f2e0854) |
| <img src="app/icons/heart.svg" width="64" alt=""> | **Heart** | Heart rate and time in zones | [Garmin store](https://apps.garmin.com/apps/542e42a0-3a23-41a3-8bb7-c3b400a5addd) |
| <img src="app/icons/daylight.svg" width="64" alt=""> | **Daylight** | Sunset against your finish, battery | [Garmin store](https://apps.garmin.com/apps/afefd98a-88be-499f-9e36-601766b81c86) |
| <img src="app/icons/battery.svg" width="64" alt=""> | **Android app** | Your routes, phone signal and battery on the Edge | [APK](https://github.com/DruceWihlis/edge-unfucked/releases/latest) · [setup](android/README.md#set-up-once) |

Then, on the Edge, add a data page with **one field** for each screen and pick it from the Connect IQ fields.

No store? Copy the `.prg` files from the [latest release](https://github.com/DruceWihlis/edge-unfucked/releases/latest) by USB to `Internal Storage/Garmin/Apps`.

### Android app or QR code?

Heart and Daylight just work. Route needs the GPX of your route once, and there are two ways to give it:

| | 📱 Android app | [QR code](docs/qr-code.md) |
|---|:---:|:---:|
| Elevation, surface, climbs, rain ahead | ✅ | ✅ |
| Add a route | share the GPX to the app | scan, then upload the GPX |
| Works without our server | ✅ | ❌ |
| Phone signal and battery on the Edge | ✅ | ❌ |
| iPhone | ❌ | ✅ |

<img src="docs/images/phone-app.png" width="600" alt="The app: first start with one button, the list of routes, a problem with the button that fixes it">

The app needs Android 12 or newer. iOS, Google Play and the App Store will come if enough of you want them:
star the repo or [open an issue](https://github.com/DruceWihlis/edge-unfucked/issues).

No account either way. [What is sent where](docs/privacy.md). Weather data by [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0).

### Supported devices

Garmin Edge 1050. Want it on your 840? Start with [CONTRIBUTING.md](CONTRIBUTING.md).

### Docs

**Riding:** [Field guide](docs/features.md) · [Settings](docs/settings.md) · [Edge cases](docs/edge-cases.md) · [Release notes](docs/release-notes/) · [Roadmap](docs/roadmap.md)

**Building:** [Development](docs/development.md) · [Design principles](docs/design-principles.md) · [Garmin platform notes](docs/platform-notes.md) · [Server](server/README.md)

### License

[PolyForm Noncommercial 1.0.0](LICENSE): free for any noncommercial purpose. **Commercial use needs a separate license:** write to
[drucewihlis@gmail.com](mailto:drucewihlis@gmail.com) or [open an issue](https://github.com/DruceWihlis/edge-unfucked/issues).
