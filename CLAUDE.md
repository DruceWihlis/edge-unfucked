# Edge Unfucked: rules for agents

Public repo: English only. What lives where: `docs/README.md`. Build, test and release: `docs/development.md`.

- **Every GitHub release ships its screens.** Before releasing X.Y.Z run `tools/screens.sh docs/release-notes/X.Y.Z`, look
  at all five sheets, commit them with the release notes and link them there. A new screen or state goes into
  `tools/screens.txt` in the same change.
- **The status row is the same on every screen, in every state:** clock, phone signal, weather, wind. Check it on the sheets.
- Design rules: `docs/design-principles.md`.
