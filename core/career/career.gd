class_name Career
extends RefCounted
## One player's career: the season in progress, every series' tables, and what happens next.
##
## The caller follows `phase`:
##   MANAGE      run the team, then advance_week()
##   RACE        the player's race is due: race_setup(), run it, then finish_race(result)
##               The same goes for a special event, once enter_event() has been called.
##   SEASON_OVER show last_summary, then start_next_season()
##   TEAM_LOST   the team went broke: team_offers(), then take_over(team_id)
##
## `team` arguments are the TeamWorld, which holds every team's cars, people and money.
## Functions that move time on return an array of events: {type, team_id, text, data}.

const SAVE_VERSION := 3

const MANAGE := "manage"
const RACE := "race"
const SEASON_OVER := "season_over"
const TEAM_LOST := "team_lost"
const PHASES: Array[String] = [MANAGE, RACE, SEASON_OVER, TEAM_LOST]

const OFFER_COUNT := 3
const MAX_SEED := 4294967295

var career_seed := 0
var season := 1
var week := 0
var phase := MANAGE
var player_team_id := ""
var series_of := {}
var calendar := {}
var tables := {}
var rules := {}
## Set from the announcement until the new season starts.
var next_rules := {}
var next_series_of := {}
var last_summary := {}
## Race choices made before the start: {grid: {car_id: position}, cars: {car_id: {start_tire, setup, plan}}}.
var weekend := {}
## One line per finished season.
var history := []
## Teams the player has run: [{team_id, from_season, from_week}].
var stints := []
## What the player has not yet been told: [{type, team_id, text}]. The screens fill and clear it.
var news := []
## The special event the player has entered and not yet finished, {id, race_id, week, track_id}, or {}.
var event := {}
## Events the player has finished: [{id, race_id, season, week, track_id, places, prize}], where
## places are the team's finishing places, best first, and 0 means out.
var event_log := []

## Track dictionaries by id. Game content, so it is supplied on start and load rather than saved.
var _tracks := {}


static func create(seed_value: int, team_id: String, tracks: Array, team: Object) -> Career:
	var career := Career.new()
	career.career_seed = seed_value
	career.player_team_id = team_id
	career._use_tracks(tracks)
	for id: String in team.team_ids():
		career.series_of[id] = String(team.team_info(id)["series_id"])
	career.rules = RuleChanges.STARTING_RULES.duplicate(true)
	career.rules.merge({"season": 1, "changes": [], "car_effects": {}})
	career.stints.append({"team_id": team_id, "from_season": 1, "from_week": 0})
	team.set_player_team(team_id)
	career._begin_season()
	return career


# --- What the screens read ---

func player_series() -> String:
	return series_of[player_team_id]


func teams_in(series_id: String) -> Array:
	return series_of.keys().filter(func(id: String) -> bool: return series_of[id] == series_id)


## Best first. kind is "drivers" or "teams".
func standings(series_id: String, kind: String) -> Array:
	return Standings.ranked(tables[series_id], kind)


## The player's race this week if it is still to be run, or {}. An event they have entered counts.
func due_race() -> Dictionary:
	return event if not event.is_empty() else _due_race(player_series())


## The player's next race this season, or {} when there is none left.
func next_race() -> Dictionary:
	for race: Dictionary in calendar[player_series()]:
		if not race.has("order"):
			return race
	return {}


## This season's special events: [{id, race_id, week, track_id}].
func planned_events() -> Array:
	return SpecialEvents.schedule(career_seed, season, calendar[player_series()], _tracks)


## The special event the player could enter this week, or {}.
func open_event() -> Dictionary:
	if phase != MANAGE:
		return {}
	for planned: Dictionary in planned_events():
		var run := event_log.any(func(e: Dictionary) -> bool: return e["race_id"] == planned["race_id"])
		if planned["week"] == week and not run:
			return planned
	return {}


## What the open or entered event costs and pays. See SpecialEvents.terms().
func event_terms(id: String) -> Dictionary:
	return SpecialEvents.terms(id, SeasonFormat.tier(player_series()))


## What TeamWorld is told on every call. `about_series` is the series the call concerns.
func context(about_series := player_series()) -> Dictionary:
	return {
		"season_weeks": SeasonFormat.WEEKS,
		"season_races": SeasonFormat.RACES[about_series],
		"races_by_series": SeasonFormat.RACES.duplicate(),
		"season": season,
		"week": week,
		"series_of": series_of.duplicate(),
		"player_team_id": player_team_id,
		"rules": rules.duplicate(true),
	}


