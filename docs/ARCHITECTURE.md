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
- uses nodes, scenes, input, the display or anything in `ui/` or `view/`
- makes a `RandomNumberGenerator` without setting its `seed` or `state` within three lines
- uses global randomness (`randf()`, `randi()`, `shuffle()`, `pick_random()`) or the clock

## Who owns what

| Folder | Holds |
|---|---|
| `core/race` | Race and qualifying simulation |
| `core/insight` | Forecasts before and during a race, and the debrief and what-if replays after it |
| `core/team` | Drivers, departments and the car, staff, sponsors, money, headquarters, popularity, dilemmas |
| `core/career` | Calendar, points, promotion, rule changes, saved games |
| `core/shared` | The shapes below, as checks (`shapes.gd`) |
| `data`, `tools/world` | Teams, drivers, tracks and text, as JSON, and the script that makes them |
| `assets/models`, `tools/blender` | 3D models and the scripts that make them |
| `assets/audio` | Sound |
| `ui` | Visual style and screens. `ui/app.tscn` is the main scene and switches between screens |
| `view` | The live race, from above by day or close up at night |
| `perf` | The smoothness test |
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
- **Godot files.** Commit the `.uid` and `.import` files next to each source file. `.godot/` is a cache and stays out.

## Shapes
`Shapes.check("race_setup", value)` returns a list of problems, empty when the value is good. Fields marked `?` are optional. Extra fields are allowed.

The files in `data/` are described in `data/DATA_FORMAT.md`. They are the starting world and are never written to. What changes during a career lives in the save.

### track
One file from `data/tracks`, used as is by the rules and the 3D view. Its key fields:
- `id, name, length_m, spacing_m, race_laps, demands, weather, surface, corners, overtaking_zones`
- `points`: `[[x, y, z, width_m, bank_deg], ...]`, the center line in driving order, in Godot's axes with y up. Point `i` is `i * spacing_m` past the start line, which is point 0. The last point joins back to point 0.
- `pit_lane`: `entry_m`, `exit_m` and its own `points`, `[[x, y, z], ...]`. The lane may cross the start line, so `exit_m` can be smaller than `entry_m`.

Every place on a lap is given in meters past the start line. Anything else the simulation needs, such as speed through a corner or time lost in the pits, `core/race` works out from this.

### race_setup
`race_id, series_id, seed, laps, rules, player_team_id, track, entries, event?`
- `event`: the id of a special event. Its laps, track, entries and grid places are already changed to suit, so only screens need it.
- `seed`: 0 to 2^32 - 1. `rules`: this season's rule changes, as a Dictionary.
- `track`: the whole track, not its id
- `player_team_id`: empty when no team is the player's, such as in a simulated race
- `laps`: chosen so a race at normal speed lasts 6 to 8 minutes

### entry
One per car: `car_id, team_id, team_name, color, paint?, trim?, is_player, driver, car, crew, habits, style?, reads?, grid?, start_tire?, gears?, aero?, plan?, practice?, setup?`
- `color`: the team's ribbon of light. `paint` and `trim`: the car's two body colors, made from `color` when missing.
- `driver`: `id, name, code` (3 letters), `speed, tire_care, racecraft, wet, nerve, trust`, and `honesty?` (how well they judge their tires; never shown) and `radio?` (`{right, wrong}`, the record the player sees)
- `car`: `power, grip, cooling, reliability`
- `crew`: `engineer` (how narrow the forecasts are), `pit_crew`, and `engineer_trait?` and `chief_trait?` from `data/staff.json`
- `habits`: `rain_gamble, early_pit, aggression, team_orders?`, all 0 to 1, where 0.5 is neutral
- `style`: a team's signature, such as `late_charge`. `core/race/race_rivals.gd` lists them.
- `reads`: what a rival has learned about the player, `{sure, stop, rain}`: how sure it is (0 to 1), the share of a tire set the player usually uses, and how the player's rain stops turned out (-1 to 1)
- `gears`: `acceleration`, `neutral` or `top_speed`. `aero`: `cornering`, `neutral` or `straights`. Left out, the car's engineer picks. Each suits some tracks; see "Car setup" below.
- `setup`: the single number, -1 to 1, that `gears` and `aero` replaced. Still read, for older saves and the present preparation screen: 0.3 or more means `straights`, -0.3 or less `cornering`, and the engineer picks the gears. `gears` and `aero` win over it.
- `plan`: `[{lap, tire}]`
- `practice`: practice runs spent on each topic, `{tires, rain, pit}`, up to 3 runs in all. Each run narrows that forecast and changes nothing else in the race.

