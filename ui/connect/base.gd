extends TeamConnector
## Headquarters: what each building does now, and what one more level would change.

const ICONS := {"wind_tunnel": "grip", "design_studio": "power", "factory": "wrench", "simulator": "monitor", "academy": "academy"}


func get_data() -> Dictionary:
	var t := team()
	var building: Variant = null
	if not t.building.is_empty():
		var left: int = t.building.weeks_left
		building = {"title": BUILDING_NAMES[t.building.facility], "when": "%s left" % count(left, "week"),
			"progress": 1.0 - float(left) / t.building.get("weeks", maxi(left, BaseRules.upgrade_weeks(t, t.building.facility)))}
	return {
		"money": t.money, "building": building,
		"buildings": TeamBalance.FACILITIES.map(func(id: String) -> Dictionary: return _building(t, id)),
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name != "expand_building":
		return false
	if not race_running():
		done(world().start_building(team_id(), payload.id))
	return true


func _building(t: Dictionary, id: String) -> Dictionary:
	var level := BaseRules.level(t, id)
	var b := {"id": id, "icon": ICONS[id], "title": BUILDING_NAMES[id], "level": level, "max_level": TeamBalance.FACILITY_MAX,
		"now": _now(t, id), "changes": []}
	if level >= TeamBalance.FACILITY_MAX:
		return b
	var weeks := BaseRules.upgrade_weeks(t, id)
	b.cost = BaseRules.upgrade_cost(t, id)
	b.time = count(weeks, "week")
	# The same team with this one building a level higher.
	var bigger := t.duplicate()
	bigger.base = t.base.duplicate()
	bigger.base[id] += 1
	b.changes = _changes(t, id)
	var upkeep := BaseRules.upkeep(bigger) - BaseRules.upkeep(t)
	b.changes.append(["Upkeep a season", Look.money(BaseRules.upkeep(t)), Look.money(BaseRules.upkeep(bigger)), 0])
	b.effect = effect({"cost": b.cost, "season_pay": upkeep, "pay_from": weeks})
	return b


func _now(t: Dictionary, id: String) -> String:
	var level := BaseRules.level(t, id)
	match id:
		"wind_tunnel":
			return "Where aerodynamics looks for grip."
		"design_studio":
			return "Where design looks for power."
		"factory":
			return "Where manufacturing makes the car cooler and tougher."
		"simulator":
			return "Drivers learn %d%% faster." % _percent(DriverRules.SIMULATOR_BOOST * level) if level > 0 else "Not built yet. Drivers learn faster with one."
	return "%s for young drivers." % count(TeamBalance.ACADEMY_SLOTS[level], "place") if level > 0 else "Not built yet. It finds and trains young drivers."


func _changes(t: Dictionary, id: String) -> Array:
	var level := BaseRules.level(t, id)
	for department: String in TeamBalance.DEPARTMENTS:
		if TeamBalance.DEPARTMENT_BUILDING[department] == id:
			return gain_rows(department, {}, level + 1)
	var rows := []
	match id:
		"simulator":
			rows.append(["Drivers learn faster by", "%d%%" % _percent(DriverRules.SIMULATOR_BOOST * level), "%d%%" % _percent(DriverRules.SIMULATOR_BOOST * (level + 1)), 1])
			var skill := world().staff_skill(t.id, "race_engineer")
			rows.append(["Forecast skill in a race", str(roundi(world().forecast_skill(skill, level))), str(roundi(world().forecast_skill(skill, level + 1))), 1])
		"academy":
			rows.append(["Places for young drivers", str(TeamBalance.ACADEMY_SLOTS[level]), str(TeamBalance.ACADEMY_SLOTS[level + 1]), 1])
			rows.append(["They learn faster by", "%d%%" % _percent(DriverRules.ACADEMY_BOOST * level), "%d%%" % _percent(DriverRules.ACADEMY_BOOST * (level + 1)), 1])
	return rows


func _percent(share: float) -> int:
	return roundi(share * 100.0)
