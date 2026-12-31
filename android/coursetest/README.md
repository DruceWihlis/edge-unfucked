# Course test

Throwaway app for [the research](../../docs/research/course-cleanup.md), Epix only. Test 1 asked whether the watch lets a second app use its file service next to
Garmin Connect: **open**, 2026-12-31. Test 2 lists the courses and deletes them. It is separate from Unf\*cked and touches nothing of it.

Build: `tools/build_coursetest.sh` (`bin/CourseTest.apk`), runs the tests against a pretend watch first. That shows our side is consistent, not that the Epix agrees.

1. **At home, not on a ride.** Garmin Connect on as always, watch near.
2. **Read the courses.** As many as on the watch, with the right names?
3. **Delete** one you do not need. For good, there is no copy. Then look **on the watch**: gone there too?
4. Still there: the same button now says **Archive**, the second way. Try that.
5. Gone on the watch: **DELETE ALL** has appeared.
6. Garmin Connect: sync by hand. Does it work, does a notification still reach the watch, do the courses stay away? If not: Bluetooth off and on.
7. **Share the log.**

What it keeps to: only a file that says it is a course, with the name on the screen, is deleted; the list is read again after each one and it stops at the first that
stays. Nothing else on the watch is changed, no handle of another app is closed.

When the question is answered delete this folder and `tools/build_coursetest.sh`.
