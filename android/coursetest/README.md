# Course test

Throwaway app for [the research](../../docs/research/course-cleanup.md), Epix only. It is separate from Unf\*cked and touches nothing of it.

- Test 1, 2026-12-31: the watch lets us use its file service. **Open.**
- Test 2, same day: the old directory lists 1 or 2 files, **no courses**, although 33 are on the watch.
- Test 3, same day: the newer file service (protobuf) lists **all 35 courses**. Its delete refuses: without a direction "invalid", push "does not exist", pull "not supported".
- Test 4, same day: the files are readable by number, **with names**. The end of the id is not the number, so all numbers are looked through and matched by size. Delete by number
  answers `00 02`, "archived" answers yes; the course stays.
- Test 5, same day: with the right to erase set first (taken only as f0), by number, by id: **all refused, also for a course we had just sent**. Sending works: "Unfucked test" was in the list
  after a few seconds. The Explore sync runs and shows all 35 courses with names, but the watch never read our list: it asks "what has changed?" (18) first, and we said nothing.
- Test 6, same day: **the watch takes our change number**, it came back in the next sync. One of the four answers made it ask for our collections (10). The third number of that answer had, of
  the bits the watch uses itself (73), only 40 set. So the number says *what* has changed, and one of the other bits (1, 2, 10, 20) should be the courses.
- Test 7: tries these bits one by one until the watch reads our list of lines (26), then five forms of "deleted". Written anew around this one way: list and names come from the same sync in
  seconds, the search through file numbers is gone, and the log is only about the last tap.

- Result of test 7, same day: **the bits were a wrong guess.** With any of them the watch asks for our collections (10) and never for our lines (26). List with names and count works, 11 s.
  No more guessing: the next step is a recording of what the Garmin Explore app really says, or way B.

Build: `tools/build_coursetest.sh` (`bin/CourseTest.apk`), runs the tests against a pretend watch first. That shows our side is consistent, not that the Epix agrees.

1. **At home, not on a ride.** Garmin Connect on as always, watch near.
2. **Read the courses.**
3. **Delete** "Unfucked test". For good, there is no copy. Up to 3 minutes the first time.
4. Look **on the watch**. Gone there too? Then **DELETE ALL**.
5. **Share the log.** Garmin Connect: does it still sync, do notifications reach the watch, do the courses stay away? If not: Bluetooth off and on.

What it keeps to: only the courses on the screen are named as deleted, one that came since stays. Only in a sync of changes, never in a full one: an empty list of saved places could mean "delete
all" there. After the first deletion and at the end it counts the saved places and the other files, and stops if anything else is missing. No handle of another app is closed.

When the question is answered delete this folder and `tools/build_coursetest.sh`.
