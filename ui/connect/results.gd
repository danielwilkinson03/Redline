extends UiConnector
## What the race that has just finished came to: the whole finishing order, both championship tables,
## and what sponsors and prizes paid.

const PAID := {"race_prizes": "Prize money", "event_prizes": "Event prize", "sponsor_bonuses": "Sponsors' goals", "repairs": "Repairs"}


func get_data() -> Dictionary:
	var race := app.game.last_race
	if race.is_empty():
		app.go.call_deferred("home")
		return app.sample("results")
	var setup: Dictionary = race.setup
	var event := SpecialEvents.find(race.event)
	var quick := app.game.is_quick()
	var order := _order(race)
	var pages := ["race", "drivers", "teams", "earned"]
	if quick:
		pages = ["race"]
	elif not event.is_empty():
		pages = ["race", "earned"]
	var series: String = SeasonFormat.SERIES_NAMES[setup.series_id]
	return {
		"title": setup.track.name, "series": setup.series_id, "pages": pages,
		"subtitle": "Quick race" if quick else event.title if not event.is_empty() else "%s, %s" % [series, _round(setup.race_id)],
		"table_subtitle": "%s, season %d" % [series, app.game.session.career.season],
		"won": order.any(func(r: Dictionary) -> bool: return r.mine and r.place == 1),
		"podium": order.slice(0, 3).filter(func(r: Dictionary) -> bool: return r.place > 0),
		"order": order, "scored": event.is_empty(), "notes": _notes(race),
		"drivers": SeasonTables.rows(app.game, "drivers") if "drivers" in pages else [],
		"teams": SeasonTables.rows(app.game, "teams") if "teams" in pages else [],
		"earned": _earned(race, event) if "earned" in pages else {},
		"done": "Back to the menu" if quick else "Continue",
	}


func on_action(name: String, _payload: Dictionary) -> bool:
	if name == "results_done":
		app.game.last_race = {}
		return true
	return false


func _round(race_id: String) -> String:
	var career: Career = app.game.session.career
	var rounds: Array = career.calendar[career.player_series()]
	for race: Dictionary in rounds:
		if race.race_id == race_id:
			return "round %d of %d" % [race.round, rounds.size()]
	return ""


## Everyone who raced, winner first. `place` is 0 for a car that is out.
func _order(race: Dictionary) -> Array:
	var entries := {}
	for entry: Dictionary in race.setup.entries:
		entries[entry.car_id] = entry
	var rows: Array = race.result.classification
	var out := []
	for row: Dictionary in rows:
		var entry: Dictionary = entries[row.car_id]
		var finished: bool = row.status == "finished"
		var gap := "Crash" if row.get("dnf_cause", "") == "crash" else "Broke down"
		if finished:
			var behind: int = int(rows[0].laps) - int(row.laps)
			gap = SeasonTables.lap_time(row.time) if out.is_empty() \
				else ("+1 lap" if behind == 1 else "+%d laps" % behind) if behind > 0 \
				else "+%.3f" % (row.time - rows[0].time)
		out.append({"id": row.driver_id, "place": int(row.position) if finished else 0, "name": SeasonTables.short_name(entry.driver.name),
			"color": entry.color, "mine": entry.is_player, "gap": gap, "moved": int(row.grid) - int(row.position) if finished else 0,
			"points": int(race.points.get(row.driver_id, 0))})
	return out


func _notes(race: Dictionary) -> Array:
	var found := []
	for fact: Array in [["Fastest lap", "fastest_lap_driver_id"], ["Started first", "pole_driver_id"]]:
		for row: Dictionary in race.result.classification:
			if row.driver_id == race.result.get(fact[1], ""):
				var name := ""
				for entry: Dictionary in race.setup.entries:
					if entry.car_id == row.car_id:
						name = SeasonTables.short_name(entry.driver.name)
				found.append({"title": fact[0], "value": "%s, %s" % [name, SeasonTables.lap_time(row.best_lap)] if fact[0] == "Fastest lap" else name})
	return found


func _earned(race: Dictionary, event: Dictionary) -> Dictionary:
	var lines := []
	var total := 0
	if not event.is_empty():
		var fee: int = SpecialEvents.terms(event.id, race.tier).fee
		lines.append({"title": "Entry fee, already paid", "amount": -fee})
		total -= fee
		if not race.earned.has("event_prizes"):
			lines.append({"title": "Event prize", "amount": 0})
	for source: String in PAID:
		if race.earned.has(source):
			lines.append({"title": PAID[source], "amount": race.earned[source]})
			total += race.earned[source]
	return {"goals": race.goals, "lines": lines, "total": total, "money": app.game.session.team.team(app.game.team_id()).money,
		"popularity": race.popularity.map(func(p: float) -> int: return roundi(p)) if event.is_empty() else []}
