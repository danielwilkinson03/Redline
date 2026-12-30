class_name GameSession
extends RefCounted
## The career being played: the career, the teams and any race in progress, saved together so
## they can never disagree.
##
## Start, finish and save races through here, not on the Career directly.
##
## `parts` says which scripts make and rebuild each piece:
##   {"team": TeamWorld, "race": RaceSim, "qualifying": QualifyingSim}

## Raise this when the layout of the whole save changes, and add the step to _upgrade().
## Each part has its own SAVE_VERSION for changes inside it.
const FORMAT := 1

const NEWER_VERSION := "newer_version"
const UNREADABLE := "unreadable"
const NOT_FOUND := "not_found"
const SLOT_IN_USE := "slot_in_use"

var career: Career
var team: Object
## The live race or qualifying session, or null.
var live: Object:
	get:
		return _live

var _store: SaveStore
var _slot: String
var _parts: Dictionary
var _live: Object
var _live_race_id := ""
var _week_saved := ""


## Starts a career in an empty slot. Returns {session, error}. A used slot is never overwritten.
static func start(store: SaveStore, slot: String, parts: Dictionary, new_career: Career, new_team: Object) -> Dictionary:
	if store.exists(slot):
		return {"session": null, "error": SLOT_IN_USE}
	var session := GameSession.new()
	session._store = store
	session._slot = slot
	session._parts = parts
	session.career = new_career
	session.team = new_team
	return {"session": session, "error": ""}


## Starts this week's race, or its qualifying. kind is "race" or "qualifying".
## Returns the simulation to run, or null if no race is due.
func start_live(kind: String) -> Object:
	var setup := career.race_setup(team)
	if career.phase != Career.RACE or setup.is_empty():
		return null
	_live = _parts[kind].create(setup)
	_live_race_id = setup["race_id"]
	return _live


## Applies the finished race or qualifying and clears it in the same step, so it can't count twice.
## Returns {result, events}. The race result keeps its debrief data.
func finish_live() -> Dictionary:
	if _live == null or not _live.is_finished():
		return {"result": {}, "events": []}
	var result: Dictionary = _live.result()
	_live = null
	_live_race_id = ""
	if result.has("grid"):
		var places := {}
		for car_id: String in result["grid"]:
			places[car_id] = places.size() + 1
		career.set_grid(places)
		return {"result": result, "events": []}
	return {"result": result, "events": career.finish_race(result, team)}


## Saves everything. Call it after each decision, each lap, and when the app is put away.
## saved_at is the current time in Unix seconds. Older copies are safe whatever is returned.
## in_background keeps a live race smooth: it returns at once, with how the save before went.
func save(saved_at: int, app_version: String, in_background := false) -> Error:
	var content := {
		"format": FORMAT,
		"app_version": app_version,
		"saved_at": saved_at,
		"about": _about(),
		"career": _pack(career, Career.SAVE_VERSION),
		"team": _pack(team, _parts["team"].SAVE_VERSION),
		"race": null,
	}
	if _live != null:
		var data: Dictionary = _live.to_dict()
		var script: Script = _parts[_live_kind(data)]
		content["race"] = {"version": script.SAVE_VERSION, "race_id": _live_race_id, "data": data}
	if in_background and _live != null:
		var before := _store.wait()
		# The race goes on while this is written, so it needs a copy of its own.
		content["race"] = content["race"].duplicate(true)
		_store.write_later(_slot, "live", content)
		return before
	var error := _store.write(_slot, "live", content)
	var this_week := _week_label(content["about"])
	if error == OK and _live == null and this_week != _week_saved:
		if _store.write(_slot, "week", content) == OK:
			_week_saved = this_week
	return error


