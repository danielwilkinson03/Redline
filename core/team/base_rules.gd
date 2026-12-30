class_name BaseRules
extends RefCounted
## Headquarters: a building for each department, the simulator and the driver academy.


static func level(team: Dictionary, facility: String) -> int:
	return team.base[facility]


static func upgrade_cost(team: Dictionary, facility: String) -> int:
	return TeamBalance.round_money(TeamBalance.UNIT * TeamBalance.FACILITY_COST
		* pow(TeamBalance.FACILITY_COST_GROWTH, level(team, facility)))


static func upgrade_weeks(team: Dictionary, facility: String) -> int:
	return TeamBalance.FACILITY_WEEKS + level(team, facility)


## Yearly cost of keeping every building open.
static func upkeep(team: Dictionary) -> int:
	var total := 0.0
	for facility: String in TeamBalance.FACILITIES:
		total += pow(level(team, facility), 1.5)
	return TeamBalance.round_money(total * TeamBalance.FACILITY_UPKEEP * TeamBalance.UNIT)


static func start_upgrade(w: TeamWorld, team: Dictionary, facility: String) -> Dictionary:
	if facility not in TeamBalance.FACILITIES:
		return w.refuse("There is no such building.")
	if not team.building.is_empty():
		return w.refuse("The builders are already busy.")
	if level(team, facility) >= TeamBalance.FACILITY_MAX:
		return w.refuse("That building is already as good as it gets.")
	var cost := upgrade_cost(team, facility)
	if team.money < cost:
		return w.refuse("There isn't enough money.")
	MoneyRules.book(team, -cost, "building")
	var weeks := upgrade_weeks(team, facility)
	team.building = {"facility": facility, "weeks_left": weeks, "weeks": weeks}
	return {"ok": true, "cost": cost}


static func advance(w: TeamWorld, team: Dictionary) -> void:
	if team.building.is_empty():
		return
	team.building.weeks_left -= 1
	if team.building.weeks_left > 0:
		return
	var facility: String = team.building.facility
	team.base[facility] += 1
	team.building = {}
	w.note("building_done", team.id, "The %s is now level %d." % [facility.replace("_", " "), team.base[facility]],
		{"facility": facility, "level": team.base[facility]})
