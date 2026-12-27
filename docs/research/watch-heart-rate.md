# Research: heart rate from the watch without touching it

Date: 2026-12-28. Status: desk research, **nothing tried on a real device**. (unverified) = one user's report, or our own conclusion.
Devices: Epix Gen 2 (watch), Edge 1050, Pixel 9 XL with our Android app.

Wanted:
1. Edge and watch are on -> the heart rate is on the Edge. No button, ever.
2. The watch keeps its normal watch face.

## Answer
- Garmin has built exactly this, it is called **Garmin Link**. The Edge 1050 has it in beta. **The Epix Gen 2 is not on Garmin's list of watches.**
- With the Epix there is **no supported way** to get both. Our Android app cannot press "Broadcast Heart Rate" on the watch: we found no
  public API for it.
- One unofficial way may give both: the phone reads the live heart rate from the watch and hands it to our Heart field. It has to be
  proven first, and the number would live **only in our field**, not in Garmin's own heart rate data.
- What works for certain today is a separate heart rate sensor (chest strap or arm band): no broadcast to start, the watch is left alone.

| Way | No button | Watch face stays | Garmin's own heart rate on the Edge | Works with the Epix |
|---|---|---|---|---|
| Garmin Link | ✅ | ✅ | ✅ | ❌ not listed |
| Chest strap / arm band | ✅ put it on | ✅ | ✅ | ✅ not involved |
| **Phone reads the watch, our field shows it** | ✅ if it works | ✅ if it works | ❌ | ❓ needs a probe |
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
Epix, normal watch face --Bluetooth--> our Android app --127.0.0.1, as the battery today--> Heart field on the Edge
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

**Phone -> Edge**
- **Through our field (preferred).** All parts exist: `EdgeService` starts when the Edge connects and stops after it is gone, `BatteryServer`
  answers, `PhoneClient` asks. Add `hr` and its age to a reply. Ask every 2-3 s while the native value is missing; whether the Edge
  keeps that pace is to be measured. An old value is shown as `--`, never as live.
- **As a fake Bluetooth strap.** Would give Garmin's own heart rate everywhere. Known from iPhone apps: with the Edge 1050 the phone link
  may have to be off while pairing, and [Garmin Connect has to be closed](https://airhrm.app/guides/garmin/). That would take away our battery, routes and rain. Not
  tested on Android; a second experiment at most.

**What we would lose with our field:** Garmin's heart rate fields and zones, heart rate in the recorded ride, training load. Our field could
record its own extra curve (`FitContributor`), which Garmin does not treat as heart rate.

### Probe before building anything
A throwaway Android app, one screen, one log. Stop at the first ❌.

| # | Question | Pass |
|---|---|---|
| 1 | Garmin Connect is running: does the Epix offer the Multi-Link service to our app? | service found, Garmin Connect still syncs |
| 2 | Does it accept a request for real-time heart rate? | a number at least every 5 s for 10 min |
| 3 | What does the watch show? | its normal face, nothing to confirm |
| 4 | Walk away and come back; restart the phone | starts again by itself |
| 5 | 2 h ride: battery of watch and phone, Garmin Connect, Edge notifications | nothing else breaks |

If 1 or 2 fails with Garmin Connect running, this way is dead: no workaround by closing Garmin Connect.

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
1. Run probe 1-3 (small, decides everything). ✅ -> build way 3 into the Android app and Heart.
2. ❌ -> strap or arm band now, or a watch from the Garmin Link list when the Epix is replaced anyway.
3. The early hint in Heart is worth it in both cases, also for other riders.
