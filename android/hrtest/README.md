# HR test

Throwaway app for [the research](../../docs/research/watch-heart-rate.md). Garmin Connect runs on the same phone as always.
- **Start fake 111 bpm** (probe B): does the Edge take this phone as a heart rate strap?
- **Start with my watch** (probe A and B together): asks the watch for its live heart rate and passes it on to the Edge.

It is separate only for the test: it installs next to Unf\*cked and touches nothing of it. The strap (`HeartStrap`,
`HeartRate`) and the watch side (`WatchHeart`, `MultiLink`) are in the normal app sources, so if the test passes, Unf\*cked gets them as they are. Unf\*cked does not use it yet.

Build: `tools/build_hrtest.sh` (`bin/HRtest.apk`).

## With the watch
1. Watch: normal watch face, no broadcast, no activity. HR test: **Start with my watch**.
2. Good: "Watch 72" within half a minute, about the number on the watch, and the same on the Edge. The watch asks nothing and keeps its face.
3. Leave it for 10 min. The log gets a line a minute: how many readings, the longest gap.
4. Garmin Connect still syncs the watch, notifications still arrive on it.
5. Walk away without the phone until the number is gone, come back: it returns by itself.

"in use by another channel" in the log = Garmin Connect holds the heart rate. Without a reading for 10 s nothing is sent to the Edge.

## With the fake number
| Step | Do | Good |
|---|---|---|
| 1 | Watch not broadcasting. Unf\*cked and Garmin Connect as always. HR test: **Start fake 111 bpm** | "Fake 111, Edge does not listen" |
| 2 | Edge: Sensors > Add Sensor > Heart Rate, choose the phone | green, "goes to Edge 1050" |
| 2b | Not in the list: switch the phone link off on the Edge, add the sensor, switch it on again | the same |
| 3 | Edge: routes, phone battery and rain on our screens | all still there |
| 3b | Real 30 min outside with LiveTrack on and the inReach linked as always; somebody watches the LiveTrack page | the point keeps moving; the inReach stays linked, a test message arrives |
| 4 | Save the ride | 111 in Garmin Connect and Strava; delete the ride there |
| 5 | Edge off, 5 min, on again; touch nothing | 111 comes back by itself |
| 6 | **Stop**, remove the sensor from the Edge | |

**LiveTrack or the inReach got worse: stop, the test has failed**, even if the heart rate is perfect. Do the test on a ride where nobody
depends on LiveTrack.

It stops by itself after 3 hours. Not good somewhere: **Share the log**.

When the questions are answered delete this folder and `tools/build_hrtest.sh`.
