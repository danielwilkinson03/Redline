# The look and the screens

Read before adding or changing anything in `ui/`.

## The idea
A night race under floodlights. All colors, type sizes and spacing are in `ui/look/look.gd`; never write a color or font size anywhere else.

- **Racing green, nearly black**, is the background. **Cream** is for words.
- **One solid cream button** per view: the thing to press next. A chosen option has a cream outline instead.
- **Red** is only for bad news: something at its limit, or lost. **Blue** is rain. **Green** is something gained.
- **Team colors** come from the data and appear as ribbons of light.
- **Rev-counter ticks** (`TickGauge`) show every quantity. Solid ticks are certain, hollow ticks are the engineer's range.
- Nothing relies on color alone: tires differ by shape, and gauges have words beside them.
- One decision at a time. Buttons are at least 150 px each way. The main button sits at the bottom, by the thumb.
- Plain words, sentence case, no jargon.

## Where things are
| Path | Holds |
|---|---|
| `ui/app.gd` | The main scene: shows one screen, the navigation bar, back, saving when Android hides the game |
| `ui/screen.gd` | What every screen shares: header, scrolling page, footer, sheets |
| `ui/screens/<id>.gd` | One file per screen |
| `ui/sample/<id>.gd` | Made-up data for that screen, which also documents its keys |
| `ui/connect/<id>.gd` | Joins that screen to the game's rules |
| `ui/parts/` | Shared pieces: `Tap` (every button), `Choice`, `Tabs`, `CarTabs`, `TimingRow`, `TickGauge`, `LineChart`, `StintBar`, `TrackMap`, `TireMark`, `Helmet`, `CarPlan`, `Sheet` |
| `ui/look/ui.gd` | Short builders for words, rows, columns, icons |

Screens: `menu, home, drivers, car, staff, base, sponsors, calendar, standings, prep, qualifying, race, debrief, settings`.

## Connecting a screen
Add `ui/connect/<id>.gd`, and nothing else needs editing. The app finds it by name; without it, the screen shows its sample data.

```gdscript
extends UiConnector

func get_data() -> Dictionary:
	return {...}  # the same keys as ui/sample/<id>.gd

func on_action(name: String, payload: Dictionary) -> bool:
	if name == "sign_sponsor":
		app.game.sign(payload.id)
		app.refresh()
		return true
	return false  # lets the app handle "go" and "back"
```

- `tick(delta)` runs every frame while the screen shows. `closing()` runs before it goes.
- Shared game state lives in `ui/connect/game.gd`, extending `UiGame` (`ui/connect/game_connector.gd`). The app calls its `save()` when Android hides the game, and on back or close.
- If the rules turn the player down, such as when money is short, set `refused = true` in `on_action`, so the player hears the "not allowed" sound.
- Buttons, back, switches, music and decisions that cost money already make their sounds. To give another decision one, add it to `ACTION_SOUNDS` in `ui/app.gd`.
- A screen announces what the player did as `action(name, payload)`. Search the screen's file for `act(` to see them all.
- When the last screen is connected, remove the "sample data" note in `ui/sample/menu.gd`.
- `new_career` when a career exists must ask before replacing it.

## The race screen
- `show_data()` can run every frame. It changes words and gauges in place and never rebuilds a button.
- `data.state` is a `race_state` and the `command` action's payload is a `command`, both from `docs/ARCHITECTURE.md`.
- `mount_view(control)` puts the live 3D race in `RaceWindow`, about 1280 x 1600 px, with the lap and weather over its top 330 px. Until then a flat map of ribbons stands in.
- When `state.phase` is `finished`, the controls give way to a button that sends `race_done` and opens the debrief.
- Pausing sends `pause`; `leave_race` means the player is going to the menu and expects the race to be kept.
- While `data.call` is set, the driver's question replaces the controls.
- `UiSettings.get_all().slow_for_calls` says whether to slow the race for a call.

## Checking
`tests/ui/test_screens.gd` opens every screen at both text sizes, checks that it fits and that buttons are large enough, and presses every button. A new screen goes in `UiApp.SCREENS`, `ui/sample/` and `tests/screens/`.
