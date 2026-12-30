class_name SampleData
extends RefCounted
## Small, valid, made-up data for tests and pictures. It is not part of the game.


## A flat oval with a pit lane that crosses the start line.
static func track() -> Dictionary:
	var length := 1600.0
	var count := 200
	var radius := length / TAU
	var points := []
	for i in count:
		points.append(_on_circle(radius, float(i) / count) + [12.0, 0.0])
	var pit_points := []
	for i in 21:
		var bend := sin(PI * i / 20.0) * 15.0
		pit_points.append(_on_circle(radius - bend, 0.95 + 0.1 * i / 20.0))
	return {
		"id": "sample_oval", "name": "Sample Oval", "length_m": length,
		"spacing_m": length / count, "race_laps": 12, "points": points,
		"pit_lane": {"entry_m": 1520.0, "exit_m": 80.0, "points": pit_points},
		"demands": {
			"tire_wear": 1.0, "fuel_use": 1.0, "cooling": 1.0, "reliability": 1.0,
			"power": 0.5, "grip": 0.5,
		},
		"weather": {
			"air_temp_c": [16, 24], "rain_chance": 0.3, "changeability": 0.4,
			"rain_intensity": [0.2, 0.7], "forecast_error": 1.0,
		},
		"surface": {"grip": 1.0, "evolution": 0.02, "wet_grip": 1.0, "drying_rate": 1.0},
		"corners": [{
			"number": 1, "name": "The Bowl", "entry_m": 200.0, "apex_m": 600.0,
			"exit_m": 1000.0, "direction": "right", "min_radius_m": radius,
		}],
		"overtaking_zones": [{"start_m": 1100.0, "end_m": 1400.0, "ease": 0.6}],
	}


## A race for the given number of two-car teams. The first team is the player's.
static func race_setup(seed_value := 7, team_count := 10) -> Dictionary:
	var entries := []
	for team in team_count:
		for seat in 2:
			entries.append(_entry(team, seat, entries.size() + 1))
	return {
		"race_id": "sample_race", "series_id": "sample_series", "seed": seed_value, "laps": 12,
		"rules": {}, "player_team_id": "sample_team_1", "track": track(), "entries": entries,
	}


static func _entry(team: int, seat: int, grid: int) -> Dictionary:
	var rating := 70.0 - team * 3.0
	var hue := Color.from_hsv(team / 10.0, 0.8, 1.0)
	return {
		"car_id": "sample_team_%d_car_%d" % [team + 1, seat + 1],
		"team_id": "sample_team_%d" % (team + 1), "team_name": "Sample Team %d" % (team + 1),
		"color": "#" + hue.to_html(false), "is_player": team == 0,
		"driver": {
			"id": "sample_driver_%d" % grid, "name": "Sample Driver %d" % grid,
			"code": "S%02d" % grid, "speed": rating, "tire_care": 50.0, "racecraft": 50.0,
			"wet": 50.0, "nerve": 50.0, "trust": 50.0,
		},
		"car": {"power": rating, "grip": rating, "cooling": 60.0, "reliability": 80.0},
		"crew": {"engineer": 50.0, "pit_crew": 50.0},
		"habits": {"rain_gamble": 0.5, "early_pit": 0.5, "aggression": 0.5},
		"grid": grid, "start_tire": "steady", "setup": 0.0, "plan": [{"lap": 6, "tire": "sprint"}],
	}


## Runs clockwise seen from above, with z pointing south.
static func _on_circle(radius: float, fraction: float) -> Array:
	return [radius * sin(fraction * TAU), 0.0, -radius * cos(fraction * TAU)]
