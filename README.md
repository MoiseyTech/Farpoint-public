<img src="docs/images/icon.png" width="128" alt="The Farpoint icon: a trail that climbs a mountain to the light on its summit">

# Farpoint

[עברית](README.he.md)

A quiet study timer for the Mac menu bar. You press once and study. Instead of a clock counting down, a trail grows across a landscape, and your breaks are the stops along the way.

![The large view during a break, with a boat on its way to Bora Bora](docs/images/large-view.jpg)

## Why it is different

- **One press.** No subjects to choose. Only a new journey asks you to confirm.
- **Made for coming back.** Returning from a break is the hard part, so it takes one press on the menu bar icon. A card in the middle of the screen tells when a break begins and asks when it is over. If you are late, it shows by how much, and you can close it at any time.
- **Room for a little more.** When the journey is over you can keep studying. The extra time counts up and has its own color in the statistics.
- **The time is hidden** until you point at the picture.
- **The goal is earned.** A journey can have 1 to 8 sessions, and only all of them together reach the end.
- **Never quite the same.** 244 places in shuffled order, each journey at different hours of the day.
- **Honest statistics.** What you planned next to what you studied, breaks, time lost after breaks, and a timeline with a card for every session and break. Any days you choose can be exported as text.
- **Room for noticing.** A quick note or a count of phone touches, saved with the moment in the session.
- **Light and private.** No account, no tracking and no network connection.

![The statistics: the last seven days, and the timeline of one evening (sample data)](docs/images/statistics.png)

## Install

You need macOS 14 or later and Apple's command line tools (`xcode-select --install`). Full Xcode is not needed.

```sh
./build.sh
open "build/Farpoint.app"
```

Run these in the project folder. The script runs the tests and then builds the app for your Mac. A mountain with a trail appears in the menu bar. To have it open by itself, press the gear and turn on `Open when the Mac starts`. If you move the app, turn it on again from the new place.

There is no ready-made download. The app is signed only for the Mac that builds it, so on another Mac macOS will warn before opening a copy.

## Use

![The window before and during a journey, and during a break](docs/images/window.png)

The name of an icon shows in the window while the mouse is on it.

| | |
|---|---|
| Mountain in the menu bar | Opens the window. During a break it is a tent with the minutes left, and after it one press continues studying |
| `⌃⌥T` | Starts or continues from any app |
| Circles under the picture | How many sessions the journey has. Choose before the first one |
| `Break` | Pauses in the middle of a session and keeps the minutes that are left |
| `i` | The clock times of every session and break ahead |
| `Done` / `Finish` | Ends early. If your work is done, the session counts, with only the time you studied |
| `Keep studying` | Extra time after the journey is over. `Done` ends it |
| Pencil and phone icons | A few words, or a count, for the statistics |
| Two windows on the picture | A small window that stays in front of all others. Drag it anywhere, drag an edge to resize it |
| Bars icon | Opens the statistics window, with the export of a week, two weeks, a month or any days |
| `places` | The places you have reached |
| Arrows on the picture | The large view, which can also fill the screen |
| Gear | Length of study and breaks, showing the time always, the question about extra time, opening with the Mac, and quitting |

A day with at least 25 minutes counts towards the streak, and one missed day a week does not break it. The [full guide](docs/GUIDE.md) (in Hebrew) explains every rule.

![The first 84 places](docs/images/places.jpg)

![Twenty journeys through forests, ice, islands and other worlds](docs/images/wilderness.jpg)

![Sixteen new routes from the mountains to Central Park](docs/images/inspirations.jpg)

![Twenty landmark walks through cities, farmland and desert](docs/images/world.jpg)

![Five city walks by day and night](docs/images/cities.jpg)

![Twenty fantasy journeys with their routes](docs/images/realms.jpg)

[Compare the ten terrain journeys from version 0.8 with their closest originals](docs/images/new-places.jpg)

## Your data

Everything stays on your Mac, in `~/Library/Application Support/Farpoint/data.json`, with a copy for each of the last 30 days of use in `Backups` beside it. Updating or deleting the app does not touch it. To start over, quit the app and delete that folder. Until 0.12.1 the app was called Smart Timer. The first launch of Farpoint copies its statistics and settings, and leaves the old folder in place.

To try the app without touching your data, with time running 60 times faster:

```sh
FARPOINT_DATA=/tmp/st FARPOINT_SPEED=60 "build/Farpoint.app/Contents/MacOS/Farpoint"
```

## Known limits

- The shortcut cannot be changed. If another app uses `⌃⌥T`, use the icon.
- Time follows the Mac's clock, so changing the clock during a session changes the session.
- The window is in English only.
- On an Intel Mac it has not been tried. The tests pass with Rosetta, on a Mac with Apple silicon.

## The code

Swift and SwiftUI, with no outside libraries.

| Folder | What is in it |
|---|---|
| `Sources/Core` | Time, journeys, statistics and saving. No interface, covered by `Tests` |
| `Sources/App` | The menu bar, the windows and the drawing |
| `Resources/Places` | Five pictures from night to day for each place, and its trail |
| `Tools/MapMaker` | Paints places from open elevation data |
| `Tools/AddPlace`, `Tools/Daylight` | Turn a painted map into a place |
| `Tools/Icon`, `Tools/Ridgeline` | Draw the app icon, and side-view maps |

Want to change something or add a place? See [CONTRIBUTING.md](CONTRIBUTING.md). Changes in each version are in the [changelog](CHANGELOG.md) (in Hebrew).

## Licence and credits

The code and pictures are under the [MIT licence](LICENSE). Of the 244 places, 78 use open elevation data, including 20 fictional destinations. MapMaker models five fictional cities, 20 landmark walks, 18 wilderness journeys and 16 new landscapes and city scenes in code. The remaining 107 places were made with an AI image generator. The data providers ask to be credited, so keep [CREDITS.md](CREDITS.md) with any copy. `build.sh` also puts it inside the app.

The maps are illustrations. Do not use them for navigation.
