# How Redline is put together

Read this before adding code or changing data that another area reads.

## The one big rule
`core/` holds the game's rules and never touches the screen. It can run a whole career with no window open. `view/` and `ui/` only draw what `core/` tells them and send back the player's choices.

```
data/  ->  core/  ->  view/ and ui/
              ^            |
              +- commands -+
```

`tests/shared/test_core_rules.gd` fails if code in `core/`:
- uses nodes, scenes, input, the display or anything in `ui/`, `view/` or `app/`
- uses global randomness (`randf()`, `randi()`, `shuffle()`, `pick_random()`) or the clock

## Who owns what

| Folder | Holds |
|---|---|
| `core/race` | Race and qualifying simulation |
| `core/team` | Drivers, car development, staff, sponsors, money, home base |
| `core/career` | Calendar, points, promotion, rule changes, saved games |
| `core/shared` | The shapes below, as checks (`shapes.gd`) |
| `data` | Teams, drivers, tracks and text, as JSON |
| `assets/models`, `tools/blender` | 3D models and the scripts that make them |
| `assets/audio` | Sound |
| `ui` | Visual style and screens. `ui/app.tscn` switches between screens |
| `view` | The live 3D race |
| `app` | The main scene, which only opens `ui/app.tscn` |
| `android`, `export_presets.cfg` | Phone builds |
| `tests/<area>` | Tests for that area. `tests/screens` holds the scenes to photograph |
| `tools` | Commands, listed in `CLAUDE.md` |

## Conventions
- **Plain data.** Everything that crosses a folder boundary is a Dictionary that survives being saved as JSON: text keys, and values that are text, numbers, true/false, null, lists or Dictionaries. No Objects, Vectors or Colors.
- **Numbers from JSON are floats.** Wrap them in `int()` where a whole number matters. Store any integer that can pass 2^53, such as `RandomNumberGenerator.state`, as text.
- **Units.** Ratings are 0 to 100. Fractions are 0 to 1. Times are seconds, distances meters, speeds meters per second. Ids are lowercase text such as `"kestrel_1"`. Colors are `"#rrggbb"`.
- **Laps and positions count from 1.** A lap fraction runs from 0 at the start line to just under 1.
- **Same seed, same race.** Use a `RandomNumberGenerator` seeded from the setup or passed in. The same setup, with the same commands at the same times, always gives the same result.
- **Changing a shape.** Adding an optional field is fine in any PR. To rename, remove or require one, update this file, `core/shared/shapes.gd` and every user of it in the same PR.
- **Made-up names only**, in data and in tests.

## Shapes
`Shapes.check("race_setup", value)` returns a list of problems, empty when the value is good. Fields marked `?` are optional. Extra fields are allowed.

### driver
`id, name, code` (3 letters), `team_id, speed, tire_care, racecraft, wet_skill, nerve, trust`

### car
`power, grip, cooling, reliability`

### team
`id, name, color, car, crew, habits`
- `crew`: `speed, consistency` (pit crew) and `engineer` (how narrow the forecasts are), all ratings
- `habits`: `rain_gamble, early_pit, aggression`, all 0 to 1

### track
`id, name, length_m, laps, base_lap_s, points, width_m, speed_profile, zones, pit_entry, pit_exit, pit_loss_s, tire_wear, fuel_use, power_demand, grip_demand, overtaking, rain_chance, heat, pit_points?`
- `points`: `[[x, y, z], ...]` in meters, y up, along the center line in driving order. They are equally spaced and form a closed loop: the first is the start line, and is not repeated at the end. So lap fraction `f` is at index `f * points.size()`.
- `pit_points`: the same, but open, from `pit_entry` to `pit_exit`
- `speed_profile`: relative speeds at equally spaced lap fractions
- `zones`: overtaking places, `[{start, end}]` as lap fractions
- `pit_entry`, `pit_exit`: lap fractions. The pit lane may cross the start line.
- `tire_wear`, `fuel_use`: 1.0 is normal. `overtaking`: higher is easier. The rest are fractions.
- A race at normal speed lasts 6 to 8 minutes, for example 12 to 16 laps of 30 to 38 seconds.

### race_setup
`seed` (0 to 2^32 - 1), `track, teams, drivers, entries`
- `entries`: one per car, `{id, driver_id, team_id, player, grid, start_tire, setup, plan}`
- `player`: true for the player's two cars. `setup`: -1 to 1. `plan`: `[{lap, tire}]`

### command
`type, car, value?, tire?, crew?`

| `type` | Other fields |
|---|---|
| `pace` | `value`: `save`, `steady` or `attack` |
| `pit` | `tire`: `sprint`, `steady` or `wet`. `crew`: `careful` or `quick` |
| `cancel_pit` | none |
| `order` | `value`: `none`, `hold` or `let_by` |

### race_state
What the live race and its screens draw, for one moment: `t, lap, laps, phase, rain, wetness, cars`
- `phase`: `grid`, `racing` or `finished`
- `cars`, in race order: `{car, driver_id, team_id, position, lap, lap_fraction, lateral, speed, status, tire, tire_wear, tire_age, fuel_laps, pace, stops, gap_leader_s, gap_ahead_s, last_lap_s, best_lap_s, tire_laps_low, tire_laps_high}`
- `lateral`: -1 is the left edge of the track, 1 the right. `tire_wear`: 0 is new, 1 is finished.
- `status`: `racing`, `pit_lane`, `pit_box`, `finished` or `out`. In the pit lane, `lap_fraction` keeps moving from `pit_entry` to `pit_exit`.
- `tire_laps_low` and `tire_laps_high`: the engineer's forecast of laps left. The true number stays inside `core/race`.

### event
`t, lap, type, car, other?, reason?, data?`

### race_result
`track_id, laps, order, events, weather`
- `order`, winner first: `{car, driver_id, team_id, position, grid, dnf, dnf_cause, time_s, best_lap_s, stops, orders_against, points?}`
- `core/race` leaves out `points`. `core/career` adds it before passing the result to `core/team`.

### save
`format, app_version, saved_at, career, race`
- `format`: a whole number, raised on each change to the saved format, with a migration and a test that loads the previous version
- `saved_at`: supplied by the caller, since rules code never reads the clock
- `career`: everything owned by `core/career` and `core/team`
- `race`: a race snapshot when the player left mid-race, otherwise null

## Entry points
- **Race:** `RaceSim.create(setup)`, `advance(seconds)`, `command(command)`, `state()` (a race_state, smooth between steps), `take_events()` (events since the last call), `is_finished()`, `result()`, `snapshot()` and `RaceSim.restore(snapshot)`. `QualifyingSim` is alike and returns the grid.
- **Team:** static functions on `TeamWorld` in `core/team/team_world.gd`. `race_entries()` returns the `teams`, `drivers` and `entries` parts of a race_setup.
- **Career:** builds the race_setup from the calendar's track and `TeamWorld`, then applies the race_result. It alone reads and writes saved games.
- **Screens:** each has `show_data(data: Dictionary)` and an `action(name, payload)` signal, so no screen reads the rules directly.

## Tests
A test is `tests/<area>/test_*.gd`, extends `TestCase` (`tests/support/test_case.gd`), and has functions named `test_*`. `SampleData` in `tests/support` makes valid example shapes. Any script error during a test fails it.

To photograph a screen, add a scene at `tests/screens/<name>.tscn` that shows it with made-up data.
