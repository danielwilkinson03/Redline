class_name DriverRules
extends RefCounted
## What drivers are like: skills, growth, aging and trust. Contracts are in driver_market.gd.

## Share of the gap to their potential a driver closes in a season, by age.
const GROWTH_BY_AGE := [[20, 0.32], [23, 0.24], [27, 0.14], [31, 0.06]]
const FOCUS_BOOST := 1.6
const FOCUS_COST := 0.85
## Extra learning speed for each level of the simulator, and of the academy for those in it.
const SIMULATOR_BOOST := 0.09
const ACADEMY_BOOST := 0.1


static func create(w: TeamWorld, age: int, skill: float, potential: float) -> Dictionary:
	var name := TeamNames.person(w.names_taken(), w.rng)
	var skills := {}
	var limits := {}
	for key: String in TeamBalance.SKILLS:
		var shape := w.rng.randfn(0.0, 5.0)
		skills[key] = clampf(skill + shape + w.rng.randfn(0.0, 2.0), 8.0, 97.0)
		limits[key] = clampf(maxf(potential + shape, skills[key]), 8.0, 99.0)
	return add(w, {
		"id": w.new_id("d"), "name": name, "code": TeamNames.code(name), "age": age,
		"skills": skills, "potential": limits, "honesty": clampf(w.rng.randfn(60.0, 18.0), 5.0, 98.0),
	})


## Fill in everything a driver needs and put them on the books as a free agent.
static func add(w: TeamWorld, d: Dictionary) -> Dictionary:
	d.merge({
		"trust": 50.0, "focus": "", "status": "free", "team_id": "",
		"contract": {}, "next": {}, "patience": TeamBalance.TALKS_PATIENCE, "cooldown": 0, "prospect_weeks": 0,
		"record": {"races": 0, "wins": 0, "podiums": 0}, "radio": RivalRules.past_record(d),
	})
	w.state.drivers[d.id] = d
	return d


static func overall(skills: Dictionary) -> float:
	# Written out rather than looped: this runs thousands of times a week.
	return skills.speed * 0.4 + skills.tire_care * 0.18 + skills.racecraft * 0.18 + skills.wet * 0.1 + skills.nerve * 0.14


static func growth_rate(age: int) -> float:
	for step: Array in GROWTH_BY_AGE:
		if age <= step[0]:
			return step[1]
	return 0.0


## Skill points lost per season once past their best.
static func decline_rate(age: int) -> float:
	return 0.0 if age < 33 else minf(5.0, 1.0 + (age - 33) * 0.7)


## How good this driver is likely to be a season from now. Used to value contracts.
static func next_season_overall(d: Dictionary) -> float:
	var now := overall(d.skills)
	return now + (overall(d.potential) - now) * growth_rate(d.age) - decline_rate(d.age)


## What a team can tell about a driver's ceiling: a range that always holds the truth.
static func potential_range(w: TeamWorld, team: Dictionary, d: Dictionary) -> Dictionary:
	var half := 11.0 - 1.4 * BaseRules.level(team, "academy")
	if d.team_id == team.id:
		half -= 3.0
	var truth := overall(d.potential)
	# Fixed per driver, so asking again gives nothing away.
	var lean := float(d.id.hash() % 1000) / 500.0 - 1.0
	var middle := truth + lean * half * 0.8
	var now := overall(d.skills)
	return {"low": clampf(middle - half, minf(now, truth), 99.0), "high": clampf(middle + half, truth, 99.0)}


static func set_focus(w: TeamWorld, team: Dictionary, driver_id: String, skill: String) -> Dictionary:
	if skill != "" and skill not in TeamBalance.SKILLS:
		return w.refuse("There is no such skill.")
	var d: Dictionary = w.state.drivers.get(driver_id, {})
	if d.is_empty() or d.team_id != team.id:
		return w.refuse("That driver isn't on the team.")
	d.focus = skill
	return {"ok": true}


