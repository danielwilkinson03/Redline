# Redline
A mobile racing simulation and strategy game for Android phones. The player runs the team and watches the simulated race; they never steer a car.
Starter guide: the repo has no code yet. Expand this file in the first build.

## Commands
- Install, build, test and run: none yet. The first build must add them here, including a test command to run before every commit.
- See it working: no way yet. The first build must let Claude open the game and take pictures of it at 1280 x 2856 px without Daniel's phone.

## Layout
- `docs/PRODUCT.md`: what this is for and how to settle a product question. Read before adding or changing a feature.
- `docs/SECURITY.md`: what must stay safe. Read before touching saved data, permissions, sign-in, network code or build automation.

## Rules
### Phone and releases
- Target and test device: Pixel 9 Pro (1280 x 2856 px, 495 ppi).
- Daniel installs by tapping a download on the phone. Never require a computer or `adb`.
- Each merge to `main` that passes its checks publishes a signed APK as a GitHub release that installs over the last one. Set this up in the first build.
- Never change the signing key or the app ID after the first install: that forces an uninstall, which erases saved games.
- GitHub saves pictures of the screens at Pixel 9 Pro size on every branch.

### Saved games
- Saved games survive every update. A change to the saved format ships with a migration and a test that loads a save from the previous version.

### Content
- This repo is public. Tests, examples, screenshots and commit messages use made-up data, never Daniel's personal details.
- Use made-up teams, drivers, cars, sponsors and tracks. No real racing names, logos or liveries. <!-- verify -->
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
