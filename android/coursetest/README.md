# Course test

Throwaway app for [the research](../../docs/research/course-cleanup.md), Epix only. It is separate from Unf\*cked and touches nothing of it.

- Test 1, 2026-12-31: the watch lets us use its file service. **Open.**
- Test 2, same day: the old directory lists 1 or 2 files, **no courses**, although 33 are on the watch.
- Test 3, same day: the newer file service (protobuf) lists **all 35 courses**. Its delete refuses: without a direction "invalid", push "does not exist", pull "not supported".
- Test 4, same day: the files are readable by number, **with names**. The end of the id is not the number, so all numbers are looked through and matched by size. Delete by number
  answers `00 02`, "archived" answers yes; the course stays.
- Test 5, same day: with the right to erase set first (taken only as f0), by number, by id: **all refused, also for a course we had just sent**. Sending works: "Unfucked test" was in the list
  after a few seconds. The Explore sync runs and shows all 35 courses with names, but the watch never read our list: it asks "what has changed?" (18) first, and we said nothing.
- Test 6: answers 18 with a change number (4 forms). When the watch then reads our list, the course is in it as "deleted" (4 forms). Only in a sync of changes, never in a full one: the watch
  also has saved places, and an empty full list could mean "delete all".

Build: `tools/build_coursetest.sh` (`bin/CourseTest.apk`), runs the tests against a pretend watch first. That shows our side is consistent, not that the Epix agrees.

1. **At home, not on a ride.** Garmin Connect on as always, watch near.
2. **Read the courses.** As many as on the watch? With names now? If the numbers do not fit, a search through all of them takes a minute or more.
3. **Delete** one that has a name. For good, there is no copy. 1 to 5 minutes, app open, watch near. "Unfucked test" is a good first one.
4. "GONE": look **on the watch**. Gone there too? Then **DELETE ALL**, it uses the way that worked.
5. Garmin Connect: sync by hand. Does it work, does a notification still reach the watch, do the courses stay away? If not: Bluetooth off and on.
6. **Share the log**, also when nothing worked.

What it keeps to: only what the watch or the file itself calls a course is deleted. The list is read again after the first one and at the end, and it stops
at the first that is refused. It also stops when a file of another kind or a saved place is missing after the first one. The Explore sync names only the one course. Nothing else on the watch is changed, no handle of another app is closed.

When the question is answered delete this folder and `tools/build_coursetest.sh`.
