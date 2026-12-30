class_name CarRules
extends RefCounted
## Car development. A design is shared by both cars, and each car chooses which designs it runs.
## New designs are fast but unproven: they cost reliability until tested in the lab or raced.


static func project_slots(team: Dictionary) -> int:
	return 2 if BaseRules.level(team, "workshop") >= 3 else 1


static func project_cost(team: Dictionary, bold: bool) -> int:
	return TeamBalance.round_money(TeamBalance.money(TeamBalance.PROJECT_COST, team.tier)
		* (TeamBalance.BOLD_COST if bold else 1.0))


## `designer_given` asks "what if this person had the job?". Left out, it is whoever has it now.
static func project_weeks(w: TeamWorld, team: Dictionary, designer_given := {}) -> int:
	var designer := _designer_skill(w, team, designer_given) - TeamBalance.STAFF_MEAN[team.tier]
	var pace := 1.0 + 0.06 * BaseRules.level(team, "workshop") + 0.008 * designer
	return maxi(2, int(round(TeamBalance.PROJECT_WEEKS / clampf(pace, 0.7, 1.8))))


## Likely improvement, as a low-to-high range the player can see.
static func project_range(w: TeamWorld, team: Dictionary, area: String, bold: bool, designer_given := {}) -> Dictionary:
	var floor_rating := TeamBalance.CAR_FLOOR[team.tier]
	var ceiling := TeamBalance.CAR_CEILING[team.tier]
	var best: float = best_design(team, area).rating
	var headroom := clampf((ceiling - best) / (ceiling - floor_rating), 0.0, 1.2)
	var designer := _designer_skill(w, team, designer_given) - TeamBalance.STAFF_MEAN[team.tier]
	var person := w.staff_in(team.id, "designer") if designer_given.is_empty() else designer_given
	var gain := TeamBalance.PROJECT_GAIN * headroom
	gain *= clampf(1.0 + 0.012 * designer + 0.05 * BaseRules.level(team, "workshop"), 0.6, 1.7)
	if person.get("trait", "") == area:
		gain *= 1.2
	if bold:
		gain *= TeamBalance.BOLD_GAIN
		return {"low": gain * 0.5, "high": gain * 1.5}
	return {"low": gain * 0.85, "high": gain * 1.15}


static func _designer_skill(w: TeamWorld, team: Dictionary, given: Dictionary) -> float:
	return w.staff_skill(team.id, "designer") if given.is_empty() else float(given.skill)


static func start_project(w: TeamWorld, team: Dictionary, area: String, bold: bool) -> Dictionary:
	if area not in TeamBalance.AREAS:
		return w.refuse("There is no such part of the car.")
	if team.projects.size() >= project_slots(team):
		return w.refuse("The workshop is already busy.")
	for project: Dictionary in team.projects:
		if project.area == area:
			return w.refuse("That part is already being developed.")
	var cost := project_cost(team, bold)
	if team.money < cost:
		return w.refuse("There isn't enough money.")
	MoneyRules.book(team, -cost, "development")
	var weeks := project_weeks(w, team)
	team.projects.append({"area": area, "bold": bold, "weeks_left": weeks, "weeks": weeks})
	return {"ok": true, "cost": cost, "weeks": weeks}


static func add_design(w: TeamWorld, team: Dictionary, area: String, rating: float, proven: float) -> Dictionary:
	var design := {
		"id": w.new_id("p"), "area": area,
		"rating": clampf(rating, 1.0, 100.0), "proven": clampf(proven, 0.0, 100.0),
	}
	team.designs[design.id] = design
	return design


static func best_design(team: Dictionary, area: String) -> Dictionary:
	var best := {}
	for design: Dictionary in team.designs.values():
		if design.area == area and (best.is_empty() or design.rating > best.rating):
			best = design
	return best


static func fit(w: TeamWorld, team: Dictionary, car_index: int, design_id: String) -> Dictionary:
	if car_index < 0 or car_index >= team.cars.size() or not team.designs.has(design_id):
		return w.refuse("That part can't be fitted.")
	team.cars[car_index].fitted[team.designs[design_id].area] = design_id
	return {"ok": true}


## Weeks in the lab until a design is fully proven, and what they cost.
static func testing(team: Dictionary, design: Dictionary) -> Dictionary:
	var weeks := int(ceil((100.0 - design.proven) / test_rate(team)))
	var weekly := TeamBalance.money(TeamBalance.TEST_COST, team.tier)
	return {"weeks": weeks, "weekly": weekly, "cost": weeks * weekly}