static func advance(w: TeamWorld, d: Dictionary) -> void:
	var share := 1.0 / w.season_weeks()
	var growth := growth_rate(d.age) * share
	if d.team_id != "":
		var team := w.team(d.team_id)
		growth *= 1.0 + SIMULATOR_BOOST * BaseRules.level(team, "simulator")
		if d.status == "academy":
			growth *= 1.0 + ACADEMY_BOOST * BaseRules.level(team, "academy")
	else:
		growth *= 0.6
	var decline := decline_rate(d.age) * share
	for key: String in TeamBalance.SKILLS:
		var pull := growth
		if d.focus != "":
			pull *= FOCUS_BOOST if d.focus == key else FOCUS_COST
		var skill: float = d.skills[key] + (d.potential[key] - d.skills[key]) * minf(pull, 1.0)
		# Experience holds up longer than raw pace.
		skill -= decline * (0.5 if key in ["racecraft", "tire_care"] else 1.2)
		d.skills[key] = clampf(skill, 8.0, 99.0)
	d.trust = clampf(d.trust + (52.0 - d.trust) * 0.01, 0.0, 100.0)
	if d.cooldown > 0:
		d.cooldown -= 1
		if d.cooldown == 0:
			d.patience = TeamBalance.TALKS_PATIENCE


## `expected` is where car and driver together ought to have finished.
static func after_race(d: Dictionary, row: Dictionary, expected: int, wet: bool) -> void:
	var place := int(row.position)
	var dnf := bool(row.get("dnf", false))
	d.record.races += 1
	var change := 0.0
	if dnf:
		if row.get("dnf_cause", "") == "mechanical":
			change -= 3.0
	else:
		change += clampf((expected - place) * 0.4, -1.5, 2.5)
		if place == 1:
			d.record.wins += 1
			change += 2.0
		if place <= 3:
			d.record.podiums += 1
			change += 0.5
	var promised: bool = d.contract.get("lead", false)
	change -= int(row.get("orders_against", 0)) * (8.0 if promised else 4.0)
	# How the player answered them on the radio.
	change += float(row.get("trust_change", 0.0))
	d.trust = clampf(d.trust + change, 0.0, 100.0)
	d.radio.right += int(row.get("radio_right", 0))
	d.radio.wrong += int(row.get("radio_wrong", 0))
	for key: String in ["racecraft", "nerve"] + (["wet"] if wet else []):
		d.skills[key] += (d.potential[key] - d.skills[key]) * 0.006


## Birthdays, retirements and new faces. Runs before contracts are settled.
static func new_season(w: TeamWorld) -> void:
	for d: Dictionary in w.state.drivers.values():
		d.age += 1
		d.cooldown = 0
		d.patience = TeamBalance.TALKS_PATIENCE
		var quits := 0.0
		if d.age >= TeamBalance.RETIRE_AGE:
			quits = 0.25 + 0.12 * (d.age - TeamBalance.RETIRE_AGE)
		elif d.status == "free" and d.age >= 24:
			quits = 0.12 if d.age < 32 else 0.4
		# Someone who has just agreed a deal honors it, up to a point.
		if not d.next.is_empty() and d.age < TeamBalance.RETIRE_AGE + 4:
			quits = 0.0
		if w.rng.randf() < quits:
			if d.team_id != "":
				w.note("driver_retired", d.team_id, "%s has retired from racing." % d.name, {"driver_id": d.id})
			DriverMarket.vacate(w, d)
			w.forget_person(d)
			w.state.drivers.erase(d.id)


static func rookie(w: TeamWorld, academy_level := 0) -> Dictionary:
	var ceiling := clampf(w.rng.randfn(64.0 + 2.5 * academy_level, 13.0), 34.0, 97.0)
	var age := w.rng.randi_range(16, 19)
	return create(w, age, ceiling * w.rng.randf_range(0.5, 0.62) + (age - 16) * 1.5, ceiling)


static func refill_market(w: TeamWorld) -> void:
	var seats: int = w.state.teams.size() * 2
	var wanted := maxi(8, int(seats * 0.45))
	# A few newcomers every year whatever happens, so talent never dries up.
	for i in maxi(maxi(2, int(seats * 0.07)), wanted - w.free_agents().size()):
		rookie(w)
	# Those with the least left to offer find other work once the list gets long.
	var free := w.free_agents().filter(func(d): return d.next.is_empty())
	free.sort_custom(func(a, b): return _prospects(a) > _prospects(b))
	for d: Dictionary in free.slice(wanted):
		w.forget_person(d)
		w.state.drivers.erase(d.id)


static func _prospects(d: Dictionary) -> float:
	return lerpf(overall(d.skills), overall(d.potential), 0.6 if d.age < 26 else 0.2)
