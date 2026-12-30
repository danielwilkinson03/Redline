extends TeamConnector
## The car: development projects, the test lab, and which parts each car runs.


func get_data() -> Dictionary:
	var w := world()
	var t := team()
	var rivals := w.teams_in(t.series_id).filter(func(x: Dictionary) -> bool: return x.id != t.id)
	var best := {}
	var racing := {}
	for area: String in TeamBalance.AREAS:
		var theirs := 0.0
		var raced := 0.0
		for r: Dictionary in rivals:
			theirs += CarRules.best_design(r, area).rating
			raced += (CarRules.car_ratings(r, 0)[area] + CarRules.car_ratings(r, 1)[area]) / 2.0
		best[area] = {"value": CarRules.best_design(t, area).rating, "rivals": theirs / maxi(1, rivals.size())}
		racing[area] = raced / maxi(1, rivals.size())
	var slots := CarRules.project_slots(t)
	return {
		"color": t.colors.ribbon, "money": t.money, "car": best,
		"building": t.projects.map(_running), "free_slots": slots - t.projects.size(),
		"rules_note": "Your workshop can build %s." % ("one part at a time. Expand it to level 3 to build two" if slots == 1 else "two parts at once"),
		"projects": TeamBalance.AREAS.map(_project),
		"lab": _title(t.designs[t.testing]) if t.designs.has(t.testing) else "",
		"cars": range(t.cars.size()).map(func(i: int) -> Dictionary: return _car(i, racing)),
		"parts": _parts(),
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name not in ["build_part", "fit_part", "test_part"]:
		return false
	if race_running():
		return true
	match name:
		"build_part":
			done(world().start_project(team_id(), payload.id, payload.bold))
		"fit_part":
			done(world().fit_part(team_id(), payload.car, payload.id))
		"test_part":
			done(world().test_part(team_id(), payload.id))
	return true


func _running(p: Dictionary) -> Dictionary:
	return {"title": PART_NAMES[p.area], "when": "%s left" % count(p.weeks_left, "week"),
		"progress": 1.0 - float(p.weeks_left) / p.get("weeks", maxi(p.weeks_left, CarRules.project_weeks(world(), team())))}


func _project(area: String) -> Dictionary:
	var t := team()
	return {
		"id": area, "title": PART_NAMES[area],
		"blocked": "Being built now" if t.projects.any(func(p: Dictionary) -> bool: return p.area == area) else "",
		"when": ready_words(CarRules.project_weeks(world(), t)),
		"careful": _way(area, false), "bold": _way(area, true),
	}


func _way(area: String, bold: bool) -> Dictionary:
	var likely := CarRules.project_range(world(), team(), area, bold)
	var cost := CarRules.project_cost(team(), bold)
	return {"low": likely.low, "high": likely.high, "cost": cost, "effect": effect({"cost": cost})}


func _car(i: int, rivals: Dictionary) -> Dictionary:
	var ratings := CarRules.car_ratings(team(), i)
	var shown := {}
	for area: String in TeamBalance.AREAS:
		shown[area] = {"value": ratings[area], "rivals": rivals[area]}
	return {"driver": _driver(i), "ratings": shown}


func _driver(i: int) -> String:
	return str(world().driver(team().cars[i].driver_id).get("name", "Car %d" % (i + 1))).get_slice(" ", 1)


func _title(design: Dictionary) -> String:
	return "%s, rated %d" % [PART_NAMES[design.area], roundi(design.rating)]


## Newest designs first in each area, so what needs a decision is at the top.
func _parts() -> Array:
	var t := team()
	var list := []
	for area: String in TeamBalance.AREAS:
		var mine: Array = t.designs.values().filter(func(d: Dictionary) -> bool: return d.area == area)
		mine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rating > b.rating)
		list.append_array(mine.map(_part))
	return list


func _part(design: Dictionary) -> Dictionary:
	var t := team()
	var on: Array = range(t.cars.size()).filter(func(i: int) -> bool: return t.cars[i].fitted[design.area] == design.id)
	var test := CarRules.testing(t, design)
	var note := "No surprises left in this one."
	if design.proven < 100.0:
		note = "Unproven parts break more often. Each race proves %d%% more on each car, or test it in the lab first." % roundi(TeamBalance.RACE_PROVING)
	return {
		"id": design.id, "area": design.area, "title": _title(design), "proof": design.proven / 100.0, "fitted_on": on,
		"testing": t.testing == design.id, "note": note,
		"if_fitted": range(t.cars.size()).map(func(i: int) -> Dictionary: return {"changes": _fit_changes(i, design.id)}),
		"test": {"time": count(test.weeks, "week"), "weekly": test.weekly, "effect": effect({"testing": design.id})},
	}


func _fit_changes(i: int, design_id: String) -> Array:
	var before := CarRules.car_ratings(team(), i)
	var after := WhatIf.car_with(team(), i, design_id)
	var rows := []
	for area: String in TeamBalance.AREAS:
		if absf(after[area] - before[area]) >= 0.05:
			rows.append([AREA_WORDS[area], "%.1f" % before[area], "%.1f" % after[area], signf(after[area] - before[area])])
	return rows
