class_name FakeTeam
extends RefCounted
## Stands in for TeamWorld with 30 made-up teams, so career tests don't depend on its balance.

const SAVE_VERSION := 2

## {team_id: {name, series_id, rating, money}}
var teams := {}
var player := ""
var calls := []


static func make() -> FakeTeam:
	var team := FakeTeam.new()
	for s in SeasonFormat.SERIES_ORDER.size():
		for i in 10:
			var id := "team_%d_%d" % [s + 1, i + 1]
			team.teams[id] = {"name": "Team %d-%d" % [s + 1, i + 1],
				"series_id": SeasonFormat.SERIES_ORDER[s], "rating": 40.0 + s * 15 + i, "money": 100}
	return team


func team_ids() -> Array:
	return teams.keys()


func team_info(id: String) -> Dictionary:
	return {"id": id, "name": teams[id]["name"], "series_id": teams[id]["series_id"]}


func driver(id: String) -> Dictionary:
	return {"id": id, "name": "Name of " + id}


func set_player_team(id: String) -> void:
	player = id


func race_entries(ids: Array) -> Array:
	var entries := []
	for id: String in ids:
		for seat in 2:
			var number := str(seat + 1)
			var rating: float = teams[id]["rating"]
			entries.append({"car_id": id + "_car_" + number, "team_id": id, "team_name": teams[id]["name"],
				"driver_id": id + "_driver_" + number, "rating": rating, "color": "#3366ff",
				"is_player": id == player,
				"driver": {"id": id + "_driver_" + number, "name": "Driver " + number, "code": "DRV",
					"speed": rating, "tire_care": 50, "racecraft": 50, "wet": 50, "nerve": 50, "trust": 50},
				"car": {"power": rating, "grip": rating, "cooling": 50, "reliability": 50},
				"crew": {"engineer": 50, "pit_crew": 50},
				"habits": {"rain_gamble": 0.5, "early_pit": 0.5, "aggression": 0.5}})
	return entries


func advance_week(ctx: Dictionary) -> Array:
	calls.append({"name": "advance_week", "with": ctx})
	return []


func on_race_result(result: Dictionary, ctx: Dictionary) -> Array:
	calls.append({"name": "on_race_result", "with": result, "ctx": ctx})
	return []


func enter_event(id: String, terms: Dictionary) -> Dictionary:
	if teams[id]["money"] < terms["fee"]:
		return {"ok": false, "reason": "no money"}
	teams[id]["money"] -= terms["fee"]
	return {"ok": true}


func on_event_result(result: Dictionary, terms: Dictionary) -> Array:
	calls.append({"name": "on_event_result", "with": result, "terms": terms})
	return []


func on_season_end(summary: Dictionary) -> Array:
	calls.append({"name": "on_season_end", "with": summary})
	for id: String in teams:
		teams[id]["series_id"] = summary["next_series_of"][id]
	return []


func is_broke(id: String) -> bool:
	return teams[id]["money"] < 0


func change_player_team(old_id: String, new_id: String) -> Array:
	player = new_id
	teams[old_id]["money"] = 100
	teams[new_id]["money"] = 100
	return []


func named(call_name: String) -> Array:
	return calls.filter(func(c: Dictionary) -> bool: return c["name"] == call_name)


func validate() -> Array[String]:
	return []


func to_dict() -> Dictionary:
	return {"teams": teams.duplicate(true), "player": player}


static func from_dict(data: Dictionary) -> FakeTeam:
	if not data.has("teams"):
		return null
	var team := FakeTeam.new()
	team.teams = data["teams"].duplicate(true)
	team.player = data["player"]
	return team


## Version 1 called the player's team "mine".
static func migrate(data: Dictionary, from_version: int) -> Dictionary:
	if from_version < 2:
		data["player"] = data["mine"]
		data.erase("mine")
	return data
