# The look and the screens

Read before adding or changing anything in `ui/`.

## The idea
Screens follow the structure and feel of the original 2014 mobile game: a hub with the team's badge in the middle, a money strip, red buttons and one big bar along the bottom. The artwork, icons, words and names are our own. Never trace, copy or commit anything from the original. All colors, type sizes and spacing are in `ui/look/look.gd`; never write a color or font size anywhere else.

- **Dark slate** pages, with **cream** words in a narrow typeface.
- **Red** (`ACTION`) is for pressing: the bottom bar, hub buttons and the chosen option. Other buttons are slate with a red edge.
- **The team's color** (`Look.accent`, set by the app) marks the money strip, gauges, badge and the player's rows. Put words on it with `Look.ink_on()`, and use `Look.lit()` where it must stand out from slate.
- **Pale red** (`LIMIT`) is bad news, **green** (`GAIN`) good news, **blue** (`WET`) rain.
- **`Gauge`** shows every quantity. A paler part is the engineer's range.
- Nothing relies on color alone: tires carry a letter, and gauges have words beside them.
- Write a date in the season with `Look.date(season, week)`, so every screen words it the same way.
- One decision at a time. Buttons are at least 150 px each way. The main button is the bottom bar, by the thumb.
- Plain words, sentence case, no jargon.
- Tires read **Soft, Hard, Wet** and pace reads **Conserve, Neutral, Push**. Their ids stay `sprint, steady, wet` and `save, steady, attack`, because saved games use them.

## Moving around
There are no tabs along the bottom. `home` is the hub, and screens marked `true` in `UiApp.SCREENS` are the places it leads to: Back from any of them returns to the hub. To open part of a screen, use `app.go(id, view)`.

- `header(title, back, strip, corner)`: the title with "?" on its left. `strip` is usually `balance(money)`; `corner` is a button on the right.
- `footer([...])`: if the last item is a button, it becomes the bottom bar, with Back beside it when the screen has one. So never add a separate "not now" button there. A screen that has Back but no footer gets a Back bar by itself.
- `Mailbox` (`ui/connect/mailbox.gd`) lists everything on the mail screen: jobs, dilemmas and invitations that need an answer, then the letters the rules keep in `career.mail`. Add a new job there and a new letter in `core/career/career_mail.gd`. After a week with news of the player's team, the game opens `mail`. Letters count as read when it closes.
- After a race: `race`, then `results` (finishing order, drivers' table, teams' table, what it paid), then `home`. The first page also leads to `debrief`, which returns to `results`.

## Where things are
| Path | Holds |
|---|---|
| `ui/app.gd` | The main scene: shows one screen, back, saving when Android hides the game |
| `ui/screen.gd` | What every screen shares: header, money strip, scrolling page, bottom bar, sheets |
| `ui/screens/<id>.gd` | One file per screen |
| `ui/sample/<id>.gd` | Made-up data for that screen, which also documents its keys |
| `ui/connect/<id>.gd` | Joins that screen to the game's rules |
| `ui/help/` | The "?" explanations and the cards for new players |
| `ui/race/` | What the live screens and the grid are made of |
| `ui/parts/` | Shared pieces: `Tap` (every button), `Choice`, `Tabs`, `CarTabs`, `TimingRow`, `Gauge`, `LineChart`, `StintBar`, `TrackMap`, `TireMark`, `Portrait`, `TeamBadge`, `HubWheel`, `MoneyBar`, `ActionBar`, `Backdrop`, `CarPlan`, `Sheet`. `TeamPage` is what the team screens extend |
| `ui/season/` | Pieces for the season screens: `SeasonTable` (every table of places and points), `SeasonPage` (subtitle, band, podium), `SeriesCrest`, `Letter`, `Avatar`, `TeamColors` (the paints for a new team) |
| `ui/look/ui.gd` | Short builders for words, rows, columns, icons |

Screens: `menu, new_career, home, mail, popularity, history, drivers, young, car, staff, base, sponsors, money, calendar, round, standings, event, prep, qualifying, race, results, debrief, what_if, replay, season_end, job_offers, settings`.

## Connecting a screen
Add `ui/connect/<id>.gd`, and nothing else needs editing. The app finds it by name; without it, the screen shows its sample data. So does a connected screen while no career is open, unless its `needs_career()` returns false.

```gdscript
extends UiConnector

func get_data() -> Dictionary:
	return {...}  # the same keys as ui/sample/<id>.gd

func on_action(name: String, payload: Dictionary) -> bool:
	if name == "sign_sponsor":
		app.game.session.team.sign_sponsor(app.game.team_id(), payload.id)
		app.game.save()
		app.refresh()
		return true
	return false  # lets the app handle "go" and "back"
```

