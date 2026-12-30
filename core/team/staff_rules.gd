class_name StaffRules
extends RefCounted
## Race engineer, designer and crew chief. An empty job is covered badly by whoever is around.

const STAND_IN_SKILL := 15.0


static func create(w: TeamWorld, role: String, skill: float) -> Dictionary:
	var s := {
		"id": w.new_id("s"), "name": TeamNames.person(w.names_taken(), w.rng), "role": role,
		"skill": clampf(skill, 8.0, 96.0), "team_id": "", "salary": 0, "seasons_left": 0,
		"trait": TeamNames.pick(TeamBalance.STAFF_TRAITS[role], w.rng),
	}
	w.state.staff[s.id] = s
	return s


static func market_pay(skill: float) -> int:
	return maxi(TeamBalance.MIN_SALARY, TeamBalance.round_money(
		TeamBalance.UNIT * TeamBalance.STAFF_PAY * exp((skill - 38.0) * 0.05)))


static func ask(w: TeamWorld, team: Dictionary, s: Dictionary) -> Dictionary:
	var gap: float = s.skill - TeamBalance.STAFF_MEAN[team.tier]
	if gap > 24.0 and s.team_id != team.id:
		return w.refuse("%s wants to work for a stronger team." % s.name)
	return {"ok": true, "salary": TeamBalance.round_money(market_pay(s.skill) * clampf(1.0 + gap * 0.01, 0.9, 1.25))}


static func severance(w: TeamWorld, s: Dictionary) -> int:
	return TeamBalance.round_money(s.salary * TeamBalance.SEVERANCE
		* maxf(0.0, s.seasons_left - w.progress()))


## Hire someone out of work. Whoever has the job now leaves with a payoff.
static func hire(w: TeamWorld, team: Dictionary, staff_id: String, seasons: int) -> Dictionary:
	if not w.state.staff.has(staff_id):
		return w.refuse("That person is no longer available.")
	var s: Dictionary = w.state.staff[staff_id]
	if s.team_id != "":
		return w.refuse("%s already has a job." % s.name)
	if seasons < 1 or seasons > 3:
		return w.refuse("Contracts last one to three seasons.")
	var wants := ask(w, team, s)
	if not wants.ok:
		return wants
	var current := w.staff_in(team.id, s.role)
	var payoff := 0 if current.is_empty() else severance(w, current)
	if payoff > 0 and team.money < payoff:
		return w.refuse("There isn't enough money to pay off %s." % current.name)
	if not current.is_empty():
		MoneyRules.book(team, -payoff, "payoffs")
		leave(current)
	s.team_id = team.id
	s.salary = wants.salary
	s.seasons_left = seasons
	return {"ok": true, "salary": s.salary, "payoff": payoff}


## Extend someone already on the team. The new deal replaces the old one now.
static func renew(w: TeamWorld, team: Dictionary, staff_id: String, seasons: int) -> Dictionary:
	if not w.state.staff.has(staff_id) or w.state.staff[staff_id].team_id != team.id:
		return w.refuse("That person doesn't work here.")
	if seasons < 1 or seasons > 3:
		return w.refuse("Contracts last one to three seasons.")
	var s: Dictionary = w.state.staff[staff_id]
	s.salary = ask(w, team, s).salary
	# Counts from next season, so the current one is added on.
	s.seasons_left = seasons + 1
	return {"ok": true, "salary": s.salary}


static func leave(s: Dictionary) -> void:
	s.team_id = ""
	s.salary = 0
	s.seasons_left = 0


static func new_season(w: TeamWorld) -> void:
	for s: Dictionary in w.state.staff.values():
		s.skill = clampf(s.skill + w.rng.randf_range(-1.0, 2.0) * (1.0 - s.skill / 130.0), 8.0, 96.0)
		var team_id: String = s.team_id
		if team_id != "":
			s.seasons_left -= 1
		if w.rng.randf() < 0.05:
			if team_id != "":
				w.note("staff_retired", team_id, "%s has retired." % s.name, {"role": s.role})
			w.forget_person(s)
			w.state.staff.erase(s.id)
		elif team_id != "" and s.seasons_left <= 0:
			w.note("staff_left", team_id, "%s has left: the contract ended." % s.name, {"role": s.role})
			leave(s)


## Over the years a pit crew becomes as good as its chief. A teacher gets there faster, and further.
static func drill_crew(w: TeamWorld, team: Dictionary) -> void:
	var chief := w.staff_in(team.id, "crew_chief")
	var teacher: bool = chief.get("trait", "") == "teacher"
	var goal := w.staff_skill(team.id, "crew_chief") + (8.0 if teacher else 0.0)
	team.pit_crew = clampf(lerpf(team.pit_crew, goal, 0.5 if teacher else 0.25), 5.0, 100.0)


## Keep a spread of people looking for work in every job and at every level.
static func refill_market(w: TeamWorld) -> void:
	for role: String in TeamBalance.STAFF_ROLES:
		for tier: int in [1, 2, 3]:
			var free: Array = w.state.staff.values().filter(func(s):
				return s.team_id == "" and s.role == role and _level_of(s.skill) == tier)
			while free.size() < 4:
				var s := create(w, role, w.rng.randfn(TeamBalance.STAFF_MEAN[tier], 6.0))
				free.append(s)
			# Forget the least useful once the list gets long.
			free.sort_custom(func(a, b): return a.skill > b.skill)
			for s: Dictionary in free.slice(8):
				w.forget_person(s)
				w.state.staff.erase(s.id)


static func _level_of(skill: float) -> int:
	return 1 if skill < 45.0 else (2 if skill < 64.0 else 3)
