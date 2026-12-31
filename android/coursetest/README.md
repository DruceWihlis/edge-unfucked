# Course test

Throwaway app for [the research](../../docs/research/course-cleanup.md), Epix only. It is separate from Unf\*cked and touches nothing of it.

- Test 1, 2026-12-31: the watch lets us use its file service. **Open.**
- Test 2, same day: the old directory lists 1 or 2 files, **no courses**, although 33 are on the watch.
- Test 3: asks the newer file service (protobuf, with a documented delete), then tries the numbers of the old way one by one. It can also send a course of its own.

Build: `tools/build_coursetest.sh` (`bin/CourseTest.apk`), runs the tests against a pretend watch first. That shows our side is consistent, not that the Epix agrees.

1. **At home, not on a ride.** Garmin Connect on as always, watch near.
2. **Read the courses.** As many as on the watch? From the newer service they have only size and date, no names. The search by number takes a minute or more.
3. Some found: **Delete** one. For good, there is no copy. Then look **on the watch**: gone there too? Still there and the button says **Archive**: try that.
4. Gone on the watch: **DELETE ALL** has appeared.
5. None found: **Send a test course**. Is "Unfucked test" on the watch? Is it in the list of the app, can it be deleted?
6. Garmin Connect: sync by hand. Does it work, does a notification still reach the watch, do the courses stay away? If not: Bluetooth off and on.
7. **Share the log.**

What it keeps to: only what the watch or the file itself calls a course is deleted. The list is read again after the first one and at the end, and it stops
at the first that is refused. Nothing else on the watch is changed, no handle of another app is closed.

When the question is answered delete this folder and `tools/build_coursetest.sh`.
