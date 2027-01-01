# Contributing

Farpoint is a personal project that stays small on purpose. Bug reports and small fixes are welcome. For a new feature, please open an issue first.

## Before a change

`./build.sh` runs the tests and builds the app. It must pass.

- Never test on real statistics. Set `FARPOINT_DATA` to another folder, as shown in the [README](README.md#your-data).
- `build.sh` replaces `build/Farpoint.app`. Quit a copy that is running from there first.
- New fields in the saved data must be optional, so that older files still open.
- Keep the IDs and the order of the places. Saved journeys use them.
- Symbols of macOS that show an Apple product, such as `iphone`, may only stand for that product. Draw something else instead.
- Try dragging, typing and clicking with a real mouse and keyboard. Events sent from code missed two bugs in version 0.12.0.
- No outside libraries, and nothing that needs the network.
- Every update gets an entry in [CHANGELOG.md](CHANGELOG.md), in simple Hebrew: the version, the date, what it was like before and what it is like now. Then tag the commit, for example `v0.8.0`.
- The window is redrawn only when something changed. Please keep it that way.

## Reporting a bug

Say which version of macOS you have, what you did, what happened and what you expected. The data file holds your study times, so look through it before you attach it.

## Adding a place

[docs/ADD-PLACES.md](docs/ADD-PLACES.md) (in Hebrew, with prompts in English) shows both ways: from elevation data with `Tools/MapMaker`, or from a painted map with `Tools/AddPlace`. Say in [CREDITS.md](CREDITS.md) where the picture came from, and use only sources that allow sharing.
