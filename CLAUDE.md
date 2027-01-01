# Redline
A mobile racing simulation and strategy game for Android phones. The player runs the team and watches the simulated race; they never steer a car.
Built with Godot 4.7.2 and GDScript. `tools/godot.sh` pins the version and downloads it on first use.

## Commands
- Test, before every commit: `tools/test.sh`. Add a word to run only matching files, such as `tools/test.sh race`.
- See it working: `tools/shots.sh`, then open the pictures in `shots/`. It photographs each scene in `tests/screens` at 1280 x 2856 px. Add a word to take only matching ones. Needs `sudo apt-get install -y xvfb mesa-vulkan-drivers`.
- Play the real game step by step, reading and touching each screen: `tools/play.sh`. Run it alone to list the steps. Needs the same install as the pictures.
- Rebuild 3D models: `tools/blender/build.sh`, or `tools/blender/build.sh track <id>` after a track's shape changes. Needs Python 3.13.
- Build the phone download: `android/build_apk.sh`, which makes `build/Redline.apk`. Without the real key it is only a test build.
- Rebuild sounds after changing a script in `assets/audio/scripts`: `python3 assets/audio/scripts/build.py [engines] [effects] [music]`, then `python3 assets/audio/scripts/check.py`. Needs `pip install -r assets/audio/scripts/requirements.txt` and ffmpeg. Never edit the sound files by hand.
- Change a track: edit `tools/world/track_specs.py`, then run `python3 tools/world/build_tracks.py`. Never edit `data/tracks` by hand.
- Check race balance after changing `core/race` numbers or track data: `tools/godot.sh --headless --script res://tools/race/balance.gd -- 10 cinder_quay` (races, then track names; every track if none). Set `ONLY=overview`, `plans`, `calls`, `setup` or `qualifying` for one part.
- Check how hard a whole career is after changing `core/team`, `core/career` or `core/race`: `python3 tools/career/check_careers.py careful --careers 12 --seasons 6` (or `average`, `beginner`, `reckless`; all four if none). Add `--quick` for a fast survey without real races. The top of the file says how.
- Check what special events pay after changing them, prizes or race balance: run `tools/race/events.gd` the same way (races, then event ids).
- Check the engineer's forecasts and the debrief after changing `core/race` or `core/insight`: run `tools/insight/check_forecasts.gd` and `tools/insight/check_debriefs.gd` the same way. The top of each says how.
- Anything else in Godot: `tools/godot.sh <arguments>`

GitHub runs the tests and pictures on every pull request (`.github/workflows/check.yml`) and keeps the pictures as downloads called `pictures-1` and up. Each merge to `main` runs them again before publishing. It also builds the phone download (`.github/workflows/android.yml`).

## Layout
- `docs/ARCHITECTURE.md`: folders, who owns what, and the data that passes between them. Read before writing code.
- `assets/models/README.md`: the 3D models, how to use them, and how they stay fast. Read before changing or adding a model.
- `docs/UI.md`: the visual style, the shared pieces and how to connect a screen to the rules. Read before touching `ui/`.
- `data/`: the starting world (teams, drivers, staff, sponsors, tracks). Fields are listed in `data/DATA_FORMAT.md`.
- `android/icon/`: the app icon. `foreground.svg` sits on `background.svg`, `tinted.svg` is the one-color version for Android's themed icons, and `whole.svg` is for old phones. Keep the drawing the same in all of them, and inside the middle 66 of 108 units so no phone cuts it off.
- `docs/PRODUCT.md`: what this is for and how to settle a product question. Read before adding or changing a feature.
- `docs/SECURITY.md`: what must stay safe. Read before touching saved data, permissions, sign-in, network code or build automation.

## Rules
### Code
- `core/` holds the game's rules and runs without a screen. A test enforces this.
- The same race setup and commands always give the same race.
- Each new screen gets a scene in `tests/screens`.

### Phone and releases
- Target and test device: Pixel 9 Pro (1280 x 2856 px, 495 ppi).
- Daniel installs by tapping a download on the phone. Never require a computer or `adb`.
- Each merge to `main` that passes its checks publishes a signed APK as a GitHub release that installs over the last one. Its version is `1.0.` and the number of commits on `main`, and `android/release_notes.md` tells players how to install it. The newest is always at https://github.com/danielwilkinson03/Redline/releases/latest/download/Redline.apk
- Never change the signing key or the app ID after the first install: that forces an uninstall, which erases saved games. The app ID is `app.redline.racestrategy`.
- Goal: a steady 60 frames per second with a full field. After a change to the 3D race or its artwork, ask Daniel to run the smoothness test in `perf/` on his phone.
- GitHub saves pictures of the screens at Pixel 9 Pro size on every branch.

### Saved games
- Saved games survive every update. A change to the saved format ships with a migration and a test that loads a save from the previous version.
- `tests/career/saves` holds a save from every released version. Add to it; never replace or delete one. `test_saves.gd` (the career part) and `test_real_race.gd` (whole games, races and qualifying) say how when the format changes.

### Content
- This repo is public. Tests, examples, screenshots and commit messages use made-up data, never Daniel's personal details.
- Use made-up teams, drivers, cars, sponsors and tracks. No real racing names, logos or liveries. <!-- verify -->
- An id in `data/` never changes or disappears once released: saved games refer to it.
- Use only free assets and data. Record the source and license of each one in `docs/CREDITS.md`, created with the first asset.
- Never present a guess as a real-world fact. If a number has no source, leave it out or label it an estimate on screen.
- No ads, analytics, trackers or paid features.
- Never commit secrets, API keys or passwords. Use environment variables or GitHub Actions secrets.

## Keeping this file current
- When a change alters commands, layout or rules, update this file in the same commit.
- Delete lines that reference files or commands that no longer exist.

## Owner
- Owner (Daniel) is not a developer. After any build or test, summarize in plain English: what ran, whether it passed, and anything he must check himself on his phone.
- Ask him first before spending money or opening accounts, sending or publishing anything outside this repo, or erasing saved app data. Everything else can go ahead if it is safe.
