# Contributing

- **English only:** code, comments, docs, commits, issues, the website and every text on the device.
- **No personal data:** no real routes, locations, tokens or server credentials. Use the synthetic GPX files in `tools/testdata/`.
- **Design:** follow [docs/design-principles.md](docs/design-principles.md). Garmin's platform limits are in
  [docs/platform-notes.md](docs/platform-notes.md).
- **Another Edge model:** the logic is shared; add screens, fonts and layout as a new folder next to `app/devices/edge1050/`.
- **Branches:** once the work of a branch is merged into `main`, delete the branch, on GitHub too. Check first that nothing is left
  behind: `git merge-base --is-ancestor origin/<branch> origin/main`. The `release-v*` branches stay: they hold the files of
  the releases and are never merged.
- Run `make test`, `make server-test` and `make build-all` before opening a pull request. Add a simulator screenshot for UI changes.

## What lives where

```
app/core/              shared logic
app/pairing/           QR pairing
app/daylight/          Daylight's own logic
app/devices/edge1050/  screens, fonts, layout
server/                route server
android/               the phone app
```

## License of contributions

The project is under [PolyForm Noncommercial 1.0.0](LICENSE); commercial licenses are granted separately by the copyright
holder. So that this stays possible, by opening a pull request you agree that your contribution is licensed to everyone
under the project license **and** to the copyright holder (DruceWihlis) under the [MIT License](https://opensource.org/license/mit),
which allows including it in commercial licenses too. You keep the copyright of your work, and you confirm that you have
the right to submit it.

