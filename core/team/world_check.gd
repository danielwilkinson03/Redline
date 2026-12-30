class_name WorldCheck
extends RefCounted
## Finds problems in saved team data before the game relies on it.


static func problems(state: Dictionary) -> Array[String]:
	var found: Array[String] = []
	for key: String in ["version", "next_id", "week", "season", "series", "teams", "drivers", "staff", "player_team_id"]:
		if not state.has(key):
			found.append("missing %s" % key)
	if not found.is_empty():
		return found
	if state.player_team_id != "" and not state.teams.has(state.player_team_id):
		found.append("the player's team is missing")
	var seated := {}
	for team: Dictionary in state.teams.values():
		if not state.series.has(team.series_id):
			found.append("%s is in no known series" % team.id)
		if team.cars.size() != 2:
			found.append("%s doesn't have two cars" % team.id)
		for car: Dictionary in team.cars:
			if not state.drivers.has(car.driver_id):
				found.append("%s has no driver" % car.car_id)
				continue
			if seated.has(car.driver_id):
				found.append("%s is in two cars" % car.driver_id)
			seated[car.driver_id] = true
			if state.drivers[car.driver_id].team_id != team.id:
				found.append("%s and %s disagree" % [car.car_id, car.driver_id])
			for area: String in TeamBalance.AREAS:
				if not team.designs.has(car.fitted.get(area, "")):
					found.append("%s has no %s part" % [car.car_id, area])
	for d: Dictionary in state.drivers.values():
		if (d.status == "race") != seated.has(d.id):
			found.append("%s is marked %s wrongly" % [d.id, d.status])
		if d.team_id != "" and not state.teams.has(d.team_id):
			found.append("%s is with an unknown team" % d.id)
		if not d.next.is_empty() and not state.teams.has(d.next.team_id):
			found.append("%s has signed for an unknown team" % d.id)
	for s: Dictionary in state.staff.values():
		if s.team_id != "" and not state.teams.has(s.team_id):
			found.append("%s works for an unknown team" % s.id)
	return found
