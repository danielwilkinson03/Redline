extends "res://ui/connect/drivers.gd"
## Young drivers: the academy, and talks about giving one a race seat.


func get_data() -> Dictionary:
	var data := shared()
	# The talks page covers the lists, so don't work them out while it shows.
	data.academy = _academy() if _talk.is_empty() else {}
	return data


func _academy() -> Dictionary:
	var w := world()
	var t := team()
	var level := BaseRules.level(t, "academy")
	var places: int = TeamBalance.ACADEMY_SLOTS[level]
	var inside := w.academy_drivers(t.id)
	var a := {"level": level, "drivers": [], "could_join": [],
		"title": "%d of %s taken" % [inside.size(), count(places, "place")],
		"note": "They learn %d%% faster here, and only your team can sign them. A place costs %s a season." % [
			roundi(DriverRules.ACADEMY_BOOST * level * 100.0), Look.money(TeamBalance.ACADEMY_PAY)]}
	if level < 1:
		a.title = "No academy yet"
		a.note = "Build one at your headquarters to find young drivers before anyone else and train them for a race seat."
		return a
	for d: Dictionary in inside:
		var p := _young(d, true)
		p.line = "Signed for next season" if not d.next.is_empty() else "In your academy"
		p.no_talks = "Already signed for next season." if not d.next.is_empty() else ""
		p.release = _release(d)
		a.drivers.append(p)
	for d: Dictionary in w.state.drivers.values():
		var found: bool = d.status == "prospect" and d.team_id == t.id
		if not found and not (d.status == "free" and d.age <= TeamBalance.ACADEMY_MAX_AGE and d.next.is_empty()):
			continue
		var p := _young(d, false)
		p.line = "Found by your academy. Will wait %s" % count(d.prospect_weeks, "more week") if found else "Has no team"
		p.first = found
		p.blocked = "The academy is full" if inside.size() >= places else ""
		p.effect = effect({"season_pay": TeamBalance.ACADEMY_PAY})
		a.could_join.append(p)
	a.could_join.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x.first != y.first:
			return x.first
		return x.best_high > y.best_high if x.best_high != y.best_high else x.id < y.id)
	return a


func _young(d: Dictionary, joined: bool) -> Dictionary:
	var p := _person(d)
	p.merge({"joined": joined, "start": "now", "focus": d.focus, "no_talks": "", "blocked": "", "release": null, "effect": {}, "line": ""})
	return p