# --- Moving time on ---

func advance_week(team: Object) -> Array:
	if phase != MANAGE:
		push_warning("advance_week ignored during phase " + phase)
		return []
	week += 1
	var events: Array = team.advance_week(context())
	if week == SeasonFormat.RULES_ANNOUNCED_WEEK:
		next_rules = RuleChanges.choose(rules, season + 1, _seed_text("rules"))
		for change: Dictionary in next_rules["changes"]:
			events.append(_event("rules_announced", "",
				"Next season: %s. %s" % [change["title"], change["text"]], change))
	for series_id: String in SeasonFormat.SERIES_ORDER:
		if series_id != player_series():
			events.append_array(_run_quick_race(series_id, team))
	events.append_array(_settle(team))
	return events


## Pays the fee for this week's event and makes it the race that is due. Returns {ok, reason}.
func enter_event(team: Object) -> Dictionary:
	var offer := open_event()
	if offer.is_empty():
		return {"ok": false, "reason": "There is no event to enter this week."}
	var answer: Dictionary = team.enter_event(player_team_id, event_terms(offer["id"]))
	if answer["ok"]:
		event = offer
		weekend = {}
		phase = RACE
	return answer


## Everything the race simulation needs for the player's race this week.
func race_setup(team: Object) -> Dictionary:
	var race := due_race()
	return {} if race.is_empty() else _setup_for(race, SpecialEvents.find(race.get("id", "")), team)


## What race_setup() would be for an event the player has not entered yet.
func event_preview(offer: Dictionary, team: Object) -> Dictionary:
	return _setup_for(offer, SpecialEvents.find(offer["id"]), team)


## `special` is the event's entry in SpecialEvents, or {} for a championship race.
func _setup_for(race: Dictionary, special: Dictionary, team: Object) -> Dictionary:
	var track: Dictionary = _tracks[race["track_id"]]
	var laps := int(track["race_laps"])
	var entries: Array = team.race_entries(teams_in(player_series()))
	if not special.is_empty():
		laps = SpecialEvents.laps(special, track)
		track = SpecialEvents.track(special, track)
		SpecialEvents.prepare_entries(special, entries, _seed_text("draw|" + String(race["race_id"])))
	for entry: Dictionary in entries:
		var car_id: String = entry["car_id"]
		if weekend.get("grid", {}).has(car_id):
			entry["grid"] = int(weekend["grid"][car_id])
		entry.merge(weekend.get("cars", {}).get(car_id, {}).duplicate(true), true)
	var setup := {
		"race_id": race["race_id"],
		"series_id": player_series(),
		"seed": hash(_seed_text("race|" + String(race["race_id"]))) & MAX_SEED,
		"laps": laps,
		"rules": rules.duplicate(true),
		"player_team_id": player_team_id,
		"track": track,
		"entries": entries,
	}
	if not special.is_empty():
		setup["event"] = special["id"]
	return setup


## choices is {start_tire?, setup?, plan?}. Kept in the save until the race is over.
func set_car_choices(car_id: String, choices: Dictionary) -> void:
	if not weekend.has("cars"):
		weekend["cars"] = {}
	weekend["cars"][car_id] = choices.duplicate(true)


## grid is {car_id: position}, from qualifying.
func set_grid(grid: Dictionary) -> void:
	weekend["grid"] = grid.duplicate()


## Scores the player's race. A result for any other race is refused, so none can count twice.
func finish_race(result: Dictionary, team: Object) -> Array:
	var race := due_race()
	if phase != RACE or race.is_empty() or race["race_id"] != result.get("race_id"):
		push_warning("finish_race ignored: that race is not due")
		return []
	var events := _score(player_series(), race, result, team) if event.is_empty() else _finish_event(result, team)
	weekend = {}
	events.append_array(_settle(team))
	return events


func start_next_season(team: Object) -> Array:
	if phase != SEASON_OVER:
		push_warning("start_next_season ignored during phase " + phase)
		return []
	season += 1
	week = 0
	series_of = next_series_of
	rules = next_rules
	next_series_of = {}
	next_rules = {}
	_begin_season()
	var events := [_event("season_started", player_team_id, "Season %d begins in the %s." % [
		season, SeasonFormat.SERIES_NAMES[player_series()]], {"season": season})]
	events.append_array(_settle(team))
	return events


