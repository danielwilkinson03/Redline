class_name SeasonCalendar
extends RefCounted
## Decides which track each series visits in which week.
## A calendar is {series_id: [{race_id, round, week, track_id}]}.


## tracks is an array of track dictionaries; "id" and "series_ids" are read. No "series_ids" suits every series.
static func build(season: int, tracks: Array, seed_text: String) -> Dictionary:
	var calendar := {}
	for series_id: String in SeasonFormat.SERIES_ORDER:
		var rounds: int = SeasonFormat.RACES[series_id]
		var order := _track_order(tracks_for(series_id, tracks), rounds, "%s|%s" % [seed_text, series_id])
		var finale := order.find(SeasonFormat.FINALE.get(series_id, ""))
		# With repeats in the calendar, moving a track could put it next to itself.
		if finale >= 0 and order.count(order[finale]) == 1:
			order.append(order.pop_at(finale))
		var races := []
		for i in order.size():
			races.append({
				"race_id": "s%d_%s_r%d" % [season, series_id, i + 1],
				"round": i + 1,
				"week": _week_of_round(i, rounds),
				"track_id": order[i],
			})
		calendar[series_id] = races
	return calendar


static func tracks_for(series_id: String, tracks: Array) -> Array[String]:
	var ids: Array[String] = []
	for track: Dictionary in tracks:
		if not track.has("series_ids") or series_id in track["series_ids"]:
			ids.append(String(track["id"]))
	return ids


static func race_in_week(calendar: Dictionary, series_id: String, week: int) -> Dictionary:
	for race: Dictionary in calendar.get(series_id, []):
		if race["week"] == week:
			return race
	return {}


static func _week_of_round(index: int, rounds: int) -> int:
	var span := SeasonFormat.WEEKS - SeasonFormat.FIRST_RACE_WEEK
	if rounds <= 1:
		return SeasonFormat.WEEKS
	return SeasonFormat.FIRST_RACE_WEEK + roundi(float(span * index) / float(rounds - 1))


## Every track is used once before any repeats, and never twice running.
static func _track_order(ids: Array[String], rounds: int, seed_text: String) -> Array[String]:
	var order: Array[String] = []
	if ids.is_empty():
		return order
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	while order.size() < rounds:
		var lap: Array[String] = ids.duplicate()
		for i in range(lap.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held := lap[i]
			lap[i] = lap[j]
			lap[j] = held
		if not order.is_empty() and lap.size() > 1 and lap[0] == order[-1]:
			lap.append(lap.pop_front())
		order.append_array(lap)
	order.resize(rounds)
	return order
