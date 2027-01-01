# Research: too many courses on the watch and the Edge

Date: 2026-12-31. Status: **over Bluetooth the watch lists its courses and takes new ones but deletes none; our own watch app adds and deletes, tried on the Epix 2027-01-01 (see Next).** (unverified) = one user's report, or our own conclusion.
Devices: Epix Gen 2 (33 courses on it), Edge 1050, Pixel 9 XL with our Android app, Garmin Connect, routes from Komoot.

Wanted, in the Unf\*cked Android app, for the watch and for the Edge:
1. See how many courses are on the device, and which.
2. Delete one: swipe, red bin, gone, **Undo** at the bottom, no "are you sure?".
3. Delete all with one button.
4. Komoot does not put them back at the next sync.
5. At most 5 on each device, the rest goes by itself.
6. No computer.

LiveTrack and the inReach must work exactly as before, as with the [heart rate from the watch](watch-heart-rate.md).

**Decided 2026-12-31:** no cable, everything from the phone. Komoot's automatic sync may go: routes come as GPX to the phone, and our app hands each one to the
watch, to the Edge or to both.

## Answer
```
Komoot, a file --GPX--> Unf*cked on the phone: the one list --"Watch"--> Epix     at most 5
                                                            --"Edge"---> Edge     at most 5
```
- **The direction is right and solves half of it alone:** with Komoot off nothing arrives unasked, and the phone knows what should be where. Undo is easy too: the route is still on the phone.
- **The open question is the last step, phone -> device.** Two ways can both put a course there *and* take it away:

| | A: Bluetooth, Garmin's own protocol | B: a small Connect IQ app of ours on each device |
|---|---|---|
| Delete the 33 old ones | ✅ if it works | ❌ only what it has brought itself |
| Swipe on the phone -> gone from the device | ✅ in seconds, device in the pocket | when our app on the device is opened: Garmin asks "open?" on the device first |
| At most 5 by itself | ✅ | ✅ each time it is opened |
| Allowed by Garmin | ❌ reverse engineered, an update can end it | ✅ |
| Next to Garmin Connect, LiveTrack, inReach | ❓ **decides everything** | ✅ goes through Garmin Connect |
| Work | protocol, FIT writer | two device apps, FIT writer |

