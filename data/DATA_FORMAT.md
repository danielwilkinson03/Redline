# World data format

JSON files under `data/`, read-only at run time. SI units unless the key says otherwise.
Ids are lower snake_case strings and never change once merged, because saved games point at them.
Track files are generated: edit `tools/world/track_specs.py`, then run `python3 tools/world/build_tracks.py`.
Every file starts `{"format": 1, ...}`. Ratings are integers 0 to 100 (50 = average for the whole game world).
Season state (points, money, trust, current contracts) is not here: it belongs to the save.

    data/series.json          {"format":1,"series":[...]}
    data/teams.json           {"format":1,"teams":[...]}
    data/drivers.json         {"format":1,"drivers":[...]}
    data/staff.json           {"format":1,"staff":[...]}
    data/sponsors.json        {"format":1,"sponsors":[...]}
    data/tracks/<track_id>.json   one track per file

Field: 10 teams x 2 cars = 20 cars per series, 30 teams in all. The player takes over an existing team, or makes one that buys the entry of the weakest.

## Track

Coordinates are Godot's: metres, right-handed, x = east, y = up, z = south. The road is a closed loop.

- `id`, `name`, `place`, `blurb`
- `strategy`: {`title`, `problem`} plain English shown on the scouting screen
- `length_m`, `spacing_m`: points are evenly spaced along the lap, so point i is at i * spacing_m. The last point joins to point 0; do not repeat it.
- `points`: [[x, y, z, width_m, bank_deg], ...] about every 8 m. Centre line, in driving order. Bank is positive when the road leans into a right-hander. Straight lines between points are accurate enough for the simulation; the 3D view may smooth through them.
- Any position on the lap is `lap distance in metres` from the start/finish line, which is point 0.
- `corners`: [{`number`, `name`, `entry_m`, `apex_m`, `exit_m`, `direction`: "left"|"right", `min_radius_m`}]. entry/exit can wrap past the line (exit_m < entry_m).
- `overtaking_zones`: [{`start_m`, `end_m`, `ease`: 0..1}]. A zone often crosses the start line, and then `end_m` is smaller than `start_m`.
- `sectors_m`: [end of sector 1, end of sector 2]
- `grid`: {`first_slot_m` (behind the line), `slot_gap_m`, `side_offset_m`}
- `pit_lane`: {`side`: "left"|"right", `entry_m`, `exit_m`, `length_m`, `speed_limit_kph`, `box_first_m`, `box_gap_m` (along the pit lane), `width_m`, `points`: [[x, y, z], ...] evenly spaced}. The pit points begin on the road at entry_m and end on it at exit_m.
- `demands`: multipliers, 1.0 = normal, higher = harder: `tire_wear`, `tire_warmup` (time for new tires to reach full grip), `fuel_use`, `cooling`, `reliability`, `dirty_air` (pace lost close behind another car); and shares adding to 1: `power`, `grip`
- `safety_car_chance`: 0..1 per race
- `surface`: {`grip`, `evolution` (grip gained over a weekend), `wet_grip`, `drying_rate`} multipliers
- `weather`: {`air_temp_c`: [low, high], `rain_chance` 0..1 per race, `changeability` 0..1, `rain_intensity`: [low, high] 0..1, `forecast_error` multiplier}
- `race_laps`: races run in real time, so every lap is 1.7 to 2.95 km and every race 20 to 31 km over at least 8 laps. Set it so `tools/race/balance.gd` shows a race of 6 to 8 minutes
- `series_ids`: which series can visit. Foundry has 8 tracks, Meridian 10, World Title 12; 16 tracks in all, some shared.
- `scenery`: {`setting`, `palette`: [hex...], `landmarks`: [{`name`, `at_m`, `side`, `offset_m`}]} hints for the 3D view

## Series
`id` (foundry_cup, meridian_series, world_title), `name`, `tier` (1 = lowest), `blurb`, `car`: {`power_kw`, `mass_kg`, `downforce` multiplier}. Points tables, season length, promotion and rule changes belong to core/career, not here.

## Team
`id`, `name`, `short_name`, `code` (3 letters), `series_id`, `home`, `blurb`, `colors`: {`primary`, `secondary`, `ribbon`} hex. No two of the 30 ribbons look alike, so promoted teams stay easy to tell apart, `car`: {`power`, `grip`, `cooling`, `reliability`} ratings, `pit_crew` rating, `driver_ids`: [2], `staff_ids`: {`race_engineer`, `designer`, `crew_chief`}, `sponsor_ids`: [safe, bold], `starter_pick` (a good first team for a new player), `habits`: {`early_pit` (0.5 = neutral, 1 = always first in), `rain_gamble`, `aggression`, `team_orders`, `adapts` (how fast it learns the player's habits)} all 0 to 1, `habit_note` (the habits in plain English)

Money is not here. `core/team` sets budgets, wages, and sponsor payments and targets.

## Driver
`id`, `first_name`, `last_name`, `code` (3 letters, unique), `number` (unique), `age`, `home`, `ratings`: {`speed`, `tire_care`, `racecraft`, `wet`, `nerve`}, `potential` (best `speed` they could reach), `honesty` (how reliable their radio reports are), `contract_seasons` (0 for a free agent), `blurb`. Free agents are the drivers no team lists. Typical ratings are about 38 in Foundry Cup, 54 in Meridian Series and 74 in World Title.

## Staff
`staff.json` also has `traits`: what each trait means, by role. Each person has `id`, `first_name`, `last_name`, `role`: "race_engineer"|"designer"|"crew_chief", `skill`, `contract_seasons` (0 for a free agent), `trait`.

A "designer" becomes the engineer of one of the three departments when a career starts, chosen by `trait`, and the rules make up engineers for the other two. The ids and roles here stay as they are, because saved games refer to them.

## Sponsor
`id`, `name`, `business`, `kind`: "safe"|"bold", `min_tier`, `blurb`
