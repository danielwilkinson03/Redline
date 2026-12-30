class_name TeamAI
extends RefCounted
## Decisions for computer-run teams. They see what a player could see, pay the same prices
## and go through the same functions, so there is nothing here the player couldn't do.


static func run_week(w: TeamWorld, team: Dictionary) -> void:
	_sponsors(w, team)
	_staff(w, team)
	_parts(w, team)
	_academy(w, team)
	_drivers(w, team)
	_building(w, team)


static func _sponsors(w: TeamWorld, team: Dictionary) -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if not team.sponsors[slot].is_empty():
			continue
		var bold: bool = w.rng.randf() < 0.15 + 0.5 * team.habits.aggression
		for offer: Dictionary in team.sponsor_offers:
			if offer.slot == slot and (offer.kind == "bold") == bold:
				SponsorRules.sign(w, team, offer.id)
				break


static func _staff(w: TeamWorld, team: Dictionary) -> void:
	var good_enough := TeamBalance.STAFF_MEAN[team.tier] - 8.0
	var budget := int(TeamBalance.money(TeamBalance.STAFF_PAY, team.tier) * 1.5)
	for role: String in TeamBalance.STAFF_ROLES:
		var current := w.staff_in(team.id, role)
		if not current.is_empty():
			if current.seasons_left == 1 and w.progress() > 0.6 and current.skill >= good_enough \
					and StaffRules.ask(w, team, current).salary <= budget:
				StaffRules.renew(w, team, current.id, 2)
			continue
		var best := {}
		for s: Dictionary in w.state.staff.values():
			if s.team_id != "" or s.role != role:
				continue
			var wants := StaffRules.ask(w, team, s)
			if wants.ok and wants.salary <= budget and (best.is_empty() or s.skill > best.skill):
				best = s
		if not best.is_empty():
			StaffRules.hire(w, team, best.id, 2)


static func _parts(w: TeamWorld, team: Dictionary) -> void:
	# Bolder teams race parts sooner; careful ones test first.
	var wants_proven: float = 65.0 - 55.0 * team.habits.aggression
	var least := {}
	for area: String in TeamBalance.AREAS:
		var best := CarRules.best_design(team, area)
		if best.proven >= wants_proven:
			for i in team.cars.size():
				CarRules.fit(w, team, i, best.id)
		if best.proven < 95.0 and (least.is_empty() or best.proven < least.proven):
			least = best
	if not team.designs.has(team.testing) and not least.is_empty() and team.money > 0:
		CarRules.set_testing(w, team, least.id)

	if team.projects.size() >= CarRules.project_slots(team):
		return
	var spare := MoneyRules.spare(w, team)
	while team.projects.size() < CarRules.project_slots(team):
		var bold: bool = w.rng.randf() < 0.7 * team.habits.aggression
		var cost := CarRules.project_cost(team, bold)
		if spare < cost:
			return
		spare -= cost
		var pick := ""
		var pick_value := 0.0
		for area: String in TeamBalance.AREAS:
			if team.projects.any(func(p): return p.area == area):
				continue
			var likely := CarRules.project_range(w, team, area, bold)
			var value: float = (likely.low + likely.high) * (0.15 + TeamBalance.AREA_WEIGHT[area]) * w.rng.randf_range(0.7, 1.3)
			if value > pick_value:
				pick = area
				pick_value = value
		if pick == "" or not CarRules.start_project(w, team, pick, bold).ok:
			return


static func _building(w: TeamWorld, team: Dictionary) -> void:
	if not team.building.is_empty() or w.rng.randf() > 0.25:
		return
	var facility := TeamNames.pick(["workshop", "workshop", "simulator", "test_lab", "academy"], w.rng)
	if BaseRules.level(team, facility) >= team.tier + 2:
		return
	if MoneyRules.spare(w, team) > BaseRules.upgrade_cost(team, facility) * 1.5:
		BaseRules.start_upgrade(w, team, facility)


static func _academy(w: TeamWorld, team: Dictionary) -> void:
	for d: Dictionary in w.state.drivers.values():
		if d.status == "prospect" and d.team_id == team.id:
			DriverMarket.join_academy(w, team, d.id)


static func seat_budget(team: Dictionary) -> int:
	var usual: float = TeamBalance.money(TeamBalance.DRIVER_PAY * 1.35, team.tier) * (0.8 + team.reputation / 250.0)
	# A team sitting on savings can stretch further.
	return int(usual + 0.04 * maxi(0, team.money - TeamBalance.money(TeamBalance.START_MONEY, team.tier)))


## How much a team wants a driver at this price. Roughly in overall-rating points.
static func driver_value(team: Dictionary, d: Dictionary, salary: int) -> float:
	var now := DriverRules.overall(d.skills)
	var soon := DriverRules.next_season_overall(d)
	var value := lerpf(now, soon, 0.6)
	if d.age < 24:
		value += (soon - now) * 0.5
	if d.team_id == team.id:
		value += 2.0 + (d.trust - 50.0) * 0.05
	var strain := float(salary) / seat_budget(team)
	return value - 12.0 * strain - (40.0 * (strain - 1.25) if strain > 1.25 else 0.0)


static func _drivers(w: TeamWorld, team: Dictionary) -> void:
	if not DriverMarket.market_open(w):
		return
	if w.progress() < 0.85 and w.rng.randf() > 0.3:
		return
	if DriverMarket.next_lineup(w, team.id).size() >= 2:
		return
	var offer := {"seasons": w.rng.randi_range(1, 3), "start": "next"}
	var best := {}
	var best_value := -INF
	var spare := MoneyRules.spare(w, team)
	for d: Dictionary in w.state.drivers.values():
		if not d.next.is_empty() or not _may_approach(w, team, d):
			continue
		if spare <= 0 and DriverMarket.buyout_fee(w, team, d) > 0:
			continue
		var wants := DriverMarket.ask(w, team, d.id, offer, true)
		if not wants.ok or wants.salary > seat_budget(team) * 1.5 or (wants.fee > 0 and wants.fee > spare / 2):
			continue
		var value := driver_value(team, d, wants.salary)
		value -= 15.0 * wants.fee / TeamBalance.money(1.0, team.tier)
		if value > best_value:
			best = d
			best_value = value
	if not best.is_empty():
		DriverMarket.make_offer(w, team, best.id, offer)


## The player gets a head start on keeping their own drivers, and a happy driver won't be bought.
static func _may_approach(w: TeamWorld, team: Dictionary, d: Dictionary) -> bool:
	if d.status != "race" or d.team_id == team.id:
		return true
	var under_contract: bool = d.contract.seasons_left > 1
	if d.team_id == w.player_team_id():
		return w.progress() >= 0.65 and (not under_contract or d.trust < 40.0)
	return not under_contract or d.trust < 60.0
