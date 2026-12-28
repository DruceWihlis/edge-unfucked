# HR test 111

Throwaway app for probe B of [the research](../../docs/research/watch-heart-rate.md): does the Edge take this phone as a heart rate strap,
while it is linked to Garmin Connect on the same phone? It sends a made-up 111 bpm.

It is separate only for the test: it installs next to Unf\*cked and touches nothing of it. The strap itself is
`HeartStrap` + `HeartRate` in the normal app sources, so if the test passes, Unf\*cked gets it as it is. Unf\*cked does not use it yet.

Build: `tools/build_hrtest.sh` (`bin/HRtest.apk`).

| Step | Do | Good |
|---|---|---|
| 1 | Watch not broadcasting. Unf\*cked and Garmin Connect as always. HR test: **Start fake 111 bpm** | "ON, nobody listens yet" |
| 2 | Edge: Sensors > Add Sensor > Heart Rate, choose the phone | green, "111 goes to Edge" |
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
