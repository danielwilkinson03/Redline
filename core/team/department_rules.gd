class_name DepartmentRules
extends RefCounted
## Aerodynamics, design and manufacturing: how a monthly budget becomes a better car.
##
## team.budget is the departments' money for a month, and team.split shares it out in whole percent.
## Both drivers race the same car, team.car, whose four ratings creep up every week.
## - The engineer's technical score decides how much each credit finds.
## - Their leadership, and the size of the building, decide how much money the department can use
##   before more of it is mostly wasted.


static func new_team_fields(tier: int) -> Dictionary:
	return {"budget": _start_budget(tier), "budget_set": false, "split": even_split(), "found": {}}


static func _start_budget(tier: int) -> int:
	return TeamBalance.round_money(usual_budget(tier) * TeamBalance.BUDGET_START)


static func even_split() -> Dictionary:
	return {"aero": 34, "design": 33, "manufacturing": 33}


## A usual month's budget in this series.
static func usual_budget(tier: int) -> int:
	return TeamBalance.money(TeamBalance.DEVELOPMENT / TeamBalance.MONTHS, tier)


static func most_budget(tier: int) -> int:
	return TeamBalance.round_money(usual_budget(tier) * TeamBalance.BUDGET_MOST)


## split: whole percentages for the three departments that add up to 100.
static func set_budget(w: TeamWorld, team: Dictionary, monthly: int, split: Dictionary) -> Dictionary:
	if monthly < 0 or monthly > most_budget(team.tier):
		return w.refuse("A month's budget can be up to %d." % most_budget(team.tier))
	var total := 0
	var shares := {}
	for department: String in TeamBalance.DEPARTMENTS:
		var share := int(split.get(department, -1))
		if share < 0:
			return w.refuse("Every department needs a share, even if it is nothing.")
		shares[department] = share
		total += share
	if total != 100:
		return w.refuse("The shares have to add up to 100%.")
	team.budget = monthly
	team.split = shares
	team.budget_set = true
	return {"ok": true}


## True when the departments are standing still because the team has no money left.
static func stopped(team: Dictionary) -> bool:
	return team.money <= 0


## Rating points a department would add in one week: {area: points}. The rest asks "what if?":
## another share of money, another engineer, or another building level.
static func weekly_gains(w: TeamWorld, team: Dictionary, department: String, monthly: float, engineer := {}, level := -1) -> Dictionary:
	var person := w.staff_in(team.id, department) if engineer.is_empty() else engineer
	var usual: float = TeamBalance.STAFF_MEAN[team.tier]
	var technical: float = person.get("technical", StaffRules.STAND_IN_SKILL) - usual
	var leadership: float = person.get("leadership", StaffRules.STAND_IN_SKILL) - usual
	var size := BaseRules.level(team, TeamBalance.DEPARTMENT_BUILDING[department]) if level < 0 else level
	var room := clampf(1.0 + leadership * TeamBalance.LEADERSHIP_ROOM + size * TeamBalance.BUILDING_ROOM, 0.5, 2.0)
	var spent := monthly / (float(usual_budget(team.tier)) / TeamBalance.DEPARTMENTS.size())
	# Usual money with usual people gives 1. Past what there is room for, more adds little.
	var output := room * (1.0 - exp(-spent / room)) / (1.0 - exp(-1.0))
	output *= clampf(1.0 + technical * TeamBalance.TECHNICAL_GAIN + size * TeamBalance.BUILDING_GAIN, 0.5, 1.8)
	var gains := {}
	for area: String in TeamBalance.DEPARTMENT_AREAS[department]:
		var span := TeamBalance.CAR_CEILING[team.tier] - TeamBalance.CAR_FLOOR[team.tier]
		gains[area] = TeamBalance.DEVELOPMENT_PACE * span * pow(CarRules.headroom(team, area), 0.5) * output / w.season_weeks()
	return gains


## What a budget would bring in a month: {department: {spend, gains: {area: points}}}.
static func outlook(w: TeamWorld, team: Dictionary, monthly: int, split: Dictionary) -> Dictionary:
	var weeks := float(w.season_weeks()) / TeamBalance.MONTHS
	var view := {}
	for department: String in TeamBalance.DEPARTMENTS:
		var spend := monthly * float(split[department]) / 100.0
		var gains := weekly_gains(w, team, department, spend)
		for area: String in gains:
			gains[area] *= weeks
		view[department] = {"spend": int(round(spend)), "gains": gains}
	return view


## A week's work. What was found this month is kept in team.found until the month ends.
static func advance(w: TeamWorld, team: Dictionary) -> void:
	if stopped(team) or team.budget <= 0:
		return
	for department: String in TeamBalance.DEPARTMENTS:
		var gains := weekly_gains(w, team, department, team.budget * float(team.split[department]) / 100.0)
		for area: String in gains:
			var gain: float = gains[area] * w.rng.randf_range(0.6, 1.4)
			team.car[area] = minf(100.0, team.car[area] + gain)
			team.found[area] = team.found.get(area, 0.0) + gain


static func month_end(w: TeamWorld, team: Dictionary) -> void:
	var parts: Array[String] = []
	for area: String in team.found:
		if team.found[area] >= 0.05:
			parts.append("%s +%.1f" % [area, team.found[area]])
	if not parts.is_empty():
		w.note("development", team.id, "This month's work on the car: %s." % ", ".join(parts), {"gains": team.found})
	elif stopped(team):
		w.note("development", team.id, "The departments have stopped work until the team is out of debt.", {"gains": {}})
	team.found = {}