# --- Going broke ---

## Smaller teams that will take the player on: one series down, or lower in the bottom series.
func team_offers() -> Array:
	if phase != TEAM_LOST:
		return []
	var tier := SeasonFormat.tier(player_series())
	if tier > 1:
		var below: String = SeasonFormat.SERIES_ORDER[tier - 2]
		var ranked := Standings.ranked_ids(tables[below], "teams")
		var middle := maxi(0, (ranked.size() - OFFER_COUNT) / 2)
		return ranked.slice(middle, middle + OFFER_COUNT)
	var others := Standings.ranked_ids(tables[player_series()], "teams")
	var place := others.find(player_team_id)
	others.remove_at(place)
	var first := clampi(place, 0, maxi(0, others.size() - OFFER_COUNT))
	return others.slice(first, first + OFFER_COUNT)


func take_over(team_id: String, team: Object) -> Array:
	if not team_id in team_offers():
		push_warning("take_over ignored: no offer from " + team_id)
		return []
	var old_team_id := player_team_id
	var events: Array = team.change_player_team(old_team_id, team_id)
	player_team_id = team_id
	weekend = {}
	event = {}
	stints.append({"team_id": team_id, "from_season": season, "from_week": week})
	events.append(_event("team_taken_over", team_id, "You take charge of %s in the %s." % [
		_name(team_id, team), SeasonFormat.SERIES_NAMES[player_series()]], {"old_team_id": old_team_id}))
	phase = MANAGE
	events.append_array(_settle(team))
	return events


# --- Saving ---

func to_dict() -> Dictionary:
	return {
		"seed": career_seed,
		"season": season,
		"week": week,
		"phase": phase,
		"player_team_id": player_team_id,
		"series_of": series_of.duplicate(),
		"calendar": calendar.duplicate(true),
		"tables": tables.duplicate(true),
		"rules": rules.duplicate(true),
		"next_rules": next_rules.duplicate(true),
		"next_series_of": next_series_of.duplicate(),
		"last_summary": last_summary.duplicate(true),
		"weekend": weekend.duplicate(true),
		"history": history.duplicate(true),
		"stints": stints.duplicate(true),
		"news": news.duplicate(true),
		"event": event.duplicate(true),
		"event_log": event_log.duplicate(true),
	}


## Returns null if the data can't be a career.
static func from_dict(data: Dictionary, tracks: Array) -> Career:
	var model := Career.new().to_dict()
	for key: String in model:
		if not data.has(key):
			return null
		var number: bool = typeof(model[key]) == TYPE_INT and typeof(data[key]) == TYPE_FLOAT
		if typeof(data[key]) != typeof(model[key]) and not number:
			return null
	var career := Career.new()
	career.career_seed = int(data["seed"])
	career.season = int(data["season"])
	career.week = int(data["week"])
	career.phase = data["phase"]
	career.player_team_id = data["player_team_id"]
	career.series_of = data["series_of"].duplicate()
	career.calendar = data["calendar"].duplicate(true)
	career.tables = data["tables"].duplicate(true)
	career.rules = data["rules"].duplicate(true)
	career.next_rules = data["next_rules"].duplicate(true)
	career.next_series_of = data["next_series_of"].duplicate()
	career.last_summary = data["last_summary"].duplicate(true)
	career.weekend = data["weekend"].duplicate(true)
	career.history = data["history"].duplicate(true)
	career.stints = data["stints"].duplicate(true)
	career.news = data["news"].duplicate(true)
	career.event = data["event"].duplicate(true)
	career.event_log = data["event_log"].duplicate(true)
	career._use_tracks(tracks)
	if not career.validate().is_empty():
		return null
	career._replace_missing_tracks()
	return career


## Brings data saved by an older version up to SAVE_VERSION, one version at a time.
static func migrate(data: Dictionary, from_version: int) -> Dictionary:
	if from_version < 2:
		data["news"] = []
	if from_version < 3:
		data["event"] = {}
		data["event_log"] = []
	return data


