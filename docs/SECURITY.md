# Security principles

## Who uses it and where it runs
A game on Daniel's Android phone, installed from this public repo's GitHub releases.

## What matters most
1. The signing key: losing or leaking it breaks safe updates.
2. Saved games.
3. Daniel's personal details staying out of a public repo.

## What could go wrong, and the rule
- **Signing key leaks or is lost:** it lives only in GitHub Actions secrets, with a private backup outside the repo. Never print it in logs or commit it. The secret is `REDLINE_SIGNING_KEY`, and only a merge to `main` receives it. `android/build_apk.sh` refuses to finish if the result is signed with a different key.
- **An update erases saves:** keep the key and app ID fixed, and test each format change against a save from the previous version.
- **A damaged save crashes the game:** check saves when loading, and never overwrite the last good one with one that failed to load.
- **The app reaches too far:** request no Android permission, including internet, unless a feature needs it. Record the reason here. `android/build_apk.sh` fails if the app asks for any. "See the newest version" in Settings opens the phone's browser instead, which needs none.
- **Private data is published:** use made-up data in tests, screenshots and commits.
- **A bad dependency gets in:** pin versions and add only what a feature needs.

## Build automation
- Workflows have read-only permission by default. Only the job that publishes a release gets write access.
- Use `pull_request`, never `pull_request_target`.
- Code from outside contributors never receives secrets.

## Accepted risks
- Android's own backup is on, so saved games are copied to the player's Google account and can come back on a new phone.
- Anyone can read the code and download the game.
- A player can edit their own saved game.
