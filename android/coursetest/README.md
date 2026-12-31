# Course test

Throwaway app for [the research](../../docs/research/course-cleanup.md), Epix only. It is separate from Unf\*cked and touches nothing of it.

- Test 1, 2026-12-31: the watch lets us use its file service. **Open.**
- Test 2, same day: the old directory lists 1 or 2 files, **no courses**, although 33 are on the watch.
- Test 3, same day: the newer file service (protobuf) lists **all 35 courses**. Its delete refuses: without a direction "invalid", push "does not exist", pull "not supported".
- Test 4: the end of each id (340, 14) looks like the number of the old way. If the file there is a course of the same size: read its name, delete it by number, else flag it
  "archived". The list is read after each try.

Build: `tools/build_coursetest.sh` (`bin/CourseTest.apk`), runs the tests against a pretend watch first. That shows our side is consistent, not that the Epix agrees.

1. **At home, not on a ride.** Garmin Connect on as always, watch near.
2. **Read the courses.** As many as on the watch? With names now? If the numbers do not fit, a search through all of them takes a minute or more.
3. Some found: **Delete** one. For good, there is no copy. Then look **on the watch**: gone there too?
4. Gone on the watch: **DELETE ALL** has appeared.
5. Not deleted: **Send a test course**. Is "Unfucked test" on the watch? Is it in the list of the app, can it be deleted?
6. Garmin Connect: sync by hand. Does it work, does a notification still reach the watch, do the courses stay away? If not: Bluetooth off and on.
7. **Share the log.**

What it keeps to: only what the watch or the file itself calls a course is deleted. The list is read again after the first one and at the end, and it stops
at the first that is refused. Nothing else on the watch is changed, no handle of another app is closed.

When the question is answered delete this folder and `tools/build_coursetest.sh`.