## Problems that would stop the career from continuing. Empty when it is sound.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if not phase in PHASES:
		problems.append("unknown phase " + phase)
	if season < 1 or week < 0 or week > SeasonFormat.WEEKS:
		problems.append("impossible date: season %d week %d" % [season, week])
	if not series_of.has(player_team_id):
		problems.append("the player's team is in no series")
	for id: String in series_of:
		if not series_of[id] in SeasonFormat.SERIES_ORDER:
			problems.append("%s is in unknown series %s" % [id, series_of[id]])
	for series_id: String in SeasonFormat.SERIES_ORDER:
		if not calendar.has(series_id) or not tables.has(series_id):
			problems.append("no calendar or table for " + series_id)
	if not event.is_empty() and (phase != RACE or not event.has_all(["id", "race_id", "week", "track_id"])
			or SpecialEvents.find(str(event.get("id"))).is_empty()):
		problems.append("the special event makes no sense")
	if phase == SEASON_OVER and (next_rules.is_empty() or next_series_of.is_empty()):
		problems.append("the next season was never set up")
	if phase == RACE and problems.is_empty() and due_race().is_empty():
		problems.append("no race is due")
	return problems


# --- Special events ---

## Scores nothing and moves no tables. The team is paid, learns and mends its cars.
func _finish_event(result: Dictionary, team: Object) -> Array:
	var terms := event_terms(event["id"])
	var places := []
	var prize := 0
	for row: Dictionary in result["classification"]:
		if row["team_id"] == player_team_id:
			var place := int(row["position"]) if row["status"] == "finished" else 0
			places.append(place)
			if place > 0 and place <= terms["prizes"].size():
				prize += terms["prizes"][place - 1]
	var line := event.duplicate()
	line.merge({"season": season, "places": places, "prize": prize})
	event_log.append(line)
	event = {}
	return team.on_event_result(result, terms)


# --- Inside a season ---

func _begin_season() -> void:
	phase = MANAGE
	weekend = {}
	event = {}
	calendar = SeasonCalendar.build(season, _tracks.values(), _seed_text("calendar"))
	tables = {}
	for series_id: String in SeasonFormat.SERIES_ORDER:
		tables[series_id] = Standings.empty(teams_in(series_id))


## Works out what happens next once a week, a race or a takeover is done.
func _settle(team: Object) -> Array:
	var events := []
	if team.is_broke(player_team_id):
		phase = TEAM_LOST
		events.append(_event("team_lost", player_team_id,
			"%s has run out of money. Your career goes on with a smaller team." % _name(player_team_id, team), {}))
		return events
	# After a takeover, the old series' race may still be waiting.
	for series_id: String in SeasonFormat.SERIES_ORDER:
		if series_id != player_series():
			events.append_array(_run_quick_race(series_id, team))
	if not _due_race(player_series()).is_empty():
		phase = RACE
	elif week >= SeasonFormat.WEEKS:
		events.append_array(_end_season(team))
	else:
		phase = MANAGE
	return events


## This week's race for a series, or {} if there is none or it has been run.
func _due_race(series_id: String) -> Dictionary:
	var race := SeasonCalendar.race_in_week(calendar, series_id, week)
	return {} if race.has("order") else race


func _run_quick_race(series_id: String, team: Object) -> Array:
	var race := _due_race(series_id)
	if race.is_empty():
		return []
	var entries: Array = team.race_entries(teams_in(series_id))
	var laps := int(_tracks[race["track_id"]]["race_laps"])
	var result := QuickRace.run(race, entries, laps, _seed_text("quick|" + String(race["race_id"])))
	return _score(series_id, race, result, team)


func _score(series_id: String, race: Dictionary, result: Dictionary, team: Object) -> Array:
	var scored := result.duplicate(true)
	var final_round: bool = race["round"] == calendar[series_id].size()
	var order := []
	for row: Dictionary in scored["classification"]:
		row["dnf"] = row["status"] != "finished"
		row["points"] = SeasonFormat.points_for(int(row["position"]), not row["dnf"],
			row["driver_id"] == result.get("fastest_lap_driver_id", ""), final_round, rules)
		order.append({"driver_id": row["driver_id"], "team_id": row["team_id"],
			"dnf": row["dnf"], "points": row["points"]})
	Standings.add_race(tables[series_id], scored["classification"])
	race["order"] = order
	race["pole_driver_id"] = result.get("pole_driver_id", "")
	race["fastest_lap_driver_id"] = result.get("fastest_lap_driver_id", "")
	scored["series_id"] = series_id
	scored["entries"] = scored["classification"]
	return team.on_race_result(scored, context(series_id))


