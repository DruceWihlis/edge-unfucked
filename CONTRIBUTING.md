# Contributing

- **English only:** code, comments, docs, commits, issues, the website and every text on the device.
- **No personal data:** no real routes, locations, tokens or server credentials. Use the synthetic GPX files in `tools/testdata/`.
- **Design:** follow [docs/design-principles.md](docs/design-principles.md). Garmin's platform limits are in
  [docs/platform-notes.md](docs/platform-notes.md).
- **Another Edge model:** shared logic lives in `app/core/`; add screens, fonts and layout as a new folder next to
  `app/devices/edge1050/`.
- Run `make test`, `make server-test` and `make build-all` before opening a pull request. Add a simulator screenshot for UI changes.
