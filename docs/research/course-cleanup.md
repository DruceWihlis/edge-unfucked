# Research: too many courses on the watch and the Edge

Date: 2026-12-31. Status: **research only, nothing built, nothing tried on a device.** (unverified) = one user's report, or our own conclusion.
Devices: Epix Gen 2 (33 courses on it), Edge 1050, Pixel 9 XL with our Android app, Garmin Connect, routes from Komoot.

Wanted, in the Unf\*cked Android app, for the watch and for the Edge:
1. See how many courses are on the device, and which.
2. Delete one: swipe, red bin, gone, **Undo** at the bottom, no "are you sure?".
3. Delete all with one button.
4. Komoot does not put them back at the next sync.
5. At most 5 on each device, the rest goes by itself.
6. No computer.

LiveTrack and the inReach must work exactly as before, as with the [heart rate from the watch](https://github.com/DruceWihlis/edge-unfucked/blob/research/watch-heart-rate/docs/research/watch-heart-rate.md).

## Answer
- **The flood can be stopped today, without code:** switch off Courses in Komoot's Garmin connection. Without this every other step is mopping with the tap open.
- **The Edge can already delete all and sort by name**, in its own menu. The watch cannot.
- **Deleting from our app: yes with a cable** between phone and device, through a public Android API. All of 1, 2, 3 is possible that way.
- **Deleting over Bluetooth: maybe.** The command is known from reverse engineering, but Garmin Connect probably holds the only door. One read-only probe tells.
- **"At most 5, by itself" is only real over Bluetooth**, or for courses that an app of ours has put there. With a cable it happens when the cable is in.

| Way | Count and list | Delete one / all | At most 5 by itself | Works for | Risk |
|---|---|---|---|---|---|
| Komoot: Courses off | ❌ | ❌ | ✅ nothing new arrives | both | none |
| The Edge's own menu | ✅ on the Edge | ✅ | ❌ | Edge | none |
| **Cable phone - device, in our app** | ✅ | ✅ | when plugged in | both (unverified) | low |
| **Bluetooth, Garmin's own protocol** | ✅ if it works | ✅ if it works | ✅ if it works | ❓ probe | high |
| Connect IQ: read what is there | ✅ names, count | ❌ not allowed | ❌ | both | low |
| Connect IQ: our app brings the courses | only its own | ✅ only its own | ✅ only its own (unverified) | both | medium |
| Garmin Explore app | ✅ | ✅ | ❌ | watch; Edge ❓ | ⚠️ inReach |
| Garmin Connect account, unofficial login | only the online library | ❌ the copy on the device stays | ❌ | - | needs the Garmin password |

## Why they pile up
- Komoot [sends the last 10 planned routes of the past two months](https://support.komoot.com/hc/en-us/articles/6305042991514) to Garmin and never removes old ones.
  You [cannot choose which](https://support.komoot.com/hc/articles/360041441552).
- Garmin Connect passes them on to [every device of the account](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-6-series/262802/garmin---change-in-sync-behaviour) that knows courses.
- It is a copy, not a sync: [three places, none knows of a deletion in the others](https://forums.garmin.com/sports-fitness/cycling/f/edge-530/229797/garmin-connect-courses-api-is-a-mess).
  Renaming a route in Komoot adds a second one.
- Deleted ones can come back at a later sync ([fenix 7](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/335066/deleting-courses-on-the-watch),
  [Edge 130 Plus](https://forums.garmin.com/sports-fitness/cycling/f/edge-130-plus/357167/course-reappearing-after-deleting)). So: source first, then the library in Garmin Connect, then the device.

## 1. Close the tap: Komoot
- Komoot > settings > connections > Garmin: **Courses off, Activities on**. Komoot's help says the two are separate; that rides still arrive afterwards is to be checked once.
- We cannot do it for the rider, and there is no "at most 5" there: all or nothing.
- A route for a ride then goes over by choice:
  - GPX from Komoot -> share to Unf\*cked (as today, for the profile) and to Garmin Connect -> *Send to device*, for one device only; or
  - the Komoot app for Garmin with [Send to device](https://support.komoot.com/hc/articles/5192720671130). It goes to all devices that have that app.
- Idea for our app: after a GPX is added, a button that hands the same file on to Garmin Connect. One share instead of two.

## 2. What the devices can do themselves
- Edge: Navigation > Courses > menu: *Delete* takes [all or several](https://www8.garmin.com/manuals/webhelp/GUID-5BA20A50-BFFF-4418-AE4E-CA719C39EB05/EN-US/GUID-5FB6AF7B-6157-4AFC-B82B-C3AEED568646.html),
  *Sort* has name, distance, date. From Garmin's Edge manuals; the wording on the Edge 1050 is to be checked.
- Watch: [one at a time](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/335066/deleting-courses-on-the-watch) (fenix 7, same software as the Epix), or the files in `GARMIN/Courses` over USB.

## 3. Cable: phone instead of a computer (recommended first)
```
Epix / Edge --USB--> phone: Unf*cked, android.mtp.MtpDevice --> GARMIN/Courses/*.fit
```
- Both devices speak MTP. Android has a public class for it: [`MtpDevice`](https://developer.android.com/reference/android/mtp/MtpDevice) lists, reads and
  [deletes](https://developer.android.com/reference/android/mtp/MtpDevice?hl=sr) files. No root, no Garmin account, nothing reverse engineered. Android asks once per connection.
- Somebody does it already: a small app [writes maps to a fenix](https://github.com/gabreslerwork-jpg/Garmin-shit) from an Android phone this way. One forum answer says a
  [fenix 7 does not work with a phone](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/329525/fenix-7-usb-otg-compatibility), without having tried. So test it.
- Bluetooth is not touched: nothing changes for Garmin Connect, LiveTrack, inReach.
- Needs: the watch's data cable plus a USB-C adapter (or a USB-C to Garmin data cable); for the Edge a USB-C data cable.
- Names: the file name may be a number; the real name is inside the FIT file, so each file is read once.
- **Undo:** the row goes at once, the file is deleted when the Undo bar goes (6 s, as for our own routes). Cable out before that = nothing deleted.
  A copy of each file is kept on the phone for some days, so also "all" can be brought back.
- **At most 5:** cable in -> "33 on your watch. Keep the newest 5?" The rider can pin some.
- Only `*.fit` directly in `GARMIN/Courses` may ever be deleted. That check is the first thing to write and to test.

**Test without code:** plug the Epix into the phone, open Android's Files app, look for the watch, `GARMIN/Courses`. If the files are there and one can be deleted, this way works.
The same with the Edge. It also gets rid of the 33 at once.

## 4. Bluetooth: the comfortable one, one open question
- The heart rate branch already speaks Garmin's [Multi-Link protocol](https://gadgetbridge.org/internals/specifics/garmin-protocol/) with the Epix, next to Garmin Connect.
  Files go through another service of it, GFDI (service 1).
- What is known there: a directory of files, courses are [FIT type 6](https://github.com/roleohibachi/gadgetpage), messages to
  [delete (5006) and to flag as archived or erased (5008)](https://github.com/vuongvm812/noop/issues/1). Whether an Epix deletes a course on them: no report found.
  Gadgetbridge itself writes that the effect of the flag is not confirmed.
- **Biggest risk: Garmin Connect holds GFDI all the time.** A service taken by another app answers
  [`ALREADY_IN_USE`](https://gadgetbridge.org/internals/specifics/garmin-protocol/). For heart rate that was no problem because Connect did not have it open. For files it probably is (unverified).
- Not acceptable: throwing Garmin Connect out ("close all handles"), or asking the rider to stop it. On the Edge that is LiveTrack.
- The watch [decides what it lists](https://github.com/roleohibachi/gadgetpage): the list may be empty although courses are there.
- Gadgetbridge and GadgetPage are AGPL: use the facts, do not copy the code. A watch update can end it.

| # | Probe (Epix only, at home, **reads only**) | Go on if |
|---|---|---|
| G1 | Garmin Connect running: ask for GFDI on each channel | any answer but "in use" |
| G2 | ask for the directory | it has the courses, as many as the watch shows |
| G3 | Garmin Connect afterwards: sync, notifications, heart rate still there | all as before |
| G4 | delete **one** test course | it is gone from the watch, also after the next sync |

G1 says "in use" -> this way is closed, no G2. The Edge only after all four, with LiveTrack and inReach checked as in the heart rate probes.

## 5. Connect IQ
- An app sees all courses: [`PersistedContent.getCourses()`](https://developer.garmin.com/connect-iq/api-docs/Toybox/PersistedContent.html), also a data field. So our Route field could tell the
  phone app "12 courses on your Edge", with their names. It needs one more permission and memory that Route hardly has.
- It may delete only what it has brought itself: ["working by design"](https://forums.garmin.com/developer/connect-iq/i/bug-reports/toybox-persistedcontent-workout-remove-api-fails-on-device-but-works-in-simulator) says Garmin.
- The other way round is allowed: **an app of ours fetches the course** from the phone app
  ([FIT download](https://developer.garmin.com/connect-iq/api-docs/Toybox/Communications.html), it shows up
  [among the normal courses](https://forums.garmin.com/developer/connect-iq/f/discussion/409907/fit-gets-automatically-saved-and-can-t-be-removed-before-launching-it-as-intent)), owns it and
  removes the sixth. With Komoot's sync off that is "at most 5" by legal means, and swipe to delete would work for them without a cable.
- Price: a new app for watch and Edge, a FIT course writer in the Android app (turn cues are lost unless we make them), and the rider probably has to open it on the device to fetch
  (background download of FIT is not documented). Worth it only if G1 fails and the cable is too much bother.

## 6. Not chosen
- **Garmin Explore app.** It is Garmin's own and can [delete several courses](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/335066/deleting-courses-on-the-watch) from the phone. But:
  the courses of the watch can end up [on the inReach and fill it](https://forums.garmin.com/apps-software/mobile-apps-web/f/garmin-explore-web/432256/how-do-i-remove-a-device-from-garmin-explore), and
  the watch then leaves [courses to Explore, hard to undo](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/391487/f7-19-34-about-saving-courses-locations/1861319).
- **Garmin Connect from our app.** The official [Courses API](https://developer.garmin.com/gc-developer-program/courses-api/) is for companies and publishes courses. The unofficial one needs the Garmin password,
  and [deleting there leaves the copy on the device](https://forums.garmin.com/apps-software/mobile-apps-web/f/garmin-connect-web/340816/courses-do-not-sync).

## Recommendation
1. **Today, no code:** Komoot Courses off; Edge: Delete all, sort by name; Epix on the phone's cable, Files app, empty `GARMIN/Courses`.
2. Files app sees the devices -> build **Courses on my watch / Edge** in the Android app over the cable: count, list by name, swipe, Undo, Delete all, keep 5.
3. Probe G1 at the same time. It answers -> the same screen gets Bluetooth as its second way in, and "at most 5" runs by itself.
4. Closed -> decide whether an own Connect IQ app (5.) is worth it. With Komoot off, hardly anything piles up any more.

The screen is the same for cable and Bluetooth: write it against one small interface (list, read, delete), so step 3 does not touch it.
