class_name SeasonPlayer
extends RefCounted
## Plays quick seasons for the team tests: races decided by ratings plus luck,
## one team up and one down between series.

const WEEKS := 24
const RACES := 10

var w: TeamWorld
var series: Array = []
var luck := RandomNumberGenerator.new()
var season := 1
## Called each week with (world, week) to make the player's choices.
var manager := Callable()
var events: Array = []


func _init(world_seed: int, series_ids := ["low", "mid", "top"], world := {}) -> void:
	for i in 3:
		series.append({"id": series_ids[i], "tier": i + 1, "team_count": 10})
	w = TeamWorld.create(world_seed, series, world)
	luck.seed = world_seed + 1


func series_of() -> Dictionary:
	var map := {}
	for id: String in w.team_ids():
		map[id] = w.team(id).series_id
	return map


func race(series_id: String) -> Array:
	var ids := w.teams_in(series_id).map(func(t): return t.id)
	var scored: Array = []
	for e: Dictionary in w.race_entries(ids):
		var broke: bool = luck.randf() < 0.12 - e.car.reliability * 0.001
		var crashed: bool = not broke and luck.randf() < 0.03
		scored.append([-100.0 if broke or crashed else e.rating + luck.randfn(0.0, 3.5), e, broke, crashed])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var rows: Array = []
	for i in scored.size():
		rows.append({
			"driver_id": scored[i][1].driver_id, "team_id": scored[i][1].team_id, "car_id": scored[i][1].car_id,
			"position": i + 1, "grid": i + 1, "dnf": scored[i][2] or scored[i][3],
			"dnf_cause": "mechanical" if scored[i][2] else ("crash" if scored[i][3] else ""),
			"points": maxi(0, 20 - i), "orders_against": 0,
		})
	return rows


func play_season() -> Dictionary:
	var points := {}
	for id: String in w.team_ids():
		points[id] = 0
	for week in range(1, WEEKS + 1):
		events.append_array(w.advance_week({"season": season, "week": week, "season_weeks": WEEKS, "races_by_series": {series[0].id: RACES, series[1].id: RACES, series[2].id: RACES}}))
		if manager.is_valid():
			manager.call(w, week)
		if week % 2 == 0 and week <= RACES * 2:
			for s: Dictionary in series:
				var rows := race(s.id)
				for row: Dictionary in rows:
					points[row.team_id] += row.points
				events.append_array(w.on_race_result({"classification": rows}))
	var standings := {}
	for s: Dictionary in series:
		var ids := w.teams_in(s.id).map(func(t): return t.id)
		ids.sort_custom(func(a, b): return points[a] > points[b] if points[a] != points[b] else a < b)
		standings[s.id] = ids
	var next := series_of()
	for i in 2:
		next[standings[series[i].id][0]] = series[i + 1].id
		next[standings[series[i + 1].id][-1]] = series[i].id
	var area: String = TeamBalance.AREAS[season % 4]
	events.append_array(w.on_season_end({
		"season": season, "standings": standings, "next_series_of": next, "next_rules": {"car_effects": {area: 0.88}},
	}))
	season += 1
	return standings
