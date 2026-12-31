# Course test

Throwaway app for [the research](../../docs/research/course-cleanup.md), probe G1. One question: **does the watch (or the Edge) let a second app use its file
service while Garmin Connect runs?** Without that nothing can be listed, sent or deleted over Bluetooth.

It asks for the service, keeps it for 5 s and gives it back. It has no code that reads, writes or deletes a file or closes the connection of another app.
Contents are not logged. It is separate from Unf\*cked and touches nothing of it.

Build: `tools/build_coursetest.sh` (`bin/CourseTest.apk`).

1. **At home, not on a ride:** what Garmin Connect does when a second app asks is not known.
2. Garmin Connect on as always, watch near and connected. Course test: **Ask epix**.
3. Then Garmin Connect: sync by hand, does it still work? Does a notification still reach the watch? If not: Bluetooth off and on.
4. The same with **Ask Edge**.
5. **Share the log.**

| Result | Means |
|---|---|
| OPEN, and Garmin Connect still syncs | go on: read the list of courses (G2) |
| OPEN, but Garmin Connect lost the device | ❌ not next to Garmin Connect |
| IN USE | ❌ Garmin Connect holds it, the Bluetooth way is closed |
| NO ANSWER | try once more; device near, connected in Garmin Connect |

When the question is answered delete this folder and `tools/build_coursetest.sh`.
