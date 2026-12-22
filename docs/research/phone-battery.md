# Research: phone battery on Daylight

Date: 2026-12-22. Status: built (`feature/phone-battery`), works in the simulator, not tried on a real Edge and phone yet. (unverified) = from memory or not confirmed
by an official source. Nothing here has been tried on a real Edge.

Question: can the BATTERY area of Daylight also show the phone's charge, a forecast and the time it runs out?

## Can the Edge read it?
**Not directly.**
- `System.DeviceSettings` knows `phoneConnected`, `phoneOperatingSystem` and the connection state, but
  [no phone battery](https://developer.garmin.com/connect-iq/api-docs/Toybox/System/DeviceSettings.html).
- `Complications` has [no phone battery type, and the Edge 1050 is not in its device list](https://developer.garmin.com/connect-iq/api-docs/Toybox/Complications.html).
- Edge owners ask Garmin for a native field ([840](https://forums.garmin.com/sports-fitness/cycling/f/edge-840-series/354567/feature-request-battery-level-of-connected-phone-as-data-field),
  [1050](https://forums.garmin.com/sports-fitness/cycling/f/edge-1050/427085/edge-1050-requested-data-fields-paused-time-max-elevation-phone-battery-avg-temp)); no answer from Garmin there.

So something on the phone has to send the number.

| Way | Android | iPhone | Needs internet | Cost / risk |
|---|---|---|---|---|
| **1. Small companion app** -> phone message -> `Communications.registerForPhoneAppMessages` | yes | poor: background reports are unreliable | no | a second app to build and publish; delivery to a data field must be proven on the Edge |
| **2. Our server**: the phone posts its level, Daylight fetches it | with an automation app (unverified) | Shortcuts automation on battery level | yes, on the ride | one endpoint + one request every few minutes; setup by hand on the phone |

Notes
- `registerForPhoneAppMessages`: API 6.0.0, [Edge 1050 is listed](https://developer.garmin.com/connect-iq/api-docs/Toybox/Communications.html).
  But a developer reports that the message works in the simulator and is
  [lost on an Edge 540](https://forums.garmin.com/developer/connect-iq/f/discussion/372069/update-data-field-from-companion-app). This is the first thing to test.
- Way 1 exists on the store: [a data field that shows the phone battery](https://apps.garmin.com/en-US/apps/2a80eb22-b0d6-4f77-9064-e14821d3c276),
  Android only, with a phone app and a second watch app. Its page does not confirm the Edge 1050.
- iPhone: Shortcuts has a [battery level trigger](https://support.apple.com/en-my/guide/shortcuts/apde31e9638b/4.0/ios) (equals / rises above / falls below).
  Home Assistant users report [5 % steps, and background updates that can stop for hours](https://community.home-assistant.io/t/whats-the-best-way-of-periodically-probing-the-iphone-battery-level/356827).
  One automation per step would be needed. Coarse steps with exact times are enough for a drain rate.
- Both ways: Daylight needs the `Communications` permission (today `Positioning` and `UserProfile` only), way 1 also `Background`
  ([platform notes](../platform-notes.md)). Way 2 also needs Daylight to be paired with the server, as Route is.

## Forecast
`Battery` is pure logic and can be reused with a second instance fed with the phone's samples: same slope over the last hour, same states.
To change: samples come irregularly (use the time of the reading, not of the arrival), and no reading for 10 min = `PHONE --`, never an old number (rule 13).
With 5 % steps that limit must be longer, or the phone must also report on a timer. To decide with the way of delivery.

## Design
Pixel mockups from the real screenshot and the real fonts: [`phone_battery.py`](../mockups/0.8.0/phone_battery.py).

| A. Second row (recommended) | B. Two halves | C. Two thin bars |
|---|---|---|
| ![A](../mockups/0.8.0/img/a-phone-empty.png) | ![B](../mockups/0.8.0/img/b-halves.png) | ![C](../mockups/0.8.0/img/c-thin.png) |
| Block 106 px, gaps 58 -> 46. The first label lands on y 46 = `FIELD_TOP`, the limit. | Block 74 px, gaps 52. Bars half as long. | Block 46 px, gaps stay 58. Two 8 px bars, only one forecast. |

A is one block of two identical rows (same fonts, bar, inner gaps and text edges; the second is the first moved down by 60 px).
11 px from a label to its bar, 15 px between the rows, 46 px to the neighbours (ink), so the pair reads as one block. With two rows the labels are `EDGE 71%` / `PHONE 64%`;
with one row it stays `BATTERY 71%`.

**Tick on the day strip.** Same rule as for the Edge: only when the phone dies before the finish, so a normal ride has no new tick.
Colour `GRADE[5]` 0xff2d95 (pink), and the phone's bar and text turn the same pink, so the tick explains itself.
Yellow (`OFF`) disappears on the cream day colour and already means "tight"; violet is cobbles on Route.
If the two empty ticks are closer than 6 px (20 min), they share the height in the order of the rows: Edge upper half, phone lower half:

![both](../mockups/0.8.0/img/strip-both-empty.png)

**Ticks close together** ([`close_ticks.py`](../mockups/0.8.0/close_ticks.py), proposal). Today the finish covers the "now" tick at the end of every ride.
Every tick owns one half for good, in all cases:

| | Ride | Batteries |
|---|---|---|
| Upper half | now (white) | Edge (red) |
| Lower half | finish (cyan) | phone (pink) |

1. Nothing closer than 6 px (20 min on this strip): full height, exact place.
2. Closer: every tick of the group shrinks to its own half. If nobody in the group owns the other half (phone + finish, now + Edge), they stay full height.
3. Two ticks in the same half keep 6 px: the later one moves right, so it may stand up to 20 min late. The exact times are in EST. FINISH and in the battery rows.

**Every tick gets 2 px of black around it**, neighbours share it. Same as the avg / max marks on the speed bar. Without it half a white tick is lost on the cream day colour.
Also tried: dimming the ridden part of the day; the tick stays weak on its right side and past daylight loses its colour.

To avoid flicker when a forecast moves: split below 6 px, join again only from 8 px. Near 24:00 shift left instead of right.

| Today | New |
|---|---|
| ![old](../mockups/0.8.0/img/ticks-2-end-old.png) | ![new](../mockups/0.8.0/img/ticks-2-end-new.png) |
| ![old](../mockups/0.8.0/img/ticks-3-battery-finish-old.png) | ![new](../mockups/0.8.0/img/ticks-3-battery-finish-new.png) |
| ![old](../mockups/0.8.0/img/ticks-4-both-batteries-old.png) | ![new](../mockups/0.8.0/img/ticks-4-both-batteries-new.png) |
| ![old](../mockups/0.8.0/img/ticks-5-phone-finish-old.png) | ![new](../mockups/0.8.0/img/ticks-5-phone-finish-new.png) |
| ![old](../mockups/0.8.0/img/ticks-6-all-old.png) | ![new](../mockups/0.8.0/img/ticks-6-all-new.png) |

Whether the row exists: see "When the row shows" below.

Other states: [both last](../mockups/0.8.0/img/a-ok.png), [both die](../mockups/0.8.0/img/a-both-empty.png), [no phone](../mockups/0.8.0/img/a-no-phone.png).

## Chosen way: a small Android app that answers on 127.0.0.1 (proposal, not tested)
Replaces the table above. The phone is a Pixel 9 XL (Android). Daylight asks the app every few minutes with `makeWebRequest` to `http://127.0.0.1:<port>`;
the request goes over Bluetooth through Garmin Connect, no internet, no server of ours.
- Plain HTTP is accepted only for a server on the phone itself
  ([forum, December 2026](https://forums.garmin.com/developer/connect-iq/i/bug-reports/makewebrequest-responses-with-transfer-encoding-chunked-arrive-empty-or-time-out-android-garmin-connect)). Send `Content-Length`: chunked answers fail there.
- Companion messages (way 1) are [reported broken](https://forums.garmin.com/developer/connect-iq/i/bug-reports/gcm-5-27-3-android-accepts-communications-transmit-messages-from-watch-app-but-never-delivers-them-to-the-companion-app) in Garmin Connect 5.27.3 and 5.28.1; no fix found.
- Android can [start the app when the paired device connects](https://developer.android.com/develop/connectivity/bluetooth/companion-device-pairing) (unverified for an Edge that is already bonded to Garmin Connect).

### When the row shows
One build for everybody. Setting "Show phone battery", default **on**; on means "if the app is there".

| Daylight knows | Screen | Requests |
|---|---|---|
| the app has never answered on this Edge | one row, as today | a few at the start of a ride, then none until the next ride |
| the app has answered before (flag in `Application.Storage`) | two rows for the whole ride; `PHONE --` while there is no fresh data | every few minutes |
| setting off | one row | none |

- The number of rows is fixed when the timer starts and never changes during a ride. A first answer during a ride shows from the next ride on.
- Five rides in a row without any answer (app removed, other phone): the flag is dropped, the row is gone from the next ride.
- Rule 11a says the layout depends only on the settings. It becomes: only on the settings and on this flag, never on the ride state.
- Everybody gets the new `Communications` permission of Daylight, also without the app.

## Next step
1. Test APK + test field on the real Pixel and Edge: does the request reach the app, and does the app wake up by itself?
2. Then the Daylight row, then the real app.