- **First A, and first its one question** (probe G1, [Course test](https://github.com/DruceWihlis/edge-unfucked/blob/research/course-cleanup/android/coursetest/README.md)). Closed -> B.
- Only *putting* a course on one chosen device works today: share the GPX to Garmin Connect, *Send to device*. It cannot delete.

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
- Watch: [one at a time](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/335066/deleting-courses-on-the-watch) (fenix 7, same software as the Epix).

## 3. The phone as the one list
Needed for A and for B alike, so it can be built whatever the probe says:
- Each route gets two switches, **Watch** and **Edge**, next to what it has now. A sixth one on a device: the oldest there goes, unless it is pinned.
- Swipe, red bin, Undo: the row goes at once, the device is told when the Undo bar goes (6 s, as today).
- What is on the device counts, not what we have sent: "on your watch" only after the device has confirmed it.
- **A FIT course writer:** devices take courses as FIT, we have GPX. Turn cues are not in a GPX; whether the devices make their own from the map is to be checked.
- `RouteStore` throws the track away once the surface is known. A course needs it, so it has to stay.

## 4. Way A: Bluetooth
- The heart rate branch already speaks Garmin's [Multi-Link protocol](https://gadgetbridge.org/internals/specifics/garmin-protocol/) with the Epix, next to Garmin Connect.
  Files go through another service of it, GFDI (service 1).
- What is known there: a directory of files, courses are [FIT type 6](https://github.com/roleohibachi/gadgetpage), messages to
  [delete (5006) and to flag as archived or erased (5008)](https://github.com/vuongvm812/noop/issues/1). Whether an Epix deletes a course on them: no report found.
  Gadgetbridge itself writes that the effect of the flag is not confirmed.
- **Biggest risk: Garmin Connect holds GFDI all the time.** A service taken by another app answers
  [`ALREADY_IN_USE`](https://gadgetbridge.org/internals/specifics/garmin-protocol/). For heart rate that was no problem because Connect did not have it open. For files it probably is (unverified).
  Another project reports that the two apps [push each other out](https://github.com/vuongvm812/noop/issues/35), likely because each closes all handles when it starts. We never send that, but Garmin Connect may.
- G1 on the Epix: open at once on channel 2813, given back after 5 s. This does not show yet that it is always free. On a Forerunner 165 another project was
  [refused every time while Garmin Connect held the service](https://github.com/vuongvm812/noop/blob/HEAD/docs/GARMIN.md), one app at a time. So our app must take "in use" as normal: wait, try again, keep it short.
- G2, first try: the old directory of the Epix (software 28.08) lists 1 or 2 files and none of the 33 courses. Newer watches use another service over the same link, "FileAccess",
  whose [messages are published](https://github.com/pschmitt/Gadgetbridge/blob/HEAD/GBProtobufGenerator/src/main/proto/garmin/gdi_file_access.proto): a list with types, and a **delete by id** with clear answers.
  On the Epix the list works: 35 courses, 5 s for 217 files. The **delete does not**: it wants a direction, "push" answers "item does not exist", "pull" answers "operation not supported".
- By number (old way): the courses can be read, with their names. Delete (5006, body = the number) is understood and answered `00 02`, no; the flag "archived" (5008) is taken and changes nothing.
  The flags are [rights as in ANT-FS](https://github.com/pschmitt/Gadgetbridge/blob/HEAD/app/src/main/java/nodomain/freeyourgadget/gadgetbridge/service/devices/garmin/messages/SetFileFlagsMessage.java),
  one of them "erase". So: set it, then delete.
- **ExploreSync** (field 22 of the same protobuf, the Epix says it has it): what the Garmin Explore app uses, and Garmin says that
  [deleting there removes a course from the paired devices](https://support.garmin.com/en-AU/?faq=yt9dj8Vyw83Nu425FkBu87). So a way over Bluetooth exists. Its
  [list of lines](https://github.com/pschmitt/Gadgetbridge/blob/HEAD/GBProtobufGenerator/src/main/proto/garmin/gdi_explore_sync.proto) has the type "course" and a mark "deleted"; how a deletion is
  sent to the watch is not public, three guesses are in the test. Mind the inReach, which syncs through Explore too.
- Test 5: setting the right to erase does not help, and **a course we have sent ourselves cannot be deleted directly either**. Sending works (5005, 5003, 5004): in the list after seconds.
  In the Explore sync the watch shows its courses with names and asks for our changes; it read none, because our answer to its question 18 was empty. Test 6 answered it, and
  the watch reacted: a change number and bits for what has changed. The bit for the courses is what test 7 looks for, see
  [Course test](https://github.com/DruceWihlis/edge-unfucked/blob/research/course-cleanup/android/coursetest/README.md). If that is refused too, the Bluetooth way can list and send but not delete, and way B is next.
- **The layout of the delete message (5006) is not public**: Gadgetbridge and two other projects only name it or leave it out. What Gadgetbridge sends to free the watch is the flag
  "archived" (5008), for activities. Whether either removes a course is what G4 has to show.
- Not acceptable: throwing Garmin Connect out ("close all handles"), or asking the rider to stop it. On the Edge that is LiveTrack.
- The watch [decides what it lists](https://github.com/roleohibachi/gadgetpage): the list may be empty although courses are there.
- Gadgetbridge and GadgetPage are AGPL: use the facts, do not copy the code. A watch update can end it.

| # | Probe (at home; G1 to G3 change nothing on the device) | Go on if |
|---|---|---|
| **G1** ([app built](https://github.com/DruceWihlis/edge-unfucked/blob/research/course-cleanup/android/coursetest/README.md), **open, twice, on the Epix, 2026-12-31**; Garmin Connect afterwards still to be confirmed) | Garmin Connect running: ask for GFDI on each channel, give it back after 5 s | "open", and Garmin Connect still syncs |
| G2 (✅ **all 35 listed** by the newer service, 2026-12-31) | ask for the list | it has the courses, as many as the watch shows |
| G3 | Garmin Connect afterwards: sync, notifications, heart rate still there | all as before |
| G4 (❌ direct, ❌ Explore sync by guessing, tests 2 to 7) | delete **one** course | it is gone from the watch, also after the next sync |
| G5 (✅ sent and listed, 2026-12-31; to be looked at on the watch) | send one test course | it is in the list and can be navigated |

G1 says "in use" -> this way is closed, no G2. G1 may be asked of the Edge too, at home. G2 to G5 on the Edge only after the watch has passed, with LiveTrack and inReach
checked as in the heart rate probes.

## 5. Way B: Connect IQ
- An app sees all courses: [`PersistedContent.getCourses()`](https://developer.garmin.com/connect-iq/api-docs/Toybox/PersistedContent.html), also a data field. So our Route field could tell the
  phone app "12 courses on your Edge", with their names. It needs one more permission and memory that Route hardly has.
- It may delete only what it has brought itself: ["working by design"](https://forums.garmin.com/developer/connect-iq/i/bug-reports/toybox-persistedcontent-workout-remove-api-fails-on-device-but-works-in-simulator) says Garmin.
- The other way round is allowed: **an app of ours fetches the course** from the phone app
  ([FIT download](https://developer.garmin.com/connect-iq/api-docs/Toybox/Communications.html), it shows up
  [among the normal courses](https://forums.garmin.com/developer/connect-iq/f/discussion/409907/fit-gets-automatically-saved-and-can-t-be-removed-before-launching-it-as-intent)), owns it and
  removes the sixth. With Komoot's sync off that is "at most 5" by legal means, and swipe to delete would work for them without a cable.
- **It has to be opened on the device.** The phone can ask for that, but the device [shows a question first](https://forums.garmin.com/developer/connect-iq/f/discussion/5983/sending-custom-notification-or-starting-app-from-received-message),
  so that a running activity is not interrupted. The phone would show "5 on your watch, 1 change waiting".
  Whether the background of an app may fetch or remove courses without that is not documented: the first thing to try if we go this way.
- FIT from 127.0.0.1, as we do it with the routes: [reported broken](https://forums.garmin.com/developer/connect-iq/f/discussion/301590/garmin-connect-mobile-android-bluetooth-proxy-comm-http_response_content_type_fit-makewebrequest-broken-on-127-0-01-localhost)
  while the phone has neither Wi-Fi nor mobile data (2022, no fix recorded). At home that does not matter.
- The 33 old ones have to go once by hand on the watch.

## 6. Not chosen
- **A cable** between phone and device (Android's [`MtpDevice`](https://developer.android.com/reference/android/mtp/MtpDevice) could list and delete the files): not comfortable enough. Decided 2026-12-31.
- **Garmin Explore app.** It is Garmin's own and can [delete several courses](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/335066/deleting-courses-on-the-watch) from the phone. But:
  the courses of the watch can end up [on the inReach and fill it](https://forums.garmin.com/apps-software/mobile-apps-web/f/garmin-explore-web/432256/how-do-i-remove-a-device-from-garmin-explore), and
  the watch then leaves [courses to Explore, hard to undo](https://forums.garmin.com/outdoor-recreation/outdoor-recreation/f/fenix-7-series/391487/f7-19-34-about-saving-courses-locations/1861319).
- **Garmin Connect from our app.** The official [Courses API](https://developer.garmin.com/gc-developer-program/courses-api/) is for companies and publishes courses. The unofficial one needs the Garmin password,
  and [deleting there leaves the copy on the device](https://forums.garmin.com/apps-software/mobile-apps-web/f/garmin-connect-web/340816/courses-do-not-sync).

## Next
Bluetooth lists (with names) and sends, but does not delete. The Garmin Explore app did not sync with the watch, so there was nothing to record. **Way B it is, decided 2026-12-31.**

**Way B works on an Epix Gen 2 (2027-01-01):** a route added on the phone came to the watch when the app was opened there (36 -> 37 courses),
and was gone after deleting it on the phone (-> 36).
- `app/watch` (`make courses`, `make sideload-courses`), `Course`, `WatchCourses`, `/v1/courses` on 127.0.0.1.
- The phone server now stays up once the watch has asked; before, it stopped after 15 min and the watch got nothing.
- The watch app looks every 5 min in the background and asks to be opened when the list changed (a background may not touch courses).
  **Not confirmed that the question appears.**
- Error -104 on the watch = no Bluetooth link to the phone.

**The watch lost its pairing during the tests** ("Trouble finding device", cause unknown, our experiments not ruled out). Restarts and
removing it in Garmin Connect did not help. Fixed by: UP > System > Reset > Reset Default Settings, pair again, restore the Garmin
Connect backup (apps and settings came back). Copy the watch by cable before experiments (everything but the maps).

Open: the Edge the same way; does Garmin Connect bring a deleted course back? The course probe app is on the branch
`research/course-cleanup`, not in `main`.