### command
`type, car_id, value?, tire?, crew?, laps?, gears?, aero?`

| `type` | Other fields |
|---|---|
| `pace` | `value`: `save`, `steady` or `attack` |
| `pit` | `tire`: `sprint`, `steady` or `wet`. `crew`: `careful` or `quick` |
| `cancel_pit` | none |
| `order` | `value`: `none`, `hold` or `let_by`. For `let_by`, `car_id` is the car that gives way |
| `answer` | `value`: `agree` or `refuse`, to what the driver just asked. `tire?` and `crew?` when agreeing to stop |
| `send` | Qualifying only. Sends the car out. `laps?`: 1 to 3 flying laps, 1 if left out. `tire?`: the best one if left out. `gears?`, `aero?`: as they are if left out |
| `cancel_lap` | Qualifying only. The car gives up its run and comes in. Before its first flying lap, the attempt is not used up |
| `auto` | Qualifying only. `value`: `on` lets the engineer run the car as rivals run theirs, `off` stops that |

### race_state
What the live race and its screens draw, for one moment: `t, lap, laps, phase, rain, wetness, cars`
- `phase`: `grid`, `racing` or `finished`
- `cars`, in race order: `{car_id, driver_id, team_id, position, lap, lap_m, lateral, speed, status, tire, tire_wear, tire_age, fuel_laps, pace, stops, gap_leader_s, gap_ahead_s, last_lap_s, best_lap_s, tire_laps_low, tire_laps_high}`
- `lateral`: -1 is the left edge of the road, 1 the right. `tire_wear`: 0 is new, 1 is finished.
- `status`: `racing`, `pit_lane`, `pit_box`, `finished` or `out`. In the pit lane, `lap_m` keeps moving from `entry_m` to `exit_m`.
- `last_lap_s` and `best_lap_s` are 0 until the car has completed a lap.
- `tire_laps_low` and `tire_laps_high`: the engineer's forecast of laps left. The true number stays inside `core/race`.

- Extra fields for the screens. Race: `safety_car`, `pit_loss_s` (seconds a normal stop costs). Car: `pit_m` (distance along the pit lane, or -1), `pit_call` (tire waiting for the next stop, or empty), `fuel_margin_laps` (below 0 means short), `trouble`, `heat`, `mistake`, `passing_id`, `radio` (what the driver is asking, `{kind, other_id}`, or null. `kind` is as in the `radio` event).

### qualifying_state
`t, duration, last_call_s, phase, rain, wetness, track_gain, cars_on_track, cars`
- `phase`: `qualifying` or `finished`. `duration`: 720, about 12 minutes. `last_call_s`: no car can leave after this, and one waiting in the garage with no lap yet is sent out then. `track_gain`: 0 to 1, how much of the session has gone. The track gains grip throughout, most of it early.
- `cars`, fastest first: `{car_id, driver_id, team_id, position, phase, on_track, lap_m, lateral, speed, tire, pace, time_s, gap_best_s, lap_clock_s, last_lap_s, sectors, laps_set, run_lap, run_laps, attempts_left, ready_s, can_send, cancel_is_final, auto, gears, aero}`. A car's `phase` is `garage`, `out_lap`, `flying`, `in_lap` or `done` (no attempts left). `time_s` is its best lap, 0 until it has one.
- `sectors`: times of the sectors finished on this flying lap. `run_lap` of `run_laps`: which flying lap of the run it is on, or 0. `ready_s`: seconds until the garage has it ready. `can_send`: a `send` would work now. `cancel_is_final`: a car that cancels now would probably not get out again, so warn the player.
- Don't show a rival's `gears` and `aero`.

