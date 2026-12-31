extends "res://ui/connect/game.gd"
## The game as the smoothness test runs it: one race and nothing else. It saves each lap, as
## the real game does, but in a folder of its own, so it never touches the player's career.

const FOLDER := "user://smoothness_test"
const SERIES := "foundry_cup"


func opened() -> void:
	_store = SaveStore.new(FOLDER)
	_store.erase(SLOT)


## A full field of the game's own teams, on the grid. `soaked` keeps it raining hard throughout.
func start_race(track_id: String, soaked: bool) -> void:
	var data := world()
	var teams := TeamWorld.create(1, data.series.map(func(s: Dictionary) -> Dictionary:
		return s.merged({"team_count": 10, "races": SeasonFormat.RACES[s.id]})), data)
	var ids: Array = teams.teams_in(SERIES).map(func(team: Dictionary) -> String: return team["id"])
	var career := Career.create(1, ids[0], data.tracks, teams)
	session = GameSession.start(_store, SLOT, _parts(), career, teams).session
	var place := track(track_id)
	var entries: Array = teams.race_entries(ids)
	if soaked:
		# Tires are chosen as the race is made, before the rain below.
		for entry: Dictionary in entries:
			entry["start_tire"] = "wet"
	var sim := RaceSim.create({
		"race_id": "smoothness_test", "series_id": SERIES, "seed": 1, "laps": int(place["race_laps"]),
		"rules": {}, "player_team_id": ids[0], "track": place, "entries": entries,
	})
	if soaked:
		sim.weather.showers.assign([{"start": -100.0, "end": INF, "intensity": 1.0}])
		sim.weather.start_wetness = 1.0
		sim.rain = 1.0
		sim.wetness = 1.0
	# The race a career would start is on a track and in weather of its own.
	session._live = sim


func clean_up() -> void:
	session = null
	_store.erase(SLOT)