static func test_rate(team: Dictionary) -> float:
	return 8.0 + 5.0 * BaseRules.level(team, "test_lab")


## Put one design in the test lab, or pass "" to stop testing.
static func set_testing(w: TeamWorld, team: Dictionary, design_id: String) -> Dictionary:
	if design_id != "" and not team.designs.has(design_id):
		return w.refuse("There is no such part.")
	team.testing = design_id
	return {"ok": true}


static func advance(w: TeamWorld, team: Dictionary) -> void:
	if team.designs.has(team.testing):
		var tested: Dictionary = team.designs[team.testing]
		MoneyRules.book(team, -testing(team, tested).weekly, "testing")
		tested.proven = minf(100.0, tested.proven + test_rate(team))
		if tested.proven >= 100.0:
			team.testing = ""
			w.note("part_proven", team.id, "The new %s part is fully proven." % tested.area, {"design_id": tested.id})
	var running: Array = []
	for project: Dictionary in team.projects:
		project.weeks_left -= 1
		if project.weeks_left > 0:
			running.append(project)
			continue
		var likely := project_range(w, team, project.area, project.bold)
		var gain := w.rng.randf_range(likely.low, likely.high)
		var start := w.rng.randf_range(5.0, 20.0) if project.bold else w.rng.randf_range(40.0, 55.0)
		var rating: float = best_design(team, project.area).rating + gain
		var design := add_design(w, team, project.area, rating, start)
		w.note("part_ready", team.id, "A new %s part is ready: +%.1f, but unproven." % [project.area, gain],
			{"design_id": design.id, "gain": gain})
	team.projects = running
	_clear_out(team)


## Drop designs nobody will want: not fitted, not in the lab, and not among an area's best three.
static func _clear_out(team: Dictionary) -> void:
	for area: String in TeamBalance.AREAS:
		var spare: Array = []
		for design: Dictionary in team.designs.values():
			if design.area == area:
				spare.append(design)
		spare.sort_custom(func(a, b): return a.rating > b.rating)
		for design: Dictionary in spare.slice(3):
			var used: bool = team.testing == design.id
			for car: Dictionary in team.cars:
				used = used or car.fitted[area] == design.id
			if not used:
				team.designs.erase(design.id)


## The four numbers the race simulation uses. Unproven parts lower reliability.
static func car_ratings(team: Dictionary, car_index: int) -> Dictionary:
	var ratings := {}
	var penalty := 0.0
	for area: String in TeamBalance.AREAS:
		var design: Dictionary = team.designs[team.cars[car_index].fitted[area]]
		ratings[area] = design.rating
		penalty += TeamBalance.UNPROVEN_PENALTY * (1.0 - design.proven / 100.0)
	ratings.reliability = clampf(ratings.reliability - penalty, 1.0, 100.0)
	return ratings


static func overall(ratings: Dictionary) -> float:
	var total := 0.0
	for area: String in TeamBalance.AREAS:
		total += ratings[area] * TeamBalance.AREA_WEIGHT[area]
	return total


## Racing proves whatever the cars carried. A design on both cars learns from both.
static func after_race(team: Dictionary, car_index: int, dnf: bool) -> void:
	for area: String in TeamBalance.AREAS:
		var design: Dictionary = team.designs[team.cars[car_index].fitted[area]]
		design.proven = minf(100.0, design.proven + TeamBalance.RACE_PROVING * (0.5 if dnf else 1.0))


## Raise every design to at least `share` of the way up the series' range.
static func catch_up(team: Dictionary, share: float) -> void:
	var least := lerpf(TeamBalance.CAR_FLOOR[team.tier], TeamBalance.CAR_CEILING[team.tier], share)
	for design: Dictionary in team.designs.values():
		design.rating = maxf(design.rating, least)


## Lower every design to at most `share` of the way up the series' range.
static func cut_back(team: Dictionary, share: float) -> void:
	var most := lerpf(TeamBalance.CAR_FLOOR[team.tier], TeamBalance.CAR_CEILING[team.tier], share)
	for design: Dictionary in team.designs.values():
		design.rating = minf(design.rating, most)


## A new season: rivals catch up with old ideas, and rule changes hit some areas harder.
static func new_season(team: Dictionary, effects: Dictionary) -> void:
	var floor_rating := TeamBalance.CAR_FLOOR[team.tier]
	for design: Dictionary in team.designs.values():
		var rating := lerpf(design.rating, floor_rating, TeamBalance.SEASON_CATCH_UP)
		rating *= float(effects.get(design.area, 1.0))
		design.rating = clampf(rating, floor_rating * 0.85, 100.0)
