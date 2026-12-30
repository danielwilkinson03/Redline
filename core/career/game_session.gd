class_name GameSession
extends RefCounted
## The career being played: the career, the teams and any race in progress, saved together so
## they can never disagree.
##
## `parts` says which scripts rebuild each piece:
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
var live: Object

var _store: SaveStore
var _slot: String
var _parts: Dictionary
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


## Saves everything. Call it after each decision, each lap, and when the app is put away.
## saved_at is the current time in Unix seconds. Older copies are safe whatever is returned.
func save(saved_at: int, app_version: String) -> Error:
	var content := {
		"format": FORMAT,
		"app_version": app_version,
		"saved_at": saved_at,
		"about": _about(),
		"career": _pack(career, Career.SAVE_VERSION),
		"team": _pack(team, _parts["team"].SAVE_VERSION),
		"race": null,
	}
	if live != null:
		var data: Dictionary = live.to_dict()
		var script: Script = _parts[_live_kind(data)]
		content["race"] = {"version": script.SAVE_VERSION, "data": data}
	var error := _store.write(_slot, "live", content)
	var this_week := "%d-%d" % [career.season, career.week]
	if error == OK and live == null and this_week != _week_saved:
		if _store.write(_slot, "week", content) == OK:
			_week_saved = this_week
	return error


## Returns {session, error, notices}. Notices are "older_save_used" and "race_restarted".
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
				and built["race_id"] == best["race_id"]:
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
	session.live = best["live"]
	var notices := []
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
		"in_race": live != null,
	}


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
	if content.get("race") is Dictionary:
		var script: Script = parts[_live_kind(content["race"].get("data", {}))]
		var data := _unpack(content["race"], script)
		if not data.is_empty():
			built_live = script.from_dict(data)
	return {
		"career": built_career,
		"team": built_team,
		"live": built_live,
		"race_lost": content.get("race") != null and built_live == null,
		"race_id": built_career.next_race().get("race_id", ""),
	}


static func _unpack(part: Variant, script: Script) -> Dictionary:
	if not part is Dictionary or not part.get("data") is Dictionary:
		return {}
	var data: Dictionary = part["data"]
	if int(part["version"]) < script.SAVE_VERSION:
		var migrated: Variant = script.migrate(data.duplicate(true), int(part["version"]))
		return migrated if migrated is Dictionary else {}
	return data
