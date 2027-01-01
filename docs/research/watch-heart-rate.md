# Research: heart rate from the watch without touching it

Date: 2026-12-28. Status: **unstable, do not rely on it**: likely a clash with the Bluetooth link of Garmin Connect on the same phone (not proven), see Troubleshooting. Not yet on a ride. In `main`, not released. (unverified) = one user's report, or our own conclusion.
Devices: Epix Gen 2 (watch), Edge 1050, Pixel 9 XL with our Android app.

Wanted:
1. Edge and watch are on -> the heart rate is on the Edge. No button, ever.
2. The watch keeps its normal watch face.
3. The heart rate is in the recorded ride and uploaded with it, as from a strap. Nothing to do after the ride.
4. **LiveTrack and the inReach work exactly as before.** This is a condition, not a wish: people at home rely on it. LiveTrack goes Edge ->
   Garmin Connect on the phone -> internet, the same link our strap could disturb. Any harm to it ends this way, whatever the heart rate does.

## Answer
- Garmin has built exactly this, it is called **Garmin Link**. The Edge 1050 has it in beta. **The Epix Gen 2 is not on Garmin's list of watches.**
- With the Epix there is **no supported way** to get both. Our Android app cannot press "Broadcast Heart Rate" on the watch: we found no
  public API for it.
- One unofficial way may give both: the phone reads the live heart rate from the watch and hands it to our Heart field. It has to be
  proven first. For the recorded ride (3.) the phone must also **pretend to be a heart rate strap** for the Edge; our field alone cannot do it.
- What works for certain today is a separate heart rate sensor (chest strap or arm band): no broadcast to start, the watch is left alone.

| Way | No button | Watch face stays | Garmin's own heart rate on the Edge | Works with the Epix |
|---|---|---|---|---|
| Garmin Link | ✅ | ✅ | ✅ | ❌ not listed |
| Chest strap / arm band | ✅ put it on | ✅ | ✅ | ✅ not involved |
| **Phone reads the watch and plays a strap** | ✅ if it works | ✅ if it works | ✅ if it works | ❓ needs two probes |
| Phone reads the watch, our field shows it | ✅ if it works | ✅ if it works | ❌ | ❓ needs one probe |
| Bike activity on the watch with Broadcast Heart Rate | ❌ start and stop | ❌ but your own data screens | ✅ | ✅ |
| Broadcast by hot key (today, shorter) | ❌ | ❌ | ✅ | ✅ |
| Our own Connect IQ app on the watch | ❌ must be opened | ❌ | ❌ | ✅ |