func _end_season(team: Object) -> Array:
	var final_order := {}
	for series_id: String in SeasonFormat.SERIES_ORDER:
		final_order[series_id] = Standings.ranked_ids(tables[series_id], "teams")
	var promoted := []
	var relegated := []
	next_series_of = series_of.duplicate()
	for i in SeasonFormat.SERIES_ORDER.size() - 1:
		var lower: String = SeasonFormat.SERIES_ORDER[i]
		var upper: String = SeasonFormat.SERIES_ORDER[i + 1]
		for team_id: String in final_order[lower].slice(0, SeasonFormat.PROMOTION_PLACES):
			next_series_of[team_id] = upper
			promoted.append(team_id)
		for team_id: String in final_order[upper].slice(-SeasonFormat.PROMOTION_PLACES):
			next_series_of[team_id] = lower
			relegated.append(team_id)

	var champions := {}
	for series_id: String in SeasonFormat.SERIES_ORDER:
		var driver_id: String = Standings.ranked_ids(tables[series_id], "drivers")[0]
		# Names are kept because drivers leave the game's records when they retire.
		champions[series_id] = {
			"team_id": final_order[series_id][0],
			"team_name": _name(final_order[series_id][0], team),
			"driver_id": driver_id,
			"driver_name": String(team.driver(driver_id).get("name", "")),
		}
	var position: int = final_order[player_series()].find(player_team_id) + 1
	last_summary = {
		"season": season,
		"standings": final_order,
		"promoted": promoted,
		"relegated": relegated,
		"champions": champions,
		"player": {"team_id": player_team_id, "team_name": _name(player_team_id, team),
			"series_id": player_series(), "position": position,
			"points": tables[player_series()]["teams"][player_team_id]["points"],
			"next_series_id": next_series_of[player_team_id]},
	}
	history.append({"season": season, "champions": champions, "player": last_summary["player"]})
	phase = SEASON_OVER

	var for_team := last_summary.duplicate(true)
	for_team["next_series_of"] = next_series_of.duplicate()
	for_team["next_rules"] = next_rules.duplicate(true)
	var events: Array = team.on_season_end(for_team)
	events.append(_season_event(position, team))
	return events


func _season_event(position: int, team: Object) -> Dictionary:
	var before := player_series()
	var after: String = next_series_of[player_team_id]
	var team_name := _name(player_team_id, team)
	var text := "%s finished %d of %d in the %s." % [
		team_name, position, teams_in(before).size(), SeasonFormat.SERIES_NAMES[before]]
	if SeasonFormat.tier(after) > SeasonFormat.tier(before):
		text += " You are promoted to the %s." % SeasonFormat.SERIES_NAMES[after]
	elif SeasonFormat.tier(after) < SeasonFormat.tier(before):
		text += " You drop to the %s." % SeasonFormat.SERIES_NAMES[after]
	elif position == 1:
		text += " You are champions."
	return _event("season_over", player_team_id, text, last_summary["player"])


# --- Small helpers ---

func _event(type: String, team_id: String, text: String, data: Dictionary) -> Dictionary:
	return {"type": type, "team_id": team_id, "text": text, "data": data}


func _name(team_id: String, team: Object) -> String:
	return String(team.team_info(team_id).get("name", team_id))


## Every random choice gets its own seed from the career and the date, so there is no
## generator state to save and reloading never changes what happens.
func _seed_text(purpose: String) -> String:
	return "%d|%d|%s" % [career_seed, season, purpose]


func _use_tracks(tracks: Array) -> void:
	for track: Dictionary in tracks:
		_tracks[String(track["id"])] = track


## Keeps a career going if an update ever removes a track that is still on its calendar.
func _replace_missing_tracks() -> void:
	if not event.is_empty() and not _tracks.has(event["track_id"]) and not _tracks.is_empty():
		event["track_id"] = _tracks.keys()[0]
	for series_id: String in calendar:
		var choices := SeasonCalendar.tracks_for(series_id, _tracks.values())
		if choices.is_empty():
			continue
		for race: Dictionary in calendar[series_id]:
			if not race.has("order") and not _tracks.has(race["track_id"]):
				race["track_id"] = choices[int(race["round"]) % choices.size()]
