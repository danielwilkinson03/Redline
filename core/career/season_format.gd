class_name SeasonFormat
extends RefCounted
## The fixed shape of a season: series order, race counts, points and promotion places.
## These are Redline's own balance choices, not real-world figures.

const WEEKS := 26
const FIRST_RACE_WEEK := 3
## Next season's rule change is announced this week, so teams can prepare for it.
const RULES_ANNOUNCED_WEEK := 14

## A series listed here always ends its season on this track, if the track exists.
const FINALE := {"world_title": "aurel_crown"}

## Lowest series first.
const SERIES_ORDER: Array[String] = ["foundry_cup", "meridian_series", "world_title"]
const SERIES_NAMES := {
	"foundry_cup": "Foundry Cup",
	"meridian_series": "Meridian Series",
	"world_title": "Redline World Title",
}
const RACES := {"foundry_cup": 8, "meridian_series": 10, "world_title": 12}
## Teams that swap places between two neighbouring series each year.
const PROMOTION_PLACES := 2

const POINTS := {
	"standard": [30, 24, 20, 17, 14, 12, 10, 8, 6, 4, 2, 1],
	"winner_bonus": [40, 28, 21, 16, 13, 11, 9, 7, 5, 3, 2, 1],
	"deep_field": [30, 26, 23, 20, 18, 16, 14, 12, 10, 8, 6, 5, 4, 3, 2, 1],
}


## 1 for the lowest series, 3 for the highest, 0 if unknown.
static func tier(series_id: String) -> int:
	return SERIES_ORDER.find(series_id) + 1


## Points for one car. A retired car scores nothing.
static func points_for(position: int, finished: bool, fastest_lap: bool, final_round: bool, rules: Dictionary) -> int:
	if not finished:
		return 0
	var table: Array = POINTS.get(rules.get("points_system", "standard"), POINTS["standard"])
	var points: int = table[position - 1] if position >= 1 and position <= table.size() else 0
	if fastest_lap:
		points += int(rules.get("fastest_lap_points", 0))
	if final_round:
		points *= int(rules.get("final_round_multiplier", 1))
	return points