## Why it annoys today
- **The Edge gives up.** It looks for sensors for a limited time, then a sensor must be connected by hand
  ([Edge 530](https://forums.garmin.com/sports-fitness/cycling/f/edge-530/323261/rescan-for-sensors), about 5 min by one rider's estimate;
  [Edge 540](https://forums.garmin.com/sports-fitness/cycling/f/edge-540-series/423098/heart-rate-monitor-sometimes-is-searching-at-startup):
  says "searching", connects at once when tapped). Garmin's exact time for the Edge 1050 is not published.
- **The black screen comes back.** The broadcast is an app on the watch. Fenix 7 owners (same software as the Epix) report that it
  [returns by itself](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/332194/can-you-set-up-a-custom-screen-for-broadcasting-heart-rate),
  after 1-2 or about 10 min, and that there is no setting for it.
- Another owner of an Epix 2 and an Edge [asked for the same](https://forums.garmin.com/sports-fitness/cycling/f/edge-540-series/429177/automatically-broadcast-hr-from-a-watch); no answer.

## 1. Garmin Link
[Garmin's page](https://support.garmin.com/en-US/?faq=R2RRNFfnQJ9vW4Dizy3yM9), read 2026-12-28:
- Pair once. After that the watch broadcasts when the Edge is switched on and stops when it is off or asleep.
- The watch shows its normal face with a small heart on it.
- Stopping the broadcast by hand switches Garmin Link off until the next manual start.
- Watches: D2 Mach 2 / 2 Pro, Enduro 3 / 4, fenix 8 / 9 / E, Forerunner 70 / 170 / 570 / 970, Instinct 3 / Crossover AMOLED / E,
  MARQ Gen 3, quatix 8, tactix 8, Venu 4 / X1, vivoactive 6. **No Epix, no fenix 7.**
- The page names only the Edge Explore 3 so far. The Edge 1050 gets it with
  [beta 34.11](https://wiki.garminrumors.com/Edge_1050_Software_Updates) (2026-12-16);
  [planned for everybody in Q1 2027](https://www.dcrainmaker.com/2026/10/garmin-edge-1060-features-to-older-computers.html).

The [Epix / fenix 7 software](https://wiki.garminrumors.com/Fenix_7_Software_Updates) up to 28.08 (2026-12-01) does not mention it. Garmin
has not said "never", but nothing points to it. The Edge beta alone is not expected to help an Epix.

## 2. Our own app on the watch: no
- An app may not send as an ANT+ sensor: ["Master Channels are not allowed on the ANT+ Network"](https://developer.garmin.com/connect-iq/api-docs/Toybox/Ant/ChannelAssignment.html).
  So the Edge can never see our app as a heart rate strap. A private ANT channel to our own field is possible, with the app open.
- In the background an app gets [30 s every 5 min](https://forums.garmin.com/developer/connect-iq/f/discussion/416611/background-network-communication-capability-in-connect-iq/1952667):
  useless for a live number. A watch face has only that background too.
- Opening it from the phone or from its own background asks the rider on the watch first ([findings](../findings.md), `requestApplicationWake`).

## 3. Phone as the middleman
```
Epix, normal watch face --Bluetooth--> our Android app --a: Bluetooth, as a strap--------> the Edge itself -> recorded ride -> Garmin Connect -> Strava
                                                      --b: 127.0.0.1, as the battery--> Heart field only
```

**Watch -> phone. This is the open question.**
- Garmin's own [Companion SDK](https://developer.garmin.com/health-sdk/overview/) streams live heart rate to a phone app, works next to Garmin
  Connect and lists the Epix family. It is only for enterprise partners (free evaluation, paid commercial use): realistic for a
  company, not for this project. It does show that the watch can do it.
- The same kind of stream is known from reverse engineering: "real-time heart rate" is
  [service 6 of Garmin's Multi-Link protocol](https://dropbars.be/blog/reverse-engineering-garmin-hrm600-running-dynamics/)
  ([notes by Gadgetbridge](https://gadgetbridge.org/internals/specifics/garmin-protocol/)). We have not found a report for the Epix Gen 2.
- **Biggest risk: Garmin Connect.** It holds the watch at the same time, and the Edge needs it for our data. Whether a second app gets the
  stream is [listed as unknown](https://github.com/vuongvm812/noop/issues/1) by others; one library says the phone
  [must not be connected](https://pypi.org/project/garmin-ble/) (it runs on another computer, so this may not apply to a second app on the same phone).
- Gadgetbridge and that library are AGPL: use the facts, do not copy the code.
- Garmin can break it with any update. Extra battery use of watch and phone is unknown.

**Phone -> Edge, a: as a Bluetooth heart rate strap (the goal).** The phone offers the standard heart rate service (0x180D), the Edge
pairs it once as a sensor. For the Edge it is a strap: heart rate in Garmin's fields and zones, in the recorded ride and in the normal
automatic upload. No file to change afterwards.
- For: [HR Bridge](https://github.com/Merciful12/hr-bridge) (Android 12+, MIT) does this half: it takes a Fitbit band's heart rate and
  offers it as a strap; tested with a fenix 7 Pro, not with an Edge. Two iPhone apps list the Edge 1050 as working.
- **Biggest risk: the Edge is linked to the same phone already**, for Garmin Connect. HR Bridge warns that a second connection may be
  refused. The iPhone apps say: phone link off while pairing if needed, on again after it, but
  [Garmin Connect closed](https://gethrm.app/guides/garmin/). If Android needs that too, our battery, routes and rain are gone during the ride: not acceptable.
- The Edge also stops looking after a while (see above), so the phone must offer the sensor as soon as the Edge appears, and after a gap.
- When the watch sends nothing, the phone must send nothing: an old number would be recorded as real.
- If only this half fails: a small Bluetooth box on the bike (ESP32) as the strap, fed by the phone. One more thing to charge; a strap is simpler.

**Phone -> Edge, b: through our field (fallback).** All parts exist: `EdgeService` starts when the Edge connects and stops after it is gone,
`BatteryServer` answers, `PhoneClient` asks. Add `hr` and its age to a reply, ask every 2-3 s (pace to be measured), old values are `--`.
It does **not** reach the goal:
- A field cannot write Garmin's heart rate. It can add its own curve (`FitContributor`), marked "same as heart rate" (`nativeNum`).
- [Garmin Connect ignores the mark](https://forums.garmin.com/developer/connect-iq/f/discussion/4854/fitcontributor-nativenum-functionality/1758405), by design: an extra chart, no zones, no training load.
- [Strava does not show it as heart rate](https://communityhub.strava.com/developers-api-7/displaying-heart-rate-values-from-fit-files-developer-fields-1793) (last post June 2026), although it does so for power.

**Not chosen: add the heart rate to the file after the ride.** The ride is uploaded without it by then, so a corrected copy would mean a second
ride or deleting the first one.

### Probe before building anything
**Results, 2026-12-28, Epix Gen 2, Pixel 9 XL, Edge 1050. It works, and is in the Unf\*cked app now** ([how](../phone-app.md#heart-rate-from-the-watch)).

| Probe | Result |
|---|---|
| B1 the Edge takes the phone as a sensor | ✅ made-up 111 on the Edge |
| A1 the Epix gives its heart rate, Garmin Connect running | ✅ on channel 2812; 2813 said "in use by 2812". 17-23 readings a minute at rest, 44-53 bpm, longest gap 13 s |
| A + B: heart rate of the watch on the Edge | ✅ |
| B4 comes back by itself | ❓ ✅ 7 s after the link was back with the app running; ❌ once, after the app had been restarted: the sensor had to be added again. The app now stays on and remembers the Edge, not tried |
| B2 routes, battery, rain meanwhile | ❓ |
| **B2a LiveTrack, B2b inReach** | ❓ **the condition. Before it goes to main** |
| B3 in the recorded ride and uploaded | ❓ |
| A2 watch face stays, A3 out of reach and back, A4 battery on a 2 h ride | ❓ |

The test app that found this out was `android/hrtest`, deleted afterwards (last in commit `e80d028`).

### Troubleshooting, 2027-01-01: "Pairing failed" when adding the sensor again
Edge 1050 33.22, Pixel 9 Pro XL (Android 17), Epix Gen 2. The sensor had been removed on the Edge; adding it again failed for two hours.
In the end it worked with the phone paired, after several tries. **Why is not known. Once it works, do not remove the sensor.**

| Checked | Result |
|---|---|
| Phone on air, heart rate from the watch (a PC subscribes like an Edge, `bleak`) | ✅ 24 readings in 25 s |
| The Edge adds a new sensor (a made-up strap on the PC, `bless`, 111 bpm) | ✅ at once |
| Request from the Edge in the phone's logs and HCI snoop log while "attempting to connect" | ❌ none arrives |
| Edge software, Android, its Bluetooth module, `HeartStrap` since it last worked | unchanged |
| The build of 28.12 (`research/watch-heart-rate`) | ❌ fails the same way: not the later changes |
| Restart: heart rate switch, phone Bluetooth, phone, Edge; phone link of the Edge off | ❌ no help |
| Phone removed from the Edge, then add the sensor | ✅ added, 152 readings |
| ... then the phone paired again | ❌ the sensor showed "disconnected" |
| Sensor removed and added again, several tries | ✅ in the end |

- A success on the phone: the link of the Edge drops and returns within a second, then "heart rate goes to Edge 1050" **without** "as before".
- The app cannot tell a link of a remembered Edge from a sensor that listens: it shows **check Edge** then. Trust the Edge.
- Fallback for a ride: Broadcast Heart Rate on the watch.

Failed again the same day, sensor not removed: after an app update and an Edge restart (18:57) the Edge linked for Garmin Connect but
neither subscribed nor read the sensor; the Edge said "searching" / "disconnected". (unverified) Garmin Connect's link comes first and the
Edge cannot then reach the same phone as a sensor. A strap with its own address (a PC) was taken at once: a small box fed by the phone
would avoid the clash; how it reconnects over several Edge restarts is not tried.

**Pairing the Edge with the phone again** (stuck at 1/6 in Garmin Connect until all of this): remove it in Garmin Connect; forget it in the
phone's Bluetooth settings, also an entry that has only its address; on the Edge tap the phone under Connected Features > Phone to forget
it; Force stop Unf\*cked and Garmin Connect; restart the phone; pair from the Edge and Garmin Connect; only then open Unf\*cked.

Throwaway Android code, one screen, one log. The two halves are independent. **B first**: it needs no secret protocol, a made-up number is
enough, and if it fails the recorded ride is out of reach.

| # | Question | Pass |
|---|---|---|
| B1 | Garmin Connect is running, the Edge is linked: does the Edge find the phone as a heart rate sensor and connect? | a made-up 111 bpm on the Edge |
| B2 | Do battery, routes and rain still work meanwhile? | all three |
| B2a | LiveTrack for at least 30 min, watched from another device | the point keeps moving, no longer gaps than without the strap |
| B2b | inReach linked as always (phone, Edge) | stays linked, a test message goes out and one comes in |
| B3 | Short test ride: is it in the ride, uploaded by itself? | heart rate chart in Garmin Connect and Strava; delete the ride after |
| B4 | Next day, Edge on, phone in the pocket | connects by itself, nothing touched |
| A1 | Garmin Connect is running: does the Epix offer the Multi-Link service to our app and accept a request for heart rate? | a number at least every 5 s for 10 min |
| A2 | What does the watch show? | its normal face, nothing to confirm |
| A3 | Walk away and come back; restart the phone | starts again by itself |
| A4 | 2 h ride: battery of watch and phone, Garmin Connect, notifications | nothing else breaks |

A fails -> no way with the Epix. B fails, A passes -> only way b, on our screen.

## 4. Smaller help in our Heart field
Neither removes the button, both remove "tap through the sensors on the Edge".
- **Say it early:** no heart rate in the first seconds of a ride -> "NO HEART RATE, start it on the watch" instead of only `--`.
- **Never stop looking:** a field may listen to an ANT+ heart rate strap itself ([AuxHR](https://github.com/flyingflo/AuxHR) does), and the watch
  [broadcasts on ANT+ as well](https://support.garmin.com/en-US/?faq=Zj1947s6pqAHzBCAhLhrC9). So Heart could pick up a broadcast started 20 min late. Only in our field, not in the recording. To check: does it
  disturb the sensor paired in the Edge?

## With the Epix, today
1. Put Broadcast Heart Rate on a hot key, start it **before** the Edge is switched on, so it falls into the Edge's search.
2. For useful screens instead of the black one: a copy of the Bike activity on the watch with
   [Broadcast Heart Rate on](https://www8.garmin.com/manuals-apac/webhelp/epix/EN-SG/GUID-BB576E52-1B8F-4EAA-8C9C-3407EEF44B5A-4265.html) and time, battery etc. as its data screen. It must be started, and discarded at the end
   or the ride is there twice. Leaving it for a widget may [stop the broadcast](https://forums.garmin.com/developer/connect-iq/f/discussion/351008/watch-app-that-sends-heart-rate-sensor-data-to-edge-device) (disputed).

## Recommendation
1. ✅ Built into the Android app, one switch. Next: a ride with LiveTrack and the inReach.
2. LiveTrack or the inReach suffers -> strap or arm band now, or a watch from the Garmin Link list when the Epix is replaced anyway.
3. The early hint in Heart is worth it in both cases, also for other riders.