### event
`t, lap, type, car_id, other_id?, reason?, data?`. `car_id` is empty for events about the whole race.

| `type` | Meaning, and `reason` or `data` |
|---|---|
| `race_start`, `finish` | `finish` is sent once for each car |
| `overtake` | `car_id` passed `other_id`. Reason: `tires`, `surface` (wet or dry tires), `pace`, `fuel`, `trouble`, `mistake`, `car_and_driver`, `racecraft` or `order` |
| `mistake` | Data: `seconds` lost. Reason: `pace`, `driver`, `worn_tires`, `wet_track`, `pressure` or `contact` (with `other_id`) |
| `trouble` | A fault that slows the car and may end its race. Reason: `heat` or `wear_and_tear` |
| `retired` | Data: `cause`, `crash` or `mechanical`. Reason: as for `mistake` or `trouble` |
| `tires_worn`, `fuel_short` | Warnings worth slowing the race for |
| `rain_start`, `rain_stop`, `track_wet`, `track_dry` | Data: `wetness` |
| `safety_car_out`, `safety_car_in` | Reason: `crash`, `mechanical` or `debris` |
| `call` | The player's command, in data |
| `pit_call` | A rival decided to stop. Reason: `tires`, `weather`, `safety_car` or `habits` (to stop before the player's car `other_id`, whose usual timing it knows) |
| `rival_waits` | A rival put off its stop because it expects the player's car `other_id` to stop first |
| `pit_planned` | A stop from the car's `plan` is due this lap. `cancel_pit` calls it off |
| `plan_dropped` | A stop the player called replaced one planned for before the new tires are half worn |
| `pit_in`, `pit_stop`, `pit_out` | Data: position, tires, seconds stopped, time in the lane. A `pit_stop` with reason `crew_error` went wrong |
| `order_refused`, `order_held`, `order_broken` | A driver ignored `let_by`, a faster one was held behind a teammate, or one stopped obeying `hold` |
| `radio` | One of the player's drivers asks for something. Reason: `tires` (stop, they are worn), `stay` (not yet), `release` (let me past) or `swap` (why give up the place?) |
| `radio_checked` | The old tires are off. Reason: `tires`, `stay` or `silent` (never warned). Data: `right`, `agreed`, and `laps` that were left when they spoke |
| `sent_out` | Qualifying. Data: `tire`, `laps`. Reason: `call`, `plan`, `rain` or `last_call` |
| `flying_lap` | Qualifying. A timed lap begins. Data: `lap` of `laps` in this run |
| `lap_set` | Qualifying. Data: `time`, `position`, and `improved` if it is the car's best |
| `lap_cancelled`, `back_in`, `flag` | Qualifying. The car gave up its run (reason `call` or `mistake`), is in the garage, or the time is up and only laps already begun count. No `flag` if every car used its attempts first |

### race_result
`race_id, track_id, classification, pole_driver_id, fastest_lap_driver_id, events, lap_log, weather, wet?`
- `classification`, winner first: `{position, car_id, team_id, driver_id, status, laps, time, best_lap, grid, dnf, dnf_cause, orders_against, radio_right?, radio_wrong?, trust_change?, points?}`
- `lap_log`: one row per car per lap: `{car_id, lap, t, time, position, tire, tire_age, wear, pace, fuel, wetness, lost}`. `lost` is seconds lost to each cause that lap (`tires, surface, pace, fuel, traffic, mistake, trouble, pit, safety_car, setup`); below 0 is time gained.
- `weather`: the real weather, `{showers: [{start, end, intensity}], start_wetness, drying_rate}`. Forecasts are made from it by adding honest uncertainty. Never show it before the race is over.
- `wet`: true if tires had to cope with a wet track. Drivers learn wet driving from it.
- `core/race` leaves out `points`. `core/career` adds it before passing the result to `core/team`.

### save
`format, app_version, saved_at, about, career, team, race`
- `format`: a whole number, raised on each change to the saved format, with a migration and a test that loads the previous version
- `saved_at`: supplied by the caller, since rules code never reads the clock
- `about`: what the "continue" screen shows
- `career`, `team` and `race` are each `{version, data}`: the part's own `SAVE_VERSION` and `to_dict()`. A part that changes what it saves raises its own version and handles it in `migrate()`.
- `race`: the live race or qualifying when the player left partway, otherwise null. It also has `race_id`.

## Car setup
Each track suits certain gears (`RoadModel.gear_need`, from its corners and straights) and certain aerodynamics (its `demands.power`). A wet track wants gentler gears and more cornering. One choice off costs about 0.3% of lap time, two choices off about 1.2%, in qualifying and the race alike. In a race, low drag also helps passing and wears tires slightly faster, and short gears help the start.

The engineer's suggestion has an error, larger for a weak engineer and smaller after each flying lap. Never show the player `Rules.ideal_gears()`, `Rules.ideal_aero()` or a lap's setup loss: finding the setup is the game.

## Entry points
- **Race:** `RaceSim.create(setup)`, `advance(seconds)`, `command(command)`, `state()` (a race_state, smooth between steps), `take_events()` (events since the last call), `is_finished()` and `result()`. `QualifyingSim` is alike; its `result()` has `grid` (car ids, pole first) and `classification`, and `apply_grid(setup, result)` fills in the grid places. Pause by not calling `advance()`, and speed up by passing it more seconds. `suggest_plans(car_id)` lists sensible tire plans, quickest first.
- **Live qualifying:** what a live screen needs. The present screen sends each car out at set times and runs straight to the end, which still works.
  1. `session.start_live("qualifying")`, then `advance()` with `RaceClock` and draw `state()` and `take_events()`, as for a race. Save when a lap is set and on leaving. If `session.live` is already a `QualifyingSim`, carry on with it.
  2. On the setup page, show `QualifyingAdvice.setup(sim, car_id)` (gears, aero, and how sure of each), `run(sim, car_id)` (tire and laps) and `sim.laps_of(car_id)` for the previous laps. `compare(sim, car_id, a, b)` sets two of them side by side. Keep one `sky(sim, car_id)` for the weather and call its `look(sim.t, sim.rain)`.
  3. "Send out" is `command({type: "send", car_id, laps, tire, gears, aero})`. On `true`, also keep `gears` and `aero` with `RaceWeekend.choose()`, which is how they reach the race. "Cancel lap" is `cancel_lap`.
  4. To skip, send `auto` `on` for the player's cars and call `run_to_end()`. The engineer keeps any gears and aero the player chose, in the entry or with `send`, and picks the rest. A whole session takes about a quarter of a second on a computer, so show that something is happening, or call `advance()` over several frames. When `is_finished()`, call `session.finish_live()`. Its `classification` rows describe each car's best lap, with all of them in `laps`.
  5. For a setup choice before the race, use `QualifyingAdvice.race_setup(RaceSim.create(race_setup), car_id, laps)`, with the number of laps the car set in qualifying.
- **Race advice:** `RaceForecast` (`core/race/race_forecast.gd`) works out plans, stops and orders for the screens. `RaceCalls` (`core/race/race_calls.gd`) spots the moments worth a decision and gives each as a question with commands for its answers. Neither changes the race.
- **Forecasts:** `EngineerForecast.create(sim, car_id)`, kept for the whole race. `rain()`, `tire_life(tire)`, `tires_left()` and `pit_stop(quick)` each give a low and a high. Before the race, make it from `RaceSim.create(setup)`. Screens show these and never `sim.weather`. `tools/insight/check_forecasts.gd` compares them with what happens over many races; run it after changing weather, tires or pit stops.
- **Debrief:** `RaceDebrief.create(setup, result)`, with the exact setup the race started with, then `report()`. Each moment's `places` add up to the grid place minus the finish. "What if" answers re-run the race and take several seconds, so call `what_if.prepare()` and then `what_if.work_out(i)` for each question off the main thread, hand each result to `what_if.put()` on the main thread, and ask for `report()` again. This relies on every pit wall call going through `RaceSim.command()`.
- **What-if replays:** `RaceReplay.create(setup, result)`, then `put(prepare())`, with `prepare()` off the main thread. If `works` is true, `start(lap)` gives a new `RaceSim` from the start of that lap, with the same weather and luck, and `compare(result)` sets its result beside the real one. `RaceRerun` repeats the player's calls and checks the match, for this and the debrief.
- **Team:** a `TeamWorld` object from `core/team/team_world.gd`, made with `TeamWorld.create(seed, series, world)`. It holds every team, and every change goes through it. Screens may read the other rule files directly to preview a choice; `WhatIf` works out what one would do to the money and the team. `race_entries()` returns the entries of a race_setup, and is the one place that turns `data/` and career progress into them.
  - Every tuning number is in `team_balance.gd`. Each subject has its own file: `department_rules`, `staff_rules`, `base_rules`, `sponsor_rules`, `money_rules`, `popularity_rules`, `dilemmas`, `own_team`. `team_migration.gd` turns saves from before departments into today's.
  - **Car:** `team.car` holds four ratings that both cars share. Three departments raise them every week: `aero` (grip), `design` (power) and `manufacturing` (cooling, reliability). `set_budget(team_id, monthly, split)` says what they may spend, with `split` in whole percent adding up to 100. `budget_outlook()` takes the same and says what a month would bring, without changing anything. Work stops while the team is in debt.
  - **Engineers:** staff roles are the three departments, `race_engineer` and `crew_chief`. A department's engineer has `leadership` (how much money they can use) and `technical` (how much they find with it). `candidates(team_id, role)` is who can be hired now: for the player's departments, a short list that changes each month. `reject_candidates()` empties it until then.
  - **Money:** a season has six months. Regular money builds up in `team.month` and is settled when the month ends. Prizes, sponsors' goals and one-off costs are paid at once. `money_month(team_id)` gives `{lines, income, costs, profit, weeks_left}`.
  - **Sponsors:** each pays monthly and sets a goal for every race. `race_goals(team_id)` lists `{slot, sponsor, text, pay, difficulty}`. A deal from an old save may have a season `target` instead.
  - **Popularity:** `team(id).popularity`, 0 to 100. It moves sponsors' offers and what drivers ask. `posts()` is what fans, the press and sponsors said about the player's team: `{season, week, from, name, text, good}`, newest first.
  - **Dilemmas:** `dilemma()` is the open question or `{}`: `{title, from, text, answers: [{text, note}], weeks_left}`. `answer_dilemma(0 or 1)`. Left for two weeks, it takes the second answer.
  - **Own team:** before `Career.create()`, call `found_team({name, series_id, colors: {primary, secondary, ribbon}, badge: {shape, mark}, code?})`. It takes over the entry of the weakest team in that series, `OwnTeam.seller(world, series_id)`. `OwnTeam.problem(world, spec)` says what is wrong, or "". The team's id is `own_team`, which is not in `data/teams.json`, so screens must read names, colors and badge from `team(id)`.
  - `scores(team_id)` rates each side of the team for the hub: `drivers, young_drivers, engineers, car, headquarters`. `to_do(team_id)` lists what needs the player.
- **What teams learn:** `core/team/rival_rules.gd` reads each watched race for habits on both sides. `TeamWorld.rival_notes(team_id)` is the player's notebook on a rival, and `race_entries()` gives rivals their `reads`.
- **Drivers on the radio:** `core/race/driver_radio.gd` decides what the player's drivers say. `RaceCalls` turns it into a question.
- **Career:** `GameSession` in `core/career/game_session.gd` holds the `Career`, the `TeamWorld` and any live race, and is what `ui` talks to. `Career.phase` says what the player can do next. `start_live()` and `finish_live()` run a race weekend; `save()` and `resume()` keep it safe. `GameData.load_all()` reads `data/`.
  - **Moving up:** the best two teams are invited to the series above. While the season is over, `invitation()` is the series that wants the player, or "", and `answer_invitation(accept)` can be changed until the next season starts. No answer means yes. Saying no passes the place to the next team. Prizes, contracts and promotions are settled in `start_next_season()`, once the answer is final.
  - **Mailbox:** `mail` keeps what happened to the player's team as `{id, season, week, type, from, title, text, read}`, newest first. `unread_mail()` counts, `read_mail(id)` marks one. `news` is an older list, kept only so saved games keep their shape.
  - **History:** `history` has one entry per finished season, `{season, champions, player}`. `player` counts `wins` and `podiums`, except in seasons finished before those were kept, so check with `has()`. `finishes(from, to)` counts this season's so far, for whichever team the player ran in each race.
- **Special events:** optional races in quiet weeks. `core/career/special_events.gd` lists them, and works out each season's from the seed. `Career.open_event()` is this week's invitation, and `enter_event(team)` pays the fee and makes it the race that is due, so everything after that works as in any race weekend. They score no points. `core/team/event_rules.gd` pays the prizes. What they cost and pay is in `team_balance.gd`.
- **Quick results:** races the player doesn't watch are decided by `QuickRace` from the `rating` that `TeamWorld.race_entries()` adds to each entry.
- **Saving:** each part of the rules offers `to_dict()`, `static from_dict(d)`, `const SAVE_VERSION` and `static migrate(d, from_version)`. Only `core/career` reads and writes save files. `ui/app.tscn` calls it when Android puts the game in the background and on a back or close request.
- **Screens:** each has `show_data(data: Dictionary)` and an `action(name, payload)` signal, so no screen reads the rules directly. `ui/connect/<screen>.gd` joins one screen to the rules; see `docs/UI.md`.
- **Live race:** `RaceView` in `view/race_view.tscn` is a Control that fills its parent. Call `setup(race_setup)`, then each frame `show_events(events)` and `show_state(race_state)`, including while paused. `RaceClock` turns pause and speed into the seconds to pass to `RaceSim.advance()`. Also `follow(car_id)`, `set_quality(level)`, the `car_tapped` signal, and `covered_top` and `covered_bottom` for how much the screen hides. `set_camera(mode)` starts as `overhead`: the whole circuit by day with cars as discs, which the player drags, pinches and double taps. `whole_track_shown(whole)` says when they zoom in or back out, and `show_whole_track()` zooms out. The other modes, `auto`, `high`, `chase` and `trackside`, are the close 3D cameras. `view/daylight.gd` dresses a track's night model for the day, with each track's ground colors in `LOOKS`. A car's stop is at `box_first_m + n * box_gap_m` along the pit lane, where `n` is its team's order of first appearance in `entries`. It plays the race's own sounds and music.
- **Sound:** the `Sound` autoload in `assets/audio/sound.gd`. Only `ui` and `view` call it.

## Tests
A test is `tests/<area>/test_*.gd`, extends `TestCase` (`tests/support/test_case.gd`), and has functions named `test_*`. `SampleData` in `tests/support` makes valid example shapes. Any script error during a test fails it.

To photograph a screen, add a scene at `tests/screens/<name>.tscn` that shows it with made-up data.