## Returns {session, error, notices}. Notices, for telling the player:
##   older_save_used     the newest save couldn't be used, so an earlier one was
##   damaged_save_found  a recent save was unreadable, so the last few moments may be missing
##   race_restarted      the career is intact, but this week's race starts again
static func resume(store: SaveStore, slot: String, parts: Dictionary, tracks: Array) -> Dictionary:
	var copies := store.read_all(slot)
	for copy: Dictionary in copies:
		if _is_newer(copy["content"], parts):
			return _failed(NEWER_VERSION)
	var best := {}
	var unusable := []
	var older_race := false
	for copy: Dictionary in copies:
		var built := _build(copy["content"], parts, tracks)
		if built.is_empty():
			unusable.append(copy["path"])
			continue
		built["path"] = copy["path"]
		if best.is_empty():
			best = built
		# A copy from moments earlier with its race intact beats restarting the race.
		elif best["race_lost"] and not built["race_lost"] and built["live"] != null \
				and built["due_race_id"] == best["due_race_id"]:
			store.keep_copy(slot, best["path"])
			best = built
			older_race = true
		if not best["race_lost"]:
			break
	if best.is_empty():
		return _failed(UNREADABLE if store.exists(slot) else NOT_FOUND)

	for path: String in unusable:
		store.set_aside(slot, path)
	if best["race_lost"]:
		store.keep_copy(slot, best["path"])
	var session := GameSession.new()
	session._store = store
	session._slot = slot
	session._parts = parts
	session.career = best["career"]
	session.team = best["team"]
	session._live = best["live"]
	session._live_race_id = best["due_race_id"] if best["live"] != null else ""
	for copy: Dictionary in copies:
		if store.is_week_copy(copy["path"]):
			session._week_saved = _week_label(copy["content"].get("about", {}))
			break
	var notices := []
	if store.has_damaged(slot):
		notices.append("damaged_save_found")
	if older_race or not unusable.is_empty():
		notices.append("older_save_used")
	if best["race_lost"]:
		notices.append("race_restarted")
	return {"session": session, "error": "", "notices": notices}


## What the "continue" screen shows for a slot: {season, week, team_id, series_id, in_race, saved_at}.
static func describe(store: SaveStore, slot: String) -> Dictionary:
	var copies := store.read_all(slot)
	if copies.is_empty():
		return {}
	var content: Dictionary = copies[0]["content"]
	var about: Dictionary = content.get("about", {}).duplicate()
	about["saved_at"] = content.get("saved_at", 0)
	return about


func _about() -> Dictionary:
	return {
		"season": career.season,
		"week": career.week,
		"team_id": career.player_team_id,
		"team_name": team.team_info(career.player_team_id).get("name", ""),
		"series_id": career.player_series(),
		"in_race": _live != null,
	}


static func _week_label(about: Dictionary) -> String:
	return "%d-%d" % [int(about.get("season", 0)), int(about.get("week", 0))]


static func _pack(part: Object, version: int) -> Dictionary:
	return {"version": version, "data": part.to_dict()}


static func _live_kind(data: Dictionary) -> String:
	return "qualifying" if data.get("phase") == "qualifying" else "race"


static func _failed(error: String) -> Dictionary:
	return {"session": null, "error": error, "notices": []}


static func _is_newer(content: Dictionary, parts: Dictionary) -> bool:
	if int(content.get("format", 0)) > FORMAT:
		return true
	if _version_of(content, "career") > Career.SAVE_VERSION:
		return true
	if _version_of(content, "team") > parts["team"].SAVE_VERSION:
		return true
	if content.get("race") is Dictionary:
		var race: Dictionary = content["race"]
		return _version_of(content, "race") > parts[_live_kind(race.get("data", {}))].SAVE_VERSION
	return false


static func _version_of(content: Dictionary, part: String) -> int:
	return int(content[part].get("version", 0)) if content.get(part) is Dictionary else 0


## Changes an older whole-save layout into the current one, one version at a time.
static func _upgrade(content: Dictionary) -> Dictionary:
	return content


## Rebuilds the pieces, or returns {} if the career or teams can't be used.
static func _build(raw: Dictionary, parts: Dictionary, tracks: Array) -> Dictionary:
	var content := _upgrade(raw)
	var career_data := _unpack(content.get("career"), Career)
	var team_data := _unpack(content.get("team"), parts["team"])
	if career_data.is_empty() or team_data.is_empty():
		return {}
	var built_career := Career.from_dict(career_data, tracks)
	var built_team: Object = parts["team"].from_dict(team_data)
	if built_career == null or built_team == null:
		return {}
	if built_team.has_method("validate") and not built_team.validate().is_empty():
		return {}
	var built_live: Object = null
	var due_race_id := String(built_career.due_race().get("race_id", ""))
	# A race that has already counted, or belongs to another week, is dropped without fuss.
	var has_race: bool = content.get("race") is Dictionary and due_race_id != "" \
			and content["race"].get("race_id", "") == due_race_id
	if has_race:
		var script: Script = parts[_live_kind(content["race"].get("data", {}))]
		var data := _unpack(content["race"], script)
		if not data.is_empty():
			built_live = script.from_dict(data)
	return {
		"career": built_career,
		"team": built_team,
		"live": built_live,
		"race_lost": has_race and built_live == null,
		"due_race_id": due_race_id,
	}


static func _unpack(part: Variant, script: Script) -> Dictionary:
	if not part is Dictionary or not part.get("data") is Dictionary:
		return {}
	var data: Dictionary = part["data"]
	if int(part["version"]) < script.SAVE_VERSION:
		var migrated: Variant = script.migrate(data.duplicate(true), int(part["version"]))
		return migrated if migrated is Dictionary else {}
	return data