- `tick(delta)` runs every frame while the screen shows. `closing()` runs before it goes.
- `app.game` is `ui/connect/game.gd`, shared by every connector. `app.game.session.career` and `.team` hold the rules, and `app.game.track(id)` finds a track.
- Call `app.game.save()` after each decision and each lap. During a race it writes in the background, so the picture stays smooth. The app also calls it when Android hides the game, and on back or close. As the app closes it waits for any save still being written, because Godot crashes on the way out otherwise. A test that drops a game without its app must call `save_now()` or `finish_saving()` itself.
- `app.game.is_quick()` is true during a quick race from the menu: a throwaway career that is never saved. Pass it to the race screen as `data.quick`.
- `app.game.finish_race()` files a finished race and puts what the pages after it need in `app.game.last_race`: result, points, money by kind, sponsors' goals and popularity before and after.
- A team's badge comes from `app.game.badge(team_id)`, because the player may have made their own.
- `app.go("home")` is right after any step: it opens the season end or job offers instead when one is due.
- If the rules turn the player down, such as when money is short, set `refused = true` in `on_action`, so the player hears the "not allowed" sound.
- Buttons, back, switches, music and decisions that cost money already make their sounds. To give another decision one, add it to `ACTION_SOUNDS` in `ui/app.gd`.
- The drivers, young, car, staff, base, sponsors and money connectors extend `TeamConnector` (`ui/connect/team_connector.gd`), which saves, redraws, explains refusals and blocks changes during a race.
- Before a choice is made, show what it costs and what it is likely to change: `UiScreen.money_effect()` for money and `Ui.shift()` for anything else. Work both out with the rules' own functions (`WhatIf`, `DepartmentRules.outlook` and so on), never with a second formula in `ui/`. `tests/ui/test_team_screens.gd` checks that each promise comes true.
- A screen announces what the player did as `action(name, payload)`. Search the screen's file for `act(` to see them all.

## The team screens
`drivers`, `young`, `car`, `staff`, `base`, `sponsors` and `money` extend `TeamPage` (`ui/parts/team_page.gd`), after the original's engineers page.
- `wide_page()` reaches both edges. Fill it with `strip()` (a pale heading), `card()` (a face and name beside a dark panel of scores and facts, with slanted buttons under it) and `loose()` for anything else.
- `ask()` opens the sheet that shows what a choice costs and changes. Every choice that spends money goes through it, or shows the same above the bottom bar.
- `young` extends the drivers screen and its connector, for the shared driver card, training and contract talks.
- A driver's one-line summary compares them with the drivers racing in the player's series.

## Help
`ui/help/` lies over the screens and reads them, so a screen needs no wiring for it.
- **The "?" button** is in every header, in the race window and above every sheet. `Guide` finds the topics whose `words` appear on the screen. A new term or choice needs a topic in `ui/help/guide.gd`, or `tests/help/test_guide.gd` fails.
- **Cards for new players** are in `ui/help/tips.gd`: one real choice each, in the first week and the first race weekend. They sit under the screen, or over the race picture, and mark the buttons they are about. Making the choice, "Got it" or leaving the screen ends one; "No more tips" ends them all. `Tips.next()` names screens' fields such as `_step`, so change it when they change.
- The race or qualifying is paused while a card or an explanation is open.
- Tests and pictures of anything else set `HelpLayer.muted`, which hides the cards. `tests/help/help_stage.gd` photographs them; its pictures start with `help_`.

## The live screens
The race, qualifying and replays share their parts, in `ui/race/`:
- `LiveScreen` is the screen: both drivers with one button each, the circuit, three timing rows, the radio and the playback bar. Each screen fills in the functions at its top. `LiveConnector` is the other half: the clock, the live view, the radio and the cameras.
- `show_data()` can run every frame. It changes words and gauges in place and never rebuilds a button.
- `open_page()` puts a page over everything, such as Live timings or Setup, and hides the circuit behind it. `is_deciding()` is true while the player has a choice open, and time slows to about an eighth. `UiSettings.get_all().slow_for_calls` turns that off.
- `data.radio` is a short message, `{id, title, text, bad, quiet}`, with `title` as its headline. `_say()` shows one now, `_tell()` after the one before it, and `_mention()` only if nothing else is waiting, without a sound.
- `mount_view(control)` puts the live view in `RaceWindow`. Until then a flat map of ribbons stands in.
- Pausing sends `pause`; `leave_race` means the player is going to the menu and expects everything to be kept.
- `ui/connect/race_weekend.gd` says which weekend screen the player is on (`screen_for`) and holds what those screens share.

A weekend goes `prep` (track and practice), `qualifying` (the session, then the grid), `prep` again (cars and plan), `race`. The grid also offers to start at once.

**The race.** `data.state` is a `race_state` and the `command` action's payload is a `command`, both from `docs/ARCHITECTURE.md`. Every pit wall choice goes through `RaceSim.command()`. `StrategyPanel` holds them all for one driver. While `data.call` is set, `DilemmaPage` takes over the screen. `data.lights` counts the start lights, and is -1 once the race runs; tests call `skip_lights()`. When `state.phase` is `finished`, a button sends `race_done` and opens `done_screen`.

**Qualifying.** `data.phase` is `live` or `results` (the grid). `data.state` is a `qualifying_state` with a `mark` and `split` for each car from `SectorMarks`. `data.garage` has what `SetupPage` shows for each of the player's cars. `skip` lets the engineers finish at once, and `qualifying_done` moves on to the grid. Cars in the garage reach the live view with the status `garage`, which hides them.

## What-if replays
- The debrief opens `what_if`, where the player picks a lap. `replay` then runs the race from there, and `what_if` compares the two.
- `replay` is the race screen and its connector, extended. Change the pit wall and replays follow.
- A replay lives only in `app.game.last_race`. It never touches `session` and never saves. `test_a_what_if_replay_changes_nothing_real` checks this byte for byte.

## Checking
`tests/ui/test_screens.gd` opens every screen at both text sizes, checks that it fits and that buttons are large enough, and presses every button. A new screen goes in `UiApp.SCREENS`, `ui/sample/` and `tests/screens/`.

`tests/ui/test_career_flow.gd` plays a career in the real app by pressing its buttons. `CareerStage` in `tests/support` photographs a screen partway through a real career; its pictures start with `real_`.

`tests/weekend/test_weekend.gd` plays whole race weekends the same way. `weekend_stage.gd` in `tests/support` photographs them; its pictures start with `weekend_`.
