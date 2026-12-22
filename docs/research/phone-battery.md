# Research: phone battery on Daylight

Date: 2026-12-22. Status: research and mockups only, no app code changed. (unverified) = from memory or not confirmed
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
To change: samples come irregularly (use the time of the reading, not of the arrival), and no reading for ~15 min = `PHONE --`, never an old number (rule 13).
With 5 % steps that limit must be longer, or the phone must also report on a timer. To decide with the way of delivery.

## Design
Pixel mockups from the real screenshot and the real fonts: [`phone_battery.py`](../mockups/0.8.0/phone_battery.py).

| A. Second row (recommended) | B. Two halves | C. Two thin bars |
|---|---|---|
| ![A](../mockups/0.8.0/img/a-phone-empty.png) | ![B](../mockups/0.8.0/img/b-halves.png) | ![C](../mockups/0.8.0/img/c-thin.png) |
| Block 106 px, gaps 58 -> 46. The first label lands on y 46 = `FIELD_TOP`, the limit. | Block 74 px, gaps 52. Bars half as long. | Block 46 px, gaps stay 58. Two 8 px bars, only one forecast. |

A keeps the existing row exactly as it is, and both bars have the same scale one under the other.

**Tick on the day strip.** Same rule as for the Edge: only when the phone dies before the finish, so a normal ride has no new tick.
Colour `GRADE[5]` 0xff2d95 (pink), and the phone's bar and text turn the same pink, so the tick explains itself.
Yellow (`OFF`) disappears on the cream day colour and already means "tight"; violet is cobbles on Route.
If the two empty ticks are closer than 6 px (about 20 min), the phone takes the upper half and the Edge the lower half:

![both](../mockups/0.8.0/img/strip-both-empty.png)

Setting "Show phone battery", default off: without it the screen stays exactly as today (rule 26a).

Other states: [both last](../mockups/0.8.0/img/a-ok.png), [both die](../mockups/0.8.0/img/a-both-empty.png), [no phone](../mockups/0.8.0/img/a-no-phone.png).

## Next step
1. Which phone (Android or iPhone) decides the way.
2. One test on the real Edge 1050: does a message (way 1) or a request (way 2) reach Daylight during a ride?
3. Only then build the screen.
